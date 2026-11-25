import Foundation
import Speech
import AVFoundation
import Combine

enum SpeechRecognitionOutcome: Equatable {
    case recognized(text: String, letter: String)
    case failed(reason: String)
}

@MainActor
final class SpeechManager: ObservableObject {

    // MARK: - Published state
    @Published var recognizedText: String = ""
    @Published var detectedLetter: String = ""
    @Published var isListening: Bool = false
    @Published var isBusy: Bool = false
    @Published var isFinal: Bool = false
    @Published var status: String = "Tap the mic to begin"
    @Published private(set) var isAuthorized: Bool = false
    @Published private(set) var permissionError: String? = nil

    /// Called exactly once per recording session, only with FINAL results or a failure.
    var onRecognitionComplete: ((SpeechRecognitionOutcome) -> Void)?

    // MARK: - Private
    private let speechRecognizer: SFSpeechRecognizer? = SFSpeechRecognizer(locale: Locale(identifier: "en-IN"))
    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var sessionID = UUID()
    private var isTapInstalled = false
    private var permissionRequestInFlight = false
    private var finalResultTimeoutTask: Task<Void, Never>?
    private var maxListeningTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()

    private let finalResultTimeoutNanos: UInt64 = 5_000_000_000
    private let maxListeningNanos: UInt64 = 8_000_000_000

    init() {
        NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self else { return }
                if self.isListening || self.isBusy {
                    self.stopListening()
                    self.status = "Recording was interrupted. Tap the mic to try again."
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Permissions
    func requestPermission() {
        guard !permissionRequestInFlight else { return }
        permissionRequestInFlight = true
        status = "Checking permissions…"

        Task {
            let speechStatus = await Self.requestSpeechAuthorization()
            guard speechStatus == .authorized else {
                self.permissionRequestInFlight = false
                self.isAuthorized = false
                switch speechStatus {
                case .denied:
                    self.permissionError = "Speech recognition permission was denied. Please enable it in Settings."
                case .restricted:
                    self.permissionError = "Speech recognition is restricted on this device."
                default:
                    self.permissionError = "Speech recognition permission has not been granted."
                }
                self.status = self.permissionError ?? ""
                return
            }

            let micGranted = await Self.requestMicrophoneAuthorization()
            self.permissionRequestInFlight = false
            guard micGranted else {
                self.isAuthorized = false
                self.permissionError = "Microphone permission was denied. Please enable it in Settings."
                self.status = self.permissionError ?? ""
                return
            }

            self.isAuthorized = true
            self.permissionError = nil
            if let recognizer = self.speechRecognizer, recognizer.isAvailable {
                self.status = "Tap the mic to begin"
            } else {
                self.status = "Speech recognition is unavailable right now. Check your internet connection."
            }
        }
    }

    private nonisolated static func requestSpeechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }

    private nonisolated static func requestMicrophoneAuthorization() async -> Bool {
        if #available(iOS 17.0, *) {
            return await AVAudioApplication.requestRecordPermission()
        } else {
            return await withCheckedContinuation { continuation in
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    continuation.resume(returning: granted)
                }
            }
        }
    }

    // MARK: - Listening
    func startListening() {
        guard isAuthorized else {
            if permissionError == nil { requestPermission() }
            status = permissionError ?? "Waiting for permission…"
            return
        }
        // Prevent multiple simultaneous recordings.
        guard !isListening, !isBusy else { return }

        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            status = "Speech recognition is unavailable right now. Check your internet connection and try again."
            return
        }

        // Reset recognition state & invalidate any stale session.
        releaseRecognitionResources(cancelTask: true)
        recognizedText = ""
        detectedLetter = ""
        isFinal = false

        let currentSession = UUID()
        sessionID = currentSession

        let audioSession = AVAudioSession.sharedInstance()
        do {
            try audioSession.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            status = "Could not start the microphone. Please try again."
            return
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.contextualStrings = Self.contextualHints
        recognitionRequest = request

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            releaseRecognitionResources(cancelTask: true)
            status = "No microphone input was found."
            return
        }

        // Prevent duplicate audio taps.
        removeTapIfNeeded()
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.makeTapBlock(for: request))
        isTapInstalled = true

        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            releaseRecognitionResources(cancelTask: true)
            status = "The microphone failed to start. Please try again."
            return
        }

        recognitionTask = recognizer.recognitionTask(
            with: request,
            resultHandler: Self.makeResultHandler(manager: self, session: currentSession)
        )

        isListening = true
        status = "Listening… tap the mic when you're done"

        maxListeningTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: self?.maxListeningNanos ?? 8_000_000_000)
            guard !Task.isCancelled else { return }
            self?.handleMaxListeningReached(session: currentSession)
        }
    }

    /// Stops capturing audio and waits for the FINAL recognition result.
    func finishListening() {
        guard isListening else { return }
        let session = sessionID

        maxListeningTask?.cancel()
        maxListeningTask = nil
        stopAudioEngine()
        recognitionRequest?.endAudio()

        isListening = false
        isBusy = true
        status = "Thinking…"

        finalResultTimeoutTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: self?.finalResultTimeoutNanos ?? 5_000_000_000)
            guard !Task.isCancelled else { return }
            self?.handleFinalResultTimeout(session: session)
        }
    }

    /// Fully stops and resets everything (used on leaving screen, background, next letter).
    func stopListening() {
        releaseRecognitionResources(cancelTask: true)
        isListening = false
        isBusy = false
        isFinal = false
        recognizedText = ""
        detectedLetter = ""
        if isAuthorized { status = "Tap the mic to begin" }
    }

    // MARK: - Recognition callbacks
    private nonisolated static func makeTapBlock(for request: SFSpeechAudioBufferRecognitionRequest) -> AVAudioNodeTapBlock {
        return { buffer, _ in
            request.append(buffer)
        }
    }

    private nonisolated static func makeResultHandler(manager: SpeechManager, session: UUID)
        -> @Sendable (SFSpeechRecognitionResult?, (any Error)?) -> Void {
        return { [weak manager] result, error in
            let text = result?.bestTranscription.formattedString
            let resultIsFinal = result?.isFinal ?? false
            let nsError = error.map { $0 as NSError }
            let errorDomain = nsError?.domain
            let errorCode = nsError?.code
            Task { @MainActor in
                manager?.processRecognition(text: text,
                                            resultIsFinal: resultIsFinal,
                                            errorDomain: errorDomain,
                                            errorCode: errorCode,
                                            session: session)
            }
        }
    }

    private func processRecognition(text: String?, resultIsFinal: Bool, errorDomain: String?, errorCode: Int?, session: UUID) {
        // Ignore stale results from previous sessions/letters.
        guard session == sessionID else { return }

        if let text { recognizedText = text }   // partial text is only stored, never evaluated

        if resultIsFinal {
            completeWithFinalResult(text: text ?? recognizedText)
            return
        }

        if let errorCode {
            let reason: String
            if errorDomain == "kAFAssistantErrorDomain" && errorCode == 1110 {
                reason = "I didn't hear anything."
            } else {
                reason = "I couldn't hear that clearly."
            }
            completeWithFailure(reason)
        }
    }

    private func completeWithFinalResult(text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        releaseRecognitionResources(cancelTask: false)
        isListening = false
        isBusy = false
        isFinal = true

        guard !trimmed.isEmpty else {
            detectedLetter = ""
            status = "I didn't hear anything."
            onRecognitionComplete?(.failed(reason: "I didn't hear anything."))
            return
        }

        let letter = identifyLetter(trimmed)
        recognizedText = trimmed
        detectedLetter = letter
        status = letter == "Unknown" ? "I couldn't match that to a letter." : "Got it!"
        onRecognitionComplete?(.recognized(text: trimmed, letter: letter))
    }

    private func completeWithFailure(_ reason: String) {
        releaseRecognitionResources(cancelTask: true)
        isListening = false
        isBusy = false
        isFinal = false
        detectedLetter = ""
        status = reason
        onRecognitionComplete?(.failed(reason: reason))
    }

    private func handleFinalResultTimeout(session: UUID) {
        guard session == sessionID, isBusy, !isFinal else { return }
        completeWithFailure("That took too long.")
    }

    private func handleMaxListeningReached(session: UUID) {
        guard session == sessionID, isListening else { return }
        finishListening()
    }

    // MARK: - Resource management
    private func releaseRecognitionResources(cancelTask: Bool) {
        sessionID = UUID()                        // invalidates all pending callbacks
        finalResultTimeoutTask?.cancel()
        finalResultTimeoutTask = nil
        maxListeningTask?.cancel()
        maxListeningTask = nil
        if cancelTask { recognitionTask?.cancel() }
        recognitionTask = nil
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        stopAudioEngine()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func stopAudioEngine() {
        if audioEngine.isRunning { audioEngine.stop() }
        removeTapIfNeeded()
    }

    private func removeTapIfNeeded() {
        if isTapInstalled {
            audioEngine.inputNode.removeTap(onBus: 0)
            isTapInstalled = false
        }
    }

    // MARK: - Letter identification
    func identifyLetter(_ text: String) -> String {
        let normalized = text
            .lowercased()
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters))

        guard !normalized.isEmpty else { return "Unknown" }
        if let letter = Self.letterMap[normalized] { return letter }

        let tokens = normalized
            .components(separatedBy: .whitespacesAndNewlines)
            .map { $0.trimmingCharacters(in: .punctuationCharacters) }
            .filter { !$0.isEmpty }

        let collapsed = tokens.joined(separator: " ")
        if let letter = Self.letterMap[collapsed] { return letter }

        if tokens.count >= 2 {
            let lastTwo = tokens.suffix(2).joined(separator: " ")
            if let letter = Self.letterMap[lastTwo] { return letter }
        }
        if let last = tokens.last, let letter = Self.letterMap[last] { return letter }

        return "Unknown"
    }

    private static let letterPronunciations: [String: [String]] = [
        "A": ["a", "ay", "eh", "ae", "aa"],
        "B": ["b", "bee", "be", "bea", "bi", "bie"],
        "C": ["c", "see", "sea", "cee", "si"],
        "D": ["d", "dee", "de", "di", "dey"],
        "E": ["e", "ee", "eee"],
        "F": ["f", "ef", "eff", "aff", "eph"],
        "G": ["g", "gee", "ji", "jee", "ge", "gi"],
        "H": ["h", "aitch", "haitch", "edge", "age", "etch", "eich", "hech"],
        "I": ["i", "eye", "ai", "aye"],
        "J": ["j", "jay", "jai", "je", "jey"],
        "K": ["k", "kay", "okay", "ok", "kai", "cay", "ke"],
        "L": ["l", "el", "ell", "elle", "al"],
        "M": ["m", "em", "emm", "am", "um"],
        "N": ["n", "en", "enn", "an"],
        "O": ["o", "oh", "owe", "ow", "ho"],
        "P": ["p", "pee", "pea", "pe", "pi"],
        "Q": ["q", "queue", "cue", "kyu", "que", "kew", "kiu", "qu"],
        "R": ["r", "are", "ar", "aar", "our"],
        "S": ["s", "es", "ess"],
        "T": ["t", "tee", "tea", "ti", "te"],
        "U": ["u", "you", "yu", "yoo", "ewe", "yew"],
        "V": ["v", "vee", "vi", "ve", "wee"],
        "W": ["w", "double u", "double you", "doubleu", "double-u", "dabliu", "double yu"],
        "X": ["x", "ex", "eggs", "ecks", "ax", "aks"],
        "Y": ["y", "why", "wye", "wai", "wy"],
        "Z": ["z", "zed", "zee", "zet", "zedd"]
    ]

    private static let letterMap: [String: String] = {
        var map: [String: String] = [:]
        for (letter, variants) in letterPronunciations {
            map[letter.lowercased()] = letter
            for variant in variants { map[variant] = letter }
        }
        return map
    }()

    private static let contextualHints: [String] =
        letterPronunciations.keys.sorted() + ["bee", "see", "dee", "gee", "aitch", "jay", "kay", "queue", "double u", "zed", "zee", "why", "you", "eye"]
}

import AVFoundation
import Observation
import OSLog
import Speech

/// Live speech-to-text from the microphone, using Apple's Speech framework.
///
/// - Streams microphone audio into `SFSpeechRecognizer` and reports partial results
///   while the child is still talking, so the UI can react to each letter right away.
/// - Uses on-device recognition when the iPad supports it (nothing leaves the device).
/// - Publishes the microphone level (0…1) so the UI can show that it is hearing the child.
///
/// Usage: set `onNewWords`, call `requestPermission()`, then `start(hints:)`.
/// Every newly recognised word is passed to `onNewWords` exactly once.
@Observable
final class SpeechRecognizer {
    enum State: Equatable {
        case idle
        case listening
        /// The microphone or speech-recognition permission was refused.
        case denied
        /// Speech recognition can't run right now (no network for server recognition, etc.).
        case unavailable(String)
    }

    private(set) var state: State = .idle
    /// Smoothed microphone loudness from 0 (silent) to 1 (loud).
    private(set) var level: Double = 0

    /// True while the microphone picks up more than background noise
    /// (`level` above 0.25, about -40 dB).
    var isHearingSound: Bool { level > 0.25 }

    /// Called on the main actor with words the recogniser has not reported before.
    @ObservationIgnored var onNewWords: (([String]) -> Void)?

    @ObservationIgnored private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    @ObservationIgnored private let audioEngine = AVAudioEngine()
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var hints: [String] = []
    /// How many words of the current transcript have already been passed on.
    @ObservationIgnored private var reportedWordCount = 0
    /// Each recognition task gets an id so late callbacks from an old task are ignored.
    @ObservationIgnored private var taskGeneration = 0
    @ObservationIgnored private var consecutiveFailures = 0
    /// Set when the on-device speech model can't start (for example it isn't downloaded yet).
    /// From then on this listener uses Apple's online recognition instead.
    @ObservationIgnored private var onDeviceFailed = false

    // MARK: - Permissions

    /// Asks for speech-recognition and microphone access. Returns `true` when both are granted.
    func requestPermission() async -> Bool {
        let speechStatus = await Self.requestSpeechAuthorization()
        guard speechStatus == .authorized else {
            state = .denied
            return false
        }
        guard await AVAudioApplication.requestRecordPermission() else {
            state = .denied
            return false
        }
        if state == .denied { state = .idle }
        return true
    }

    // MARK: - Start / stop

    /// Starts (or restarts) listening. `hints` are words the recogniser should expect,
    /// such as the letter names of the current word ("tee", "aitch", "ee").
    func start(hints: [String]) {
        self.hints = hints
        stopAudio()

        guard let recognizer, recognizer.isAvailable else {
            state = .unavailable("Speech recognition isn't available right now. Check the internet connection and try again.")
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            state = .unavailable("The microphone couldn't be started.")
            return
        }

        let inputNode = audioEngine.inputNode
        var format = inputNode.outputFormat(forBus: 0)
        if format.channelCount == 0 || format.sampleRate == 0 {
            format = inputNode.inputFormat(forBus: 0)
        }
        Self.log.info("Mic format: \(format.channelCount) ch @ \(format.sampleRate) Hz; input available: \(AVAudioSession.sharedInstance().isInputAvailable)")
        guard format.channelCount > 0, format.sampleRate > 0 else {
            state = .unavailable("No microphone was found.")
            return
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.contextualStrings = hints
        request.addsPunctuation = false
        // On-device keeps the child's voice on the iPad, so prefer it. If its model can't start,
        // fall back to online recognition instead of failing every time.
        if recognizer.supportsOnDeviceRecognition && !onDeviceFailed {
            request.requiresOnDeviceRecognition = true
        }
        self.request = request

        Self.installTap(on: inputNode, format: format, request: request) { [weak self] level in
            Task { @MainActor in self?.updateLevel(level) }
        }

        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            inputNode.removeTap(onBus: 0)
            state = .unavailable("The microphone couldn't be started.")
            return
        }

        startRecognitionTask(recognizer: recognizer, request: request)
        state = .listening
    }

    /// Stops listening and releases the microphone.
    func stop() {
        stopAudio()
        state = state == .denied ? .denied : .idle
        level = 0
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // MARK: - Internals

    private func stopAudio() {
        taskGeneration += 1
        task?.cancel()
        task = nil
        request?.endAudio()
        request = nil
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        audioEngine.inputNode.removeTap(onBus: 0)
        reportedWordCount = 0
    }

    private func startRecognitionTask(recognizer: SFSpeechRecognizer, request: SFSpeechAudioBufferRecognitionRequest) {
        taskGeneration += 1
        let generation = taskGeneration
        reportedWordCount = 0
        task = Self.makeTask(recognizer: recognizer, request: request) { [weak self] words, isFinal, failed, recognizerBroken in
            Task { @MainActor in
                self?.handle(words: words, isFinal: isFinal, failed: failed,
                             recognizerBroken: recognizerBroken, generation: generation)
            }
        }
    }

    private func handle(words: [String], isFinal: Bool, failed: Bool, recognizerBroken: Bool, generation: Int) {
        guard generation == taskGeneration, state == .listening else { return }

        // The speech model couldn't start. Try online recognition once; if that can't start
        // either, say what to fix instead of "I couldn't hear anything".
        if recognizerBroken {
            if !onDeviceFailed {
                Self.log.info("Speech recognizer couldn't start on-device; trying online recognition")
                onDeviceFailed = true
                start(hints: hints)
            } else {
                Self.log.error("Speech recognizer couldn't start at all")
                stop()
                state = .unavailable("Speech isn't set up on this iPad. Turn on Dictation in Settings → General → Keyboard, then try again.")
            }
            return
        }
        Self.log.debug("Heard: \(words.joined(separator: " ")) final=\(isFinal) failed=\(failed)")

        if !words.isEmpty { consecutiveFailures = 0 }

        // A partial result can shrink when the recogniser changes its mind.
        if words.count < reportedWordCount { reportedWordCount = words.count }
        if words.count > reportedWordCount {
            let fresh = Array(words[reportedWordCount...])
            reportedWordCount = words.count
            onNewWords?(fresh)
        }

        // A recognition task ends after a pause or an error ("no speech detected").
        // Keep listening by quietly starting a fresh one, unless it keeps failing.
        if isFinal || failed {
            if failed && words.isEmpty { consecutiveFailures += 1 }
            if consecutiveFailures > 4 {
                stop()
                state = .unavailable("I couldn't hear anything. Tap the mic to try again.")
                return
            }
            start(hints: hints)
        }
    }

    private func updateLevel(_ newLevel: Double) {
        guard state == .listening else { return }
        // Rise fast, fall slowly, so the mic glow feels responsive but calm.
        level = newLevel > level ? newLevel : level * 0.82 + newLevel * 0.18
    }

    nonisolated private static let log = Logger(subsystem: "Dyslexic", category: "Speech")

    // MARK: - Audio-thread helpers
    // These run off the main actor, so they live in nonisolated static functions.

    nonisolated private static func requestSpeechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }

    nonisolated private static func installTap(
        on node: AVAudioInputNode,
        format: AVAudioFormat,
        request: SFSpeechAudioBufferRecognitionRequest,
        onLevel: @escaping @Sendable (Double) -> Void
    ) {
        node.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
            onLevel(loudness(of: buffer))
        }
    }

    nonisolated private static func makeTask(
        recognizer: SFSpeechRecognizer,
        request: SFSpeechAudioBufferRecognitionRequest,
        onUpdate: @escaping @Sendable ([String], Bool, Bool, Bool) -> Void
    ) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            let nsError = error as NSError?
            if let nsError {
                log.error("Recognition error \(nsError.domain, privacy: .public) \(nsError.code): \(nsError.localizedDescription, privacy: .public)")
            }
            // kLSRErrorDomain 300 = "Failed to initialize recognizer": the speech model isn't ready.
            let recognizerBroken = nsError?.domain == "kLSRErrorDomain" && nsError?.code == 300
            let words = result?.bestTranscription.segments.map(\.substring) ?? []
            onUpdate(words, result?.isFinal ?? false, error != nil, recognizerBroken)
        }
    }

    nonisolated private static func loudness(of buffer: AVAudioPCMBuffer) -> Double {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return 0 }
        let count = Int(buffer.frameLength)
        var sum: Float = 0
        for i in 0..<count {
            sum += samples[i] * samples[i]
        }
        let rms = sqrt(sum / Float(count))
        let decibels = 20 * log10(max(rms, 0.000_01))
        // Map roughly -50 dB (quiet room) … -10 dB (loud voice) to 0 … 1.
        return Double(min(max((decibels + 50) / 40, 0), 1))
    }
}

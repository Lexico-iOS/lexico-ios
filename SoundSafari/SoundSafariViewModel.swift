import Foundation
import Combine

@MainActor
final class SoundSafariViewModel: ObservableObject {

    static let defaultSentence = "The quick brown fox jumps over the lazy dog."

    let sentence: String
    let words: [SentenceWord]
    let targets: [LetterTarget]
    let speechManager: SpeechManager

    @Published private(set) var currentTargetIndex: Int = 0
    @Published private(set) var attempts: [SoundSafariAttempt] = []
    @Published private(set) var isCompleted: Bool = false
    @Published private(set) var helperMessage: String = ""

    private var recordingTargetIndex: Int?
    private var isSubmitting = false
    private var cancellables = Set<AnyCancellable>()

    init() {
        let sentence = Self.defaultSentence
        let parsedWords = Self.parseWords(from: sentence)
        self.sentence = sentence
        self.words = parsedWords
        self.targets = Self.buildTargets(from: parsedWords)
        self.speechManager = SpeechManager()

        speechManager.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        speechManager.onRecognitionComplete = { [weak self] outcome in
            self?.handle(outcome)
        }
    }

    // MARK: - Dynamic sentence parsing
    private static func parseWords(from sentence: String) -> [SentenceWord] {
        sentence
            .split(whereSeparator: { $0.isWhitespace })
            .enumerated()
            .map { index, token in
                let text = String(token)
                let letters = text.filter { $0.isLetter }.uppercased().map { String($0) }
                let trailing = String(String(text.reversed().prefix(while: { !$0.isLetter })).reversed())
                return SentenceWord(id: index, displayText: text, letters: letters, trailingPunctuation: trailing)
            }
    }

    private static func buildTargets(from words: [SentenceWord]) -> [LetterTarget] {
        var result: [LetterTarget] = []
        for word in words {
            for (letterIndex, letter) in word.letters.enumerated() {
                result.append(LetterTarget(id: result.count,
                                           word: word.letters.joined(),
                                           wordIndex: word.id,
                                           letterIndex: letterIndex,
                                           letter: letter))
            }
        }
        return result
    }

    // MARK: - Derived state
    var currentTarget: LetterTarget? {
        targets.indices.contains(currentTargetIndex) ? targets[currentTargetIndex] : nil
    }

    var currentWord: SentenceWord? {
        guard let target = currentTarget, words.indices.contains(target.wordIndex) else { return nil }
        return words[target.wordIndex]
    }

    var totalLetters: Int { targets.count }
    var correctCount: Int { attempts.filter { $0.isCorrect }.count }
    var incorrectCount: Int { attempts.filter { !$0.isCorrect }.count }
    var incorrectAttempts: [SoundSafariAttempt] { attempts.filter { !$0.isCorrect } }

    var progress: Double {
        guard totalLetters > 0 else { return 0 }
        return Double(attempts.count) / Double(totalLetters)
    }

    var micState: MicState {
        if isCompleted || currentTarget == nil { return .disabled }
        if speechManager.isListening { return .listening }
        if speechManager.isBusy { return .processing }
        return .ready
    }

    var permissionError: String? { speechManager.permissionError }

    func wordState(for word: SentenceWord) -> WordState {
        guard let target = currentTarget else { return .completed }
        if word.id < target.wordIndex { return .completed }
        if word.id == target.wordIndex { return .active }
        return .upcoming
    }

    var instructionTitle: String {
        guard let target = currentTarget else { return "All done!" }
        if target.id == 0 { return "Start with the glowing word!" }
        if target.letterIndex == 0 { return "New word: \(target.word)!" }
        return "Keep going! Next letter: \(target.letter)"
    }

    var micPrompt: String {
        guard let target = currentTarget else { return "" }
        switch micState {
        case .ready: return "Tap the mic and say \(target.letter)"
        case .listening: return "Say \(target.letter), then tap the mic to stop"
        case .processing: return "Listening carefully…"
        case .disabled: return ""
        }
    }

    // MARK: - Actions
    func onAppear() {
        if !speechManager.isAuthorized { speechManager.requestPermission() }
    }

    func onDisappear() {
        recordingTargetIndex = nil
        speechManager.stopListening()
    }

    func handleAppBackgrounded() {
        guard speechManager.isListening || speechManager.isBusy else { return }
        recordingTargetIndex = nil
        speechManager.stopListening()
        helperMessage = "Recording stopped. Tap the mic to try again."
    }

    func micTapped() {
        guard !isCompleted, let target = currentTarget else { return }

        if speechManager.isListening {
            speechManager.finishListening()
            return
        }
        guard !speechManager.isBusy else { return }       // no duplicate submissions while processing

        guard speechManager.isAuthorized else {
            speechManager.requestPermission()
            return
        }

        recordingTargetIndex = currentTargetIndex
        helperMessage = ""
        speechManager.startListening()

        if !speechManager.isListening {                   // failed to start (mic error, service unavailable)
            recordingTargetIndex = nil
            helperMessage = speechManager.status
        } else {
            helperMessage = "Say \(target.letter) now"
        }
    }

    func restart() {
        speechManager.stopListening()
        recordingTargetIndex = nil
        isSubmitting = false
        attempts.removeAll()
        currentTargetIndex = 0
        isCompleted = false
        helperMessage = ""
    }

    // MARK: - Evaluation
    private func handle(_ outcome: SpeechRecognitionOutcome) {
        guard !isCompleted,
              !isSubmitting,
              let recordingIndex = recordingTargetIndex,
              recordingIndex == currentTargetIndex,          // stale result guard
              let target = currentTarget else { return }

        recordingTargetIndex = nil

        switch outcome {
        case .failed(let reason):
            // Retry same letter, no incorrect count.
            helperMessage = "\(reason) Tap the mic and say \(target.letter) again."

        case .recognized(let text, let letter):
            guard letter != "Unknown" else {
                helperMessage = "Hmm, I didn't catch a letter. Let's try \(target.letter) again!"
                return
            }
            submit(target: target, recognizedText: text, detectedLetter: letter)
        }
    }

    private func submit(target: LetterTarget, recognizedText: String, detectedLetter: String) {
        // Record each letter exactly once.
        guard !attempts.contains(where: { $0.wordIndex == target.wordIndex && $0.letterIndex == target.letterIndex }) else { return }

        isSubmitting = true
        defer { isSubmitting = false }

        attempts.append(SoundSafariAttempt(word: target.word,
                                           wordIndex: target.wordIndex,
                                           letterIndex: target.letterIndex,
                                           expectedLetter: target.letter,
                                           recognizedText: recognizedText,
                                           detectedLetter: detectedLetter,
                                           isCorrect: detectedLetter == target.letter))
        advance()
    }

    private func advance() {
        speechManager.stopListening()       // reset recognition state for next letter
        let nextIndex = currentTargetIndex + 1
        if nextIndex >= targets.count {
            currentTargetIndex = targets.count
            isCompleted = true
            helperMessage = ""
        } else {
            currentTargetIndex = nextIndex
            helperMessage = "Nice try! Next up: \(targets[nextIndex].letter)"
        }
    }
}

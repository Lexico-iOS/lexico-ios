import AVFoundation
import Observation
import os

/// The one place the app speaks English aloud (text-to-speech).
///
/// First choice is Sarvam AI's natural Indian English voice (`SarvamTTS`, needs internet the
/// first time a line is heard; cached after that). If that fails, the on-device voice below is used.
///
/// Every screen uses `SpeechService.shared`, so they all get the same voice, and new speech
/// always stops the previous speech first (no two voices talking over each other).
///
/// Voice: Indian English (`en-IN`), female when installed, on-device, free and offline. The best-quality en-IN voice
/// installed on the device is chosen (Premium, then Enhanced, then the built-in one). If the
/// device has no en-IN voice at all, the app stays silent and logs it; it never switches to an
/// American or British voice. (Better voices: Settings → Accessibility → Spoken Content →
/// Voices → English → India.)
///
/// Usage:
///   speech.read(words)             – read all words, highlighting each one in turn
///   speech.say(word: 3, in: words) – say just one word (e.g. when the child taps it)
///   speech.say("Pop every B bubble!") – say an instruction or feedback line
///   speech.stop()
@Observable
final class SpeechService: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = SpeechService()

    /// Index of the word being spoken right now (nil when silent).
    private(set) var currentWordIndex: Int?
    /// True while reading the whole text (not for single tapped words).
    private(set) var isReading = false
    /// False when the device has no Indian English voice (nothing is spoken then).
    let isVoiceAvailable: Bool

    // MARK: Voice settings (shared by every screen)
    //
    // To sound like a person and not a machine, text is spoken phrase by phrase: a short pause
    // after a comma, a longer one after a full stop, a brighter pitch for "!" and "?", and a
    // slightly different pitch from sentence to sentence so it never sounds flat.

    /// Speaking speed for sentences. (iOS normal is 0.5; much slower than this sounds robotic,
    /// so the pauses do most of the slowing down.)
    var rate: Float = 0.44
    /// Speed for a single tapped word: slower and very clear.
    var wordRate: Float = 0.38
    /// Base pitch: warm and gentle for 6–9 year olds.
    var pitch: Float = 1.04
    /// Pause after a sentence (. ! ?) and after a comma, in seconds.
    var sentencePause: TimeInterval = 0.45
    var commaPause: TimeInterval = 0.2

    /// Words the voice says wrongly can be fixed here with IPA, e.g. `"Danny": "ˈdæni"`.
    static var pronunciations: [String: String] = [:]

    /// Apple's female Indian English voices (used when a voice doesn't report its gender).
    private static let femaleIndianVoiceNames: Set<String> = ["Tara", "Isha", "Veena", "Sangeeta", "Lekha"]

    /// The Indian English voice to use, or nil if there is none.
    /// A female voice is preferred (best quality first). If the device only has a male en-IN
    /// voice, that one is used so the accent stays Indian.
    static let indianEnglishVoice: AVSpeechSynthesisVoice? = {
        let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "en-IN" }
        let female = voices.filter { $0.gender == .female || femaleIndianVoiceNames.contains($0.name) }
        let byQuality: (AVSpeechSynthesisVoice, AVSpeechSynthesisVoice) -> Bool = {
            $0.quality.rawValue < $1.quality.rawValue
        }
        if let best = female.max(by: byQuality) ?? voices.max(by: byQuality) { return best }
        return AVSpeechSynthesisVoice(language: "en-IN")
    }()

    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
    @ObservationIgnored private static let log = Logger(subsystem: "Dyslexic", category: "Speech")

    /// One spoken phrase: which words of the text it covers and where they sit in its string.
    private struct Phrase {
        let firstWord: Int
        let wordRanges: [NSRange]
    }
    /// Phrases of the current speech, keyed by utterance. Callbacks from any other (older)
    /// utterance are ignored, so a late "finished" can never move the highlight.
    @ObservationIgnored private var phrases: [ObjectIdentifier: Phrase] = [:]
    /// The last utterance of the current speech (when it finishes, speech is done).
    @ObservationIgnored private var lastUtterance: ObjectIdentifier?
    /// The text currently being spoken (used to skip an identical repeat).
    @ObservationIgnored private var activeText: String?
    /// When saying a single word, that word's index (its highlight stays put while it is spoken).
    @ObservationIgnored private var activeSingleWord: Int?

    // Sarvam playback state.
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var playTask: Task<Void, Never>?
    /// Sarvam pace for sentences and for single tapped words (1.0 is normal).
    var sarvamPace = 0.9
    var sarvamWordPace = 0.8

    override init() {
        isVoiceAvailable = Self.indianEnglishVoice?.language == "en-IN"
        super.init()
        synthesizer.delegate = self
        let installed = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "en-IN" }
            .map { "\($0.name) [\($0.gender == .female ? "F" : $0.gender == .male ? "M" : "?")]" }
        Self.log.info("en-IN voices on device: \(installed.joined(separator: ", "), privacy: .public)")
        if let voice = Self.indianEnglishVoice, isVoiceAvailable {
            Self.log.info("Speaking with \(voice.name, privacy: .public) (\(voice.identifier, privacy: .public))")
            if voice.gender == .male {
                Self.log.info("No female Indian English voice installed. Download one in Settings → Accessibility → Spoken Content → Voices → English → India.")
            }
        } else {
            Self.log.error("No Indian English (en-IN) voice on this device; speech is off.")
        }
    }

    /// Reads all the words, highlighting each in turn.
    func read(_ words: [String]) {
        stop()
        activeText = words.joined(separator: " ")
        isReading = true
        let groups = phraseGroups(words)
        playWithSarvam(groups.map { $0.map { words[$0] } }, firstWords: groups.map { $0[0] },
                       pace: sarvamPace, voice: .saved, highlight: true) { [weak self] in
            self?.speak(words: words, firstWordIndex: 0)
        }
    }

    /// Says a single word (without its punctuation) and highlights that word.
    func say(word index: Int, in words: [String]) {
        guard words.indices.contains(index) else { return }
        stop()
        activeSingleWord = index
        currentWordIndex = index
        // A full stop gives the word a calm, falling ending instead of a rising "list" tone.
        let word = words[index].trimmingCharacters(in: .punctuationCharacters) + "."
        playWithSarvam([[word]], firstWords: [index], pace: sarvamWordPace, voice: .saved, highlight: false) { [weak self] in
            self?.appleSay(word: word, index: index)
        }
    }

    /// Says an instruction, greeting or feedback line. Does nothing if that same line is
    /// already being spoken, so a quick double trigger doesn't repeat it.
    func say(_ text: String) {
        if activeText == text, synthesizer.isSpeaking || player?.isPlaying == true { return }
        stop()
        activeText = text
        let words = text.split(separator: " ").map(String.init)
        let groups = phraseGroups(words)
        playWithSarvam(groups.map { $0.map { words[$0] } }, firstWords: groups.map { $0[0] },
                       pace: sarvamPace, voice: .saved, highlight: false) { [weak self] in
            self?.speak(words: words, firstWordIndex: 0)
        }
    }

    /// Plays a sample line with a voice the parent is trying out on the Settings screen
    /// (before it is saved).
    func preview(_ text: String, voice: String, speed: Double, pitch: Double) {
        stop()
        activeText = text
        let words = text.split(separator: " ").map(String.init)
        let groups = phraseGroups(words)
        let choice = VoiceChoice(speaker: voice, speed: speed, pitch: pitch)
        playWithSarvam(groups.map { $0.map { words[$0] } }, firstWords: groups.map { $0[0] },
                       pace: sarvamPace, voice: choice, highlight: false) { [weak self] in
            self?.speak(words: words, firstWordIndex: 0, voice: choice)
        }
    }

    /// True while anything is being said (or its audio is still loading).
    var isBusy: Bool {
        synthesizer.isSpeaking || player?.isPlaying == true || playTask != nil
    }

    /// Fetches the Sarvam audio for lines that will be passed to `say(_:)` later, a few at a
    /// time, so they play instantly when needed.
    func prefetch(lines: [String]) {
        guard SarvamTTS.isConfigured else { return }
        var phrases: [String] = []
        for line in lines {
            let words = line.split(separator: " ").map(String.init)
            for group in phraseGroups(words) {
                let text = group.map { words[$0] }.joined(separator: " ")
                if !phrases.contains(text) { phrases.append(text) }
            }
        }
        let v = VoiceChoice.saved
        let pace = sarvamPace * v.speed
        Task.detached(priority: .utility) {
            for start in stride(from: 0, to: phrases.count, by: 4) {
                await withTaskGroup(of: Void.self) { group in
                    for text in phrases[start..<min(start + 4, phrases.count)] {
                        group.addTask { _ = await SarvamTTS.audioFile(for: text, pace: pace, speaker: v.speaker, pitch: v.pitch) }
                    }
                }
            }
        }
    }

    /// Fetches the Sarvam audio for these words ahead of time (sentences and single words),
    /// so "Read to me" and tapping a word start without waiting for the network.
    func prefetch(_ words: [String]) {
        guard SarvamTTS.isConfigured else { return }
        let sentences = phraseGroups(words).map { $0.map { words[$0] }.joined(separator: " ") }
        let singles = Set(words.map { $0.trimmingCharacters(in: .punctuationCharacters) + "." })
        let v = VoiceChoice.saved
        let pace = sarvamPace * v.speed, wordPace = sarvamWordPace * v.speed
        Task.detached(priority: .utility) {
            await withTaskGroup(of: Void.self) { group in
                for line in sentences {
                    group.addTask { _ = await SarvamTTS.audioFile(for: line, pace: pace, speaker: v.speaker, pitch: v.pitch) }
                }
                for word in singles {
                    group.addTask { _ = await SarvamTTS.audioFile(for: word, pace: wordPace, speaker: v.speaker, pitch: v.pitch) }
                }
            }
        }
    }

    func stop() {
        generation += 1
        playTask?.cancel()
        playTask = nil
        player?.stop()
        player = nil
        phrases = [:]
        lastUtterance = nil
        activeText = nil
        activeSingleWord = nil
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        isReading = false
        currentWordIndex = nil
    }

    // MARK: - Sarvam playback

    /// Plays each phrase's Sarvam audio in turn, with natural pauses between phrases and (when
    /// `highlight`) the highlight following the words. Calls `fallback` (the on-device voice)
    /// if the audio can't be fetched.
    private func playWithSarvam(_ phraseWords: [[String]], firstWords: [Int], pace: Double,
                                voice: VoiceChoice, highlight: Bool, fallback: @escaping () -> Void) {
        guard SarvamTTS.isConfigured, !phraseWords.isEmpty else { fallback(); return }
        let gen = generation
        playTask = Task { [weak self] in
            let texts = phraseWords.map { $0.joined(separator: " ") }
            var files = [URL?](repeating: nil, count: texts.count)
            await withTaskGroup(of: (Int, URL?).self) { group in
                for (i, text) in texts.enumerated() {
                    group.addTask {
                        (i, await SarvamTTS.audioFile(for: text, pace: pace * voice.speed,
                                                      speaker: voice.speaker, pitch: voice.pitch))
                    }
                }
                for await (i, url) in group { files[i] = url }
            }
            guard let self, gen == self.generation else { return }
            let players = files.compactMap { $0.flatMap { try? AVAudioPlayer(contentsOf: $0) } }
            guard players.count == texts.count else { self.playTask = nil; fallback(); return }

            self.activateAudioSession()
            for (i, player) in players.enumerated() {
                let ok = await self.play(player, words: phraseWords[i], firstWord: firstWords[i],
                                         highlight: highlight, generation: gen)
                guard ok else { return }
                if i < players.count - 1 {
                    let end = texts[i].last ?? "."
                    let pause = ",;:".contains(end) ? self.commaPause : self.sentencePause
                    try? await Task.sleep(for: .seconds(pause))
                    guard gen == self.generation else { return }
                }
            }
            if gen == self.generation { self.stop() }
        }
    }

    /// Plays one phrase and moves the highlight across its words (timed by word length,
    /// since the audio has no word timings). Returns false if speech was stopped meanwhile.
    private func play(_ player: AVAudioPlayer, words: [String], firstWord: Int,
                      highlight: Bool, generation gen: Int) async -> Bool {
        self.player = player
        player.play()
        let weights = words.map { Double($0.count) + 1.5 }
        let total = weights.reduce(0, +)
        var ends: [Double] = []
        var sum = 0.0
        for w in weights { sum += w; ends.append(sum / total) }
        let lead = min(0.15, player.duration * 0.08)
        let speaking = max(player.duration - lead * 2, 0.1)
        while player.isPlaying {
            guard gen == generation, !Task.isCancelled else { return false }
            if highlight {
                let f = (player.currentTime - lead) / speaking
                let i = ends.firstIndex { f < $0 } ?? (ends.count - 1)
                if currentWordIndex != firstWord + i { currentWordIndex = firstWord + i }
            }
            try? await Task.sleep(for: .milliseconds(30))
        }
        return gen == generation
    }

    /// Sets the iPad's audio up for speaking. This can take a moment (iOS warns it may freeze the
    /// screen if done on the main thread), so it runs on a background queue, and only changes
    /// anything when needed (e.g. after the microphone in Sound Safari switched it to recording).
    private func activateAudioSession() {
        Self.audioQueue.async {
            let session = AVAudioSession.sharedInstance()
            if session.category != .playback || session.mode != .spokenAudio {
                try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            }
            try? session.setActive(true)
        }
    }

    private static let audioQueue = DispatchQueue(label: "Dyslexic.speech.audio", qos: .userInitiated)

    /// On-device voice for a single word (used when Sarvam is unavailable).
    private func appleSay(word: String, index: Int) {
        guard let voice = readyVoice() else { return }
        let choice = VoiceChoice.saved
        let utterance = makeUtterance(word, voice: voice)
        utterance.rate = min(wordRate * Float(choice.speed), AVSpeechUtteranceMaximumSpeechRate)
        utterance.pitchMultiplier = pitch * Float(1 + choice.pitch)
        utterance.preUtteranceDelay = 0.05
        enqueue(utterance, phrase: Phrase(firstWord: index, wordRanges: []), isLast: true)
    }

    // MARK: - Phrasing

    /// Groups word indices into phrases, splitting after , ; : . ! ?
    private func phraseGroups(_ words: [String]) -> [[Int]] {
        var groups: [[Int]] = [[]]
        for (i, word) in words.enumerated() {
            groups[groups.count - 1].append(i)
            if let last = word.last, ",;:.!?".contains(last), i < words.count - 1 { groups.append([]) }
        }
        return groups.filter { !$0.isEmpty }
    }

    /// Splits the words into phrases at , ; : . ! ? and queues one utterance per phrase.
    private func speak(words: [String], firstWordIndex: Int, voice choice: VoiceChoice = .saved) {
        guard let voice = readyVoice(), !words.isEmpty else { return }
        let groups = phraseGroups(words)
        for (g, group) in groups.enumerated() {
            var text = ""
            var ranges: [NSRange] = []
            for i in group {
                if !text.isEmpty { text += " " }
                ranges.append(NSRange(location: (text as NSString).length, length: (words[i] as NSString).length))
                text += words[i]
            }
            let utterance = makeUtterance(text, voice: voice)
            utterance.rate = min(rate * Float(choice.speed), AVSpeechUtteranceMaximumSpeechRate)
            let base = pitch * Float(1 + choice.pitch)
            let end = text.last ?? "."
            switch end {
            case "!": utterance.pitchMultiplier = base * 1.08
            case "?": utterance.pitchMultiplier = base * 1.06
            default:  utterance.pitchMultiplier = base * (g.isMultiple(of: 2) ? 1.0 : 1.03)
            }
            utterance.preUtteranceDelay = g == 0 ? 0.1 : 0
            utterance.postUtteranceDelay = ",;:".contains(end) ? commaPause : sentencePause
            enqueue(utterance, phrase: Phrase(firstWord: firstWordIndex + group[0], wordRanges: ranges),
                    isLast: g == groups.count - 1)
        }
    }

    private func readyVoice() -> AVSpeechSynthesisVoice? {
        guard isVoiceAvailable, let voice = Self.indianEnglishVoice else {
            isReading = false
            currentWordIndex = nil
            return nil
        }
        activateAudioSession()
        return voice
    }

    /// An utterance with the shared voice, and IPA fixes for any words in `pronunciations`.
    private func makeUtterance(_ text: String, voice: AVSpeechSynthesisVoice) -> AVSpeechUtterance {
        let utterance: AVSpeechUtterance
        if Self.pronunciations.isEmpty {
            utterance = AVSpeechUtterance(string: text)
        } else {
            let attributed = NSMutableAttributedString(string: text)
            let ns = text as NSString
            for (word, ipa) in Self.pronunciations {
                var search = NSRange(location: 0, length: ns.length)
                while true {
                    let found = ns.range(of: word, options: [.caseInsensitive], range: search)
                    if found.location == NSNotFound { break }
                    attributed.addAttribute(NSAttributedString.Key(AVSpeechSynthesisIPANotationAttribute),
                                            value: ipa, range: found)
                    let next = found.location + found.length
                    search = NSRange(location: next, length: ns.length - next)
                }
            }
            utterance = AVSpeechUtterance(attributedString: attributed)
        }
        utterance.voice = voice
        utterance.rate = rate
        utterance.pitchMultiplier = pitch
        return utterance
    }

    private func enqueue(_ utterance: AVSpeechUtterance, phrase: Phrase, isLast: Bool) {
        let id = ObjectIdentifier(utterance)
        phrases[id] = phrase
        if isLast { lastUtterance = id }
        synthesizer.speak(utterance)
    }

    // MARK: - Word tracking

    private func voiceReached(_ range: NSRange, in utterance: ObjectIdentifier) {
        guard let phrase = phrases[utterance] else { return }
        if let single = activeSingleWord {
            currentWordIndex = single
            return
        }
        guard isReading else { return }
        if let i = phrase.wordRanges.firstIndex(where: { NSLocationInRange(range.location, $0) }) {
            currentWordIndex = phrase.firstWord + i
        }
    }

    private func voiceFinished(_ utterance: ObjectIdentifier) {
        guard phrases.removeValue(forKey: utterance) != nil else { return }
        // Between phrases the highlight stays on the last word until the next one starts.
        if utterance == lastUtterance { stop() }
    }

    // MARK: - AVSpeechSynthesizerDelegate (called off the main actor)

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       willSpeakRangeOfSpeechString characterRange: NSRange,
                                       utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.voiceReached(characterRange, in: id) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.voiceFinished(id) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        // `stop()` already reset the state; a cancelled utterance is no longer active.
    }
}

/// The voice settings used for one piece of speech.
nonisolated struct VoiceChoice: Sendable {
    let speaker: String
    /// Speed multiplier (1 = normal).
    let speed: Double
    /// Pitch shift (0 = normal, -0.3 … 0.3).
    let pitch: Double

    /// What the parent saved on the Settings screen.
    /// (Always read on the main thread, where all speech starts.)
    nonisolated static var saved: VoiceChoice {
        MainActor.assumeIsolated {
            let s = AppSettings.shared
            return VoiceChoice(speaker: s.voice, speed: s.voiceSpeed, pitch: s.voicePitch)
        }
    }
}

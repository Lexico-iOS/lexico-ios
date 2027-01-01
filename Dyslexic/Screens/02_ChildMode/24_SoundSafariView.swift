// 24 · Sound Safari (warm-up game 3)
// Figma: frame 939:4358, see CommonElements.swift.
//
// The sentence never changes: "The quick brown fox jumps over the lazy dog." (every letter A–Z).
// The glowing letter sits in a golden box around its word. The child taps the mic once and keeps saying the name of
// each glowing letter (Apple's speech recognition listens). It is a check, so the screen never says right or wrong:
//   • whatever the child says while a letter glows, that letter turns green and the glow moves on.
//     Green means "done, next", not "right". Right and wrong are kept in SoundSafariSession
//     (correctLetters, wrongLetters, score) and are not shown.
//   • nothing for 6 seconds while the mic is on → the letter counts as wrong (in the session), turns green and the
//     glow moves on.
// The speaker in the top card says "Say the name of the glowing letter!" (VoicePack), never the letter itself. The mic
// is off while it plays and comes back on by itself afterwards. At the end the card says "All done!", with no score,
// and the journey moves on.

import SwiftUI

struct SoundSafariView: View {
    /// Called a moment after the last letter, and by Skip (used by the learning journey).
    var onFinish: (() -> Void)? = nil

    @State private var session = SoundSafariSession()
    @State private var listener = SpeechRecognizer()
    @State private var started = false           // the mic has been tapped at least once
    @State private var listenAgain: Task<Void, Never>?
    @State private var intro: Task<Void, Never>?
    @State private var finishStep: Task<Void, Never>?
    @Environment(\.dismiss) private var dismiss
    /// The golden box and the "LETTER n OF 35" chip slide from word to word.
    @Namespace private var glow

    private var isListening: Bool { listener.state == .listening }
    private var letterCount: Int { session.allLetters.count }
    /// Words on the first line: THE QUICK BROWN FOX JUMPS.
    private let firstLineWords = 5

    var body: some View {
        ZStack {
            SafariBackground()
            DesignCanvas {
                Circle().fill(Color(hex: 0xC9F0DF)).frame(width: 18, height: 18).place(1181, 751)
                // The fox stands at the bottom right. There is no speech bubble: the top card holds the line.
                Image("FoxMascot")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 240, height: 300, alignment: .bottom)
                    .place(1100, 700)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)

                Text("Sound Safari").font(Figma.rounded(47)).foregroundStyle(Color(hex: 0x4B3A83))
                    .frame(width: Figma.width)
                    .place(0, 50)
                    .accessibilityAddTraits(.isHeader)
                Text("Say the name of each glowing letter").font(Figma.rounded(24)).foregroundStyle(Color(hex: 0x75678E))
                    .frame(width: Figma.width)
                    .place(0, 124)

                // Leaves the activity (for when the microphone isn't working).
                LilacSkipButton(action: skip)
                    .frame(width: 300, alignment: .trailing)
                    .place(Figma.width - 28 - 300, 28)

                startCard.place(202, 193)
                sentenceCard.place(111, 336)
                turnCard.place(346, 750)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            intro = Task {
                try? await Task.sleep(for: .seconds(0.5))
                guard !Task.isCancelled else { return }
                VoicePack.shared.say(["vo_say_letter"])
            }
        }
        // Starts again every time the glow moves to a new letter.
        .task(id: session.current) { await skipAfterSixQuietSeconds() }
        .onChange(of: session.isFinished) { _, done in
            guard done else { return }
            listener.stop()
            finishStep = Task {
                try? await Task.sleep(for: .seconds(3))
                guard !Task.isCancelled else { return }
                onFinish?()
            }
        }
        .onDisappear {
            intro?.cancel()
            listenAgain?.cancel()
            finishStep?.cancel()
            VoicePack.shared.stop()
            listener.onNewWords = nil   // lets the screen and the recogniser be freed
            listener.stop()
        }
    }

    // MARK: - Start card

    /// The card at the top. Its speaker says the instruction again (never the letter).
    private var startCard: some View {
        let shape = RoundedRectangle(cornerRadius: 35, style: .continuous)
        return ZStack(alignment: .leading) {
            shape.fill(.white).overlay(shape.strokeBorder(Color(hex: 0xE9DFF8), lineWidth: 2))
            Button(action: hear) {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 27, weight: .bold))
                    .foregroundStyle(Color(hex: 0x7555BC))
                    .frame(width: 68, height: 68)
                    .background(Circle().fill(Color(hex: 0xEEE6FF)))
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityLabel("Hear it again")
            .padding(.leading, 33)
            VStack(spacing: 4) {
                Text(session.isFinished ? "You read the whole sentence!" : "Start with the glowing letter!")
                    .font(Figma.rounded(29)).foregroundStyle(Figma.safariInk)
                if !session.isFinished {
                    Text(letterPath).font(Figma.rounded(22)).foregroundStyle(Color(hex: 0x85759F))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.leading, 62)
        }
        .frame(width: 962, height: 105)
    }

    /// "Say each letter name: T → H → E", for the word with the glowing letter.
    private var letterPath: String {
        let names = session.letters(inWord: session.currentWord).map { String($0.capital) }
        return "Say each letter name: " + names.joined(separator: " → ")
    }

    // MARK: - Sentence

    private var sentenceCard: some View {
        let shape = RoundedRectangle(cornerRadius: 44, style: .continuous)
        let split = min(firstLineWords, session.words.count)
        return ZStack(alignment: .top) {
            shape.fill(.white).overlay(shape.strokeBorder(Figma.cardBorder, lineWidth: 3))
            Text("READ THE SENTENCE").font(Figma.rounded(20)).foregroundStyle(Color(hex: 0x9683BD))
                .padding(.top, 30)
            FitWidth(width: 1100) {
                HStack(spacing: 28) { ForEach(0..<split, id: \.self, content: wordView) }
            }
            .position(x: 572, y: 134)
            FitWidth(width: 1100) {
                HStack(spacing: 28) { ForEach(split..<session.words.count, id: \.self, content: wordView) }
            }
            .position(x: 572, y: 286)
        }
        .frame(width: 1144, height: 396)
    }

    /// One word in capitals, letter by letter, so the glowing letter can stand out inside it. The word with the
    /// glowing letter sits in the golden box, with "LETTER n OF 35" under it.
    private func wordView(_ word: Int) -> some View {
        let boxed = word == session.currentWord && !session.isFinished
        return HStack(spacing: 2) {
            ForEach(session.letters(inWord: word)) { letter in
                let glowing = letter.id == session.current
                Text(String(letter.capital))
                    .font(Figma.rounded(48))
                    .foregroundStyle(color(of: letter, in: word, glowing: glowing))
                    .overlay(alignment: .bottom) {
                        if glowing {
                            Capsule().fill(Figma.glowBorder).frame(height: 6).padding(.horizontal, -2).offset(y: -4)
                        }
                    }
            }
            if session.words[word].hasSuffix(".") {
                Text(".").font(Figma.rounded(48)).foregroundStyle(Figma.wordGrey)
            }
        }
        .padding(.horizontal, 22)
        .frame(height: 92)
        .background {
            if boxed { GlowBox().matchedGeometryEffect(id: "box", in: glow) }
        }
        .overlay(alignment: .bottom) {
            if boxed, let current = session.current {
                Text("LETTER \(current + 1) OF \(letterCount)")
                    .font(Figma.rounded(16))
                    .foregroundStyle(Figma.chipText)
                    .fixedSize()
                    .frame(width: 207, height: 36)
                    .background(Capsule().fill(Figma.chip))
                    .offset(y: 36 + 18)
                    .matchedGeometryEffect(id: "chip", in: glow)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(session.words[word])
    }

    /// Green once done, right or not: the screen doesn't show which (the session keeps it).
    private func color(of letter: SoundSafariSession.Letter, in word: Int, glowing: Bool) -> Color {
        if letter.isRight != nil { return Figma.done }
        if glowing { return Figma.letterNow }
        return word == session.currentWord ? Figma.wordNow : Figma.wordGrey
    }

    // MARK: - Your turn

    private var turnCard: some View {
        let shape = RoundedRectangle(cornerRadius: 40, style: .continuous)
        return ZStack(alignment: .topLeading) {
            shape.fill(.white).overlay(shape.strokeBorder(Color(hex: 0xE5D9F9), lineWidth: 2))
                .frame(width: 674, height: 190)
            VStack(spacing: 8) {
                Text(session.isFinished ? "All done!" : "Your turn!").font(Figma.rounded(32)).foregroundStyle(Figma.safariInk)
                Text(prompt).font(Figma.rounded(21)).foregroundStyle(Figma.safariInk2)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.7)
            }
            .frame(width: 420, height: 190)
            .offset(x: 34)
            VStack(spacing: 6) {
                Button(action: talk) {
                    Image(systemName: isListening ? "waveform" : "mic.fill")
                        .font(.system(size: 48, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 102, height: 102)
                        .background(Circle().fill(Figma.micInner))
                        .frame(width: 126, height: 126)
                        .background(Circle().fill(Figma.mic))
                }
                .buttonStyle(PressScaleStyle())
                .disabled(session.isFinished)
                .opacity(session.isFinished ? 0.45 : 1)
                .accessibilityLabel(micLabel)
                Text(micLabel).font(Figma.rounded(15)).foregroundStyle(Figma.mic)
            }
            .frame(width: 220)
            .offset(x: 433, y: 18)
        }
        .frame(width: 674, height: 190, alignment: .topLeading)
    }

    private var micLabel: String {
        if isListening { return "Listening… tap to stop" }
        return started ? "Tap to talk again" : "Tap to talk"
    }

    private var prompt: String {
        if listener.state == .denied { return "Ask a grown-up to turn on the microphone and speech in Settings." }
        if case .unavailable(let message) = listener.state { return message }
        if session.isFinished { return "Well done!" }
        if isListening { return "Say the name of the glowing letter." }
        guard let letter = session.currentLetter else { return "" }
        return "Tap the mic and say \(letter)"
    }

    // MARK: - Listening (built-in speech recognition)

    /// The speaker says the instruction again. The mic goes off while it plays (it must not hear the voice) and
    /// comes back on by itself afterwards, if it was on.
    private func hear() {
        intro?.cancel()
        listenAgain?.cancel()
        guard !session.isFinished else { return }
        let wasListening = isListening
        if wasListening { listener.stop() }
        let seconds = VoicePack.shared.say(["vo_say_letter"])
        guard wasListening else { return }
        listenAgain = Task {
            try? await Task.sleep(for: .seconds(seconds + 0.3))
            guard !Task.isCancelled, !session.isFinished else { return }
            startListening()
        }
    }

    /// One tap starts listening and the child keeps talking. Another tap stops it.
    private func talk() {
        guard !session.isFinished else { return }
        listenAgain?.cancel()
        if isListening {
            listener.stop()
        } else {
            startListening()
        }
    }

    private func startListening() {
        intro?.cancel()
        VoicePack.shared.stop()
        started = true
        Task {
            guard await listener.requestPermission() else { return }
            // Every word the recogniser hears goes into the session, one by one.
            listener.onNewWords = { words in
                withAnimation(.linear(duration: 0.4)) {
                    for word in words {
                        session.heard(word)
                    }
                }
                if session.isFinished { listener.stop() }
            }
            // Tell the recogniser to expect letter names ("tee", "aitch", …).
            listener.start(hints: LetterSoundMatcher.hints(for: session.words.joined(separator: " ")))
        }
    }

    /// While the mic is on: 6 seconds without a sound → this letter is done (counted as wrong in the session),
    /// and the glow moves to the next letter. Any sound starts the 6 seconds again.
    private func skipAfterSixQuietSeconds() async {
        var quietTenths = 0   // tenths of a second
        while quietTenths < 60 {
            try? await Task.sleep(for: .milliseconds(100))
            if Task.isCancelled || session.isFinished { return }
            if isListening && !listener.isHearingSound {
                quietTenths += 1
            } else {
                quietTenths = 0
            }
        }
        withAnimation(.linear(duration: 0.4)) { session.skipLetter() }
        if session.isFinished { listener.stop() }
    }

    private func skip() {
        listener.stop()
        VoicePack.shared.stop()
        if let onFinish { onFinish() } else { dismiss() }
    }
}

/// The golden box around the word with the glowing letter, on a soft lilac shadow.
private struct GlowBox: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        shape.fill(LinearGradient(colors: [.white, Figma.glowFill], startPoint: .top, endPoint: .bottom))
            .overlay(shape.strokeBorder(Figma.glowBorder, lineWidth: 4))
            .background(shape.fill(Color(hex: 0xA88AE7).opacity(0.28)).offset(y: 12))
    }
}

/// Shrinks its content (never grows it) so it is at most `width` wide: a row of words with a large text size still
/// fits the card.
private struct FitWidth<Content: View>: View {
    let width: CGFloat
    let content: Content
    @State private var natural: CGFloat = 0

    init(width: CGFloat, @ViewBuilder content: () -> Content) {
        self.width = width
        self.content = content()
    }

    var body: some View {
        content
            .fixedSize()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { natural = $0 }
            .scaleEffect(natural > width ? width / natural : 1)
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { SoundSafariView() }
}

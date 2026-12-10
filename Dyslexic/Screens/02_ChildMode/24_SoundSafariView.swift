// 24 · Sound Safari
// Figma: Frame 120 and Frame 121 are this one screen. Only the highlight moves.
//
// The sentence never changes: "The quick brown fox jumps over the lazy dog."
// The glowing word sits in a golden box, and its highlighted letter is bigger, on a white patch.
// The child taps the mic and says the highlighted letter (Apple's speech recognition listens):
//   • right letter                     → green, goes into session.correctLetters
//   • a different letter               → red,   goes into session.wrongLetters
//   • nothing for 6 seconds            → red,   goes into session.wrongLetters
// Then the highlight moves to the next letter.

import SwiftUI

struct SoundSafariView: View {
    /// Called by "Continue" after the last letter (used by the learning journey).
    var onFinish: (() -> Void)? = nil

    @State private var session = SoundSafariSession()
    @State private var listener = SpeechRecognizer()
    @Environment(\.dismiss) private var dismiss

    private var isListening: Bool { listener.state == .listening }

    var body: some View {
        // A Spacer above and below: the cards sit in the middle of the screen, not squeezed at the top.
        VStack(spacing: 36) {
            Spacer(minLength: 0)

            Text("Say the name of each letter in the highlighted word")
                .font(.system(size: 19, weight: .medium, design: .rounded))
                .foregroundStyle(Palette.subtitle)

            hintCard
            sentenceCard
            micCard

            Spacer(minLength: 0)
        }
        // Cards shrink to fit on smaller iPads in portrait instead of running off the screen.
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(alignment: .bottom) { hills.ignoresSafeArea() }
        .background(LinearGradient(colors: [Palette.backgroundTop, Palette.backgroundBottom],
                                   startPoint: .top, endPoint: .bottom))
        .overlay(alignment: .bottomTrailing) { fox }
        .navigationTitle("Sound Safari")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Sound Safari")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.title)
            }
            ToolbarItem(placement: .topBarTrailing) {
                skipButton
            }
        }
        // Starts again every time the highlight moves to a new letter.
        .task(id: session.current) { await skipAfterSixQuietSeconds() }
        .onDisappear {
            listener.onNewWords = nil   // lets the screen and the recogniser be freed
            listener.stop()
        }
    }

    // MARK: - Toolbar
    // The right / wrong letters are only kept in the data model (session.correctLetters,
    // session.wrongLetters, session.score); the screen doesn't show them.

    /// Leaves the activity (for when the microphone isn't working).
    private var skipButton: some View {
        Button {
            listener.stop()
            if let onFinish { onFinish() } else { dismiss() }
        } label: {
            Label("Skip", systemImage: "forward.fill")
                .labelStyle(.titleAndIcon)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(Palette.title)
        }
    }

    // MARK: - Hint card

    private var hintTitle: String {
        if session.isFinished { return "You read the whole sentence!" }
        return session.currentWord == 0 ? "Start with the glowing word!" : "Now the next glowing word!"
    }

    /// "Say each letter: T → H → E"
    private var hintSubtitle: String {
        if session.isFinished { return "Green letters were right, red letters were wrong" }
        var names: [String] = []
        for letter in session.letters(inWord: session.currentWord) {
            names.append(String(letter.capital))
        }
        return "Say each letter: " + names.joined(separator: " → ")
    }

    private var hintCard: some View {
        HStack {
            Image(systemName: "music.note")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Palette.accent)
                .frame(width: 54, height: 54)
                .background(Circle().fill(Palette.lightPurple))

            VStack(spacing: 6) {
                Text(hintTitle)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.title)
                Text(hintSubtitle)
                    .font(.system(size: 17, weight: .medium, design: .rounded))
                    .foregroundStyle(Palette.subtitle)
            }
            .frame(maxWidth: .infinity)

            // Same width as the note on the left, so the text stays in the middle.
            Spacer().frame(width: 54)
        }
        .padding(.horizontal, 22)
        .frame(maxWidth: 820)
        .frame(height: 96)
        .background(card(cornerRadius: 26))
    }

    // MARK: - Sentence card

    private var sentenceCard: some View {
        VStack(spacing: 4) {
            Text("READ THE SENTENCE")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .tracking(1.5)
                .foregroundStyle(Palette.label)

            // First row: The quick brown fox
            HStack(spacing: 34) {
                ForEach(0..<4, id: \.self) { word in
                    wordView(word)
                }
            }
            .frame(height: 120)

            // Second row: jumps over the lazy dog.
            HStack(spacing: 34) {
                ForEach(4..<session.words.count, id: \.self) { word in
                    wordView(word)
                }
            }
            .frame(height: 120)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
        .frame(maxWidth: 980)
        .background(card(cornerRadius: 36))
    }

    /// One word: a loop over its letters. The glowing word is big, in capitals, in the golden box.
    @ViewBuilder
    private func wordView(_ word: Int) -> some View {
        if word == session.currentWord {
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(session.letters(inWord: word)) { letter in
                        glowingLetter(letter)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
                .background(goldBox)

                Text("CURRENT WORD \(word + 1)/\(session.words.count)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.label)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Palette.lightPurple))
            }
        } else {
            HStack(spacing: 0) {
                ForEach(session.letters(inWord: word)) { letter in
                    Text(String(letter.shown))
                        .foregroundStyle(color(of: letter, notYet: Palette.upcomingWord))
                }
                if session.words[word].hasSuffix(".") {
                    Text(".").foregroundStyle(Palette.upcomingWord)
                }
            }
            .font(.system(size: 36, weight: .semibold, design: .rounded))
        }
    }

    /// A letter of the glowing word. The one to say now is bigger, on a white patch.
    private func glowingLetter(_ letter: SoundSafariSession.Letter) -> some View {
        let isNow = letter.id == session.current
        return Text(String(letter.capital))
            .font(.system(size: 52, weight: .bold, design: .rounded))
            .foregroundStyle(color(of: letter, notYet: Palette.letter))
            .padding(.horizontal, 6)
            .background(RoundedRectangle(cornerRadius: 12).fill(isNow ? Color.white : Color.clear))
            .scaleEffect(isNow ? 1.2 : 1)
    }

    private var goldBox: some View {
        RoundedRectangle(cornerRadius: 22)
            .fill(LinearGradient(colors: [Palette.goldTop, Palette.goldBottom], startPoint: .top, endPoint: .bottom))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(Palette.goldBorder, lineWidth: 3))
            .shadow(color: Palette.goldGlow.opacity(0.45), radius: 14, y: 6)
    }

    /// Green = said right. Red = wrong. Otherwise the colour given.
    private func color(of letter: SoundSafariSession.Letter, notYet: Color) -> Color {
        if letter.isRight == true { return Palette.success }
        if letter.isRight == false { return Palette.mistake }
        return notYet
    }

    // MARK: - Mic card

    private var micTitle: String {
        if session.isFinished { return "Amazing reading!" }
        if listener.state == .denied { return "The microphone is off" }
        if case .unavailable = listener.state { return "I can't listen right now" }
        if !isListening { return "Your turn!" }
        if session.lastAnswer == true { return "Yes! Keep going" }
        if session.lastAnswer == false { return "Oops! Let's try the next one" }
        return "I'm listening…"
    }

    private var micSubtitle: String {
        if session.isFinished {
            return "Right: \(session.correctLetters.count)   Wrong: \(session.wrongLetters.count). Tap ↻ to read again."
        }
        if listener.state == .denied { return "Ask a grown-up to allow the microphone and speech in Settings" }
        if case .unavailable(let message) = listener.state { return message }
        guard let letter = session.currentLetter else { return "" }
        return isListening ? "Now say \(letter)" : "Tap the mic and say \(letter)"
    }

    private var micCard: some View {
        HStack(spacing: 30) {
            VStack(spacing: 6) {
                Text(micTitle)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(isListening && session.lastAnswer == false ? Palette.mistake : Palette.title)
                Text(micSubtitle)
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundStyle(Palette.subtitle)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)

            if session.isFinished, let onFinish {
                Button("Continue", action: onFinish)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .buttonStyle(.borderedProminent)
                    .tint(Palette.success)
                    .controlSize(.large)
            }

            micButton
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: 600)
        .frame(height: 150)
        .background(card(cornerRadius: 32))
    }

    private var micButton: some View {
        Button(action: micTapped) {
            // ↻ when the sentence is done (tap to read again), a wave while listening, else the mic.
            Image(systemName: session.isFinished ? "arrow.clockwise" : isListening ? "waveform" : "mic.fill")
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 96, height: 96)
                .background(Circle().fill(LinearGradient(colors: [Palette.micTop, Palette.micBottom],
                                                         startPoint: .topLeading, endPoint: .bottomTrailing)))
                .padding(10)
                .background(Circle().fill(Palette.micRing))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Listening (built-in speech recognition)

    private func micTapped() {
        if session.isFinished {
            withAnimation { session.restart() }   // read again from the T of "The"
            return
        }
        if isListening {
            listener.stop()
            return
        }
        Task {
            guard await listener.requestPermission() else { return }

            // Every word the recogniser hears goes into the data model, one by one.
            listener.onNewWords = { words in
                withAnimation {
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

    /// While the mic is on: 6 seconds without a sound → this letter counts as wrong,
    /// and the highlight moves to the next letter. Any sound starts the 6 seconds again.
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
        withAnimation { session.skipLetter() }
        if session.isFinished { listener.stop() }
    }

    // MARK: - Background pieces

    /// The soft purple hills at the bottom.
    private var hills: some View {
        VStack(spacing: -170) {
            Ellipse().fill(Palette.hillLight).frame(width: 1700, height: 280)
            Ellipse().fill(Palette.hillDark).frame(width: 1900, height: 280)
        }
        .offset(y: 150)
    }

    private var fox: some View {
        Image("FoxMascot")
            .resizable()
            .scaledToFit()
            .frame(height: 210)
            .padding(.trailing, 20)
            .allowsHitTesting(false)
    }

    /// White card with a thin purple edge and a soft shadow.
    private func card(cornerRadius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(.white)
            .overlay(RoundedRectangle(cornerRadius: cornerRadius).stroke(Palette.cardBorder, lineWidth: 1.5))
            .shadow(color: Palette.cardShadow.opacity(0.08), radius: 18, y: 8)
    }
}

// MARK: - Colours (from Figma)

private enum Palette {
    static let backgroundTop = Color(hex: 0xF9F6FF)
    static let backgroundBottom = Color(hex: 0xEFE9FD)
    static let hillLight = Color(hex: 0xE3DAFA)
    static let hillDark = Color(hex: 0xCDBFF0)
    static let title = Color(hex: 0x35286A)
    static let subtitle = Color(hex: 0x6A6386)
    static let label = Color(hex: 0x8A7EC0)
    static let accent = Color(hex: 0x7B5CC9)
    static let lightPurple = Color(hex: 0xEFE8FD)
    static let cardBorder = Color(hex: 0xE8E2F8)
    static let cardShadow = Color(hex: 0x6B4FBF)

    static let upcomingWord = Color(hex: 0x9C95B6)
    static let letter = Color(hex: 0x45357E)
    static let success = Color(hex: 0x34B36B)
    static let mistake = Color(hex: 0xE5534B)

    static let goldTop = Color(hex: 0xFFF9E6)
    static let goldBottom = Color(hex: 0xFDE6AE)
    static let goldBorder = Color(hex: 0xE7C272)
    static let goldGlow = Color(hex: 0xF2C25B)

    static let micTop = Color(hex: 0x9B78E3)
    static let micBottom = Color(hex: 0x7550C9)
    static let micRing = Color(hex: 0xDFD3F8)
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { SoundSafariView() }
}

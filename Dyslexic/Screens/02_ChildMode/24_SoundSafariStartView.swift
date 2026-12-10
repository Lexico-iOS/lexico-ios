// 24 · Sound Safari – Start
// Figma: Frame 120 (page "version 2")
//
// The child reads "The quick brown fox jumps over the lazy dog." one word at a time.
// For each word they say every letter (T → H → E) into the microphone.
//
// • Live speech recognition (Apple Speech framework) listens while the mic is on.
// • A correct letter turns green with a check mark and a little hop.
// • A wrong letter turns red and wiggles, with a gentle "try again" message.
// • When a word is finished the box flashes green, sparkles burst out and a praise
//   bubble pops up; then the box glides to the next word.
//
// The fox mascot is left out on purpose; it will be added later.

import SwiftUI

struct SoundSafariStartView: View {
    /// Called after the last word (used by the learning journey).
    var onFinish: (() -> Void)? = nil

    @State private var session = SoundSafariSession(sentence: "The quick brown fox jumps over the lazy dog.")
    @State private var speech = SpeechRecognizer()
    @Namespace private var glow
    /// Lets the soft highlight slide from one letter to the next.
    @Namespace private var letterFocus
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    /// iOS Reduce Motion, or "Reduce animations" in Parent Settings.
    private var reduceMotion: Bool { systemReduceMotion || AppSettings.shared.reduceAnimations }
    @Environment(\.dismiss) private var dismiss
    /// The guided spotlight tutorial is shown only the first time.
    @AppStorage("soundSafari.tutorialSeen") private var tutorialSeen = false
    @State private var coachStep: CoachStep?

    var body: some View {
        GeometryReader { geo in
            let s = scale(for: geo.size)
            ZStack(alignment: .bottom) {
                LinearGradient(
                    colors: [Palette.backgroundTop, Palette.backgroundBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )

                AnimatedWaveBackground()
                    .frame(height: 280 * s)

                VStack(spacing: 0) {
                    header(s)
                    hintCard(s)
                        .padding(.top, 30 * s)
                    sentenceCard(s)
                        .padding(.top, 36 * s)
                    micCard(s)
                        .padding(.top, 36 * s)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .ignoresSafeArea()
            // Guided tutorial: dims everything except the one thing to tap.
            .overlayPreferenceValue(CoachAnchorKey.self) { anchors in
                if let step = coachStep, let anchor = anchors[step.target] {
                    CoachMarkOverlay(step: step, anchor: anchor, scale: s, onTargetTap: coachTargetTapped)
                        .transition(.opacity)
                }
            }
            // Skip (for when the microphone or the voice isn't working). It sits above the
            // tutorial so it always works.
            .overlay(alignment: .topTrailing) {
                skipButton(s)
                    .padding(.top, 16 * s)
                    .padding(.trailing, 40 * s)
            }
        }
        .onAppear(perform: startTutorialIfNeeded)
        .onDisappear { stopListening() }
    }

    // MARK: - Guided tutorial

    private func startTutorialIfNeeded() {
        guard !tutorialSeen, coachStep == nil else { return }
        Task {
            // Let the screen settle before dimming it.
            try? await Task.sleep(for: .milliseconds(600))
            withAnimation(.easeOut(duration: 0.45)) { coachStep = .word }
        }
    }

    private func coachTargetTapped() {
        switch coachStep {
        case .word:
            // The spotlight glides from the word to the mic.
            withAnimation(.spring(duration: 0.65, bounce: 0.15)) { coachStep = .mic }
        case .mic:
            withAnimation(.easeOut(duration: 0.35)) { coachStep = nil }
            tutorialSeen = true
            micTapped()   // the tap also starts listening, exactly like a normal mic tap
        case nil:
            break
        }
    }

    /// Figma is drawn at 1366 × 1024. Scale everything so it fits any iPad, in either orientation.
    private func scale(for size: CGSize) -> CGFloat {
        min(size.width / 1200, size.height / 1000, 1.15)
    }

    // MARK: - Header

    private func header(_ s: CGFloat) -> some View {
        VStack(spacing: 10 * s) {
            Text("Sound Safari")
                .font(.system(size: TextSize.scaled(46 * s), weight: .bold, design: .rounded))
                .foregroundStyle(Palette.title)
            Text("Say the sound of each letter in the highlighted word")
                .font(.system(size: TextSize.scaled(21 * s), weight: .medium, design: .rounded))
                .foregroundStyle(Palette.subtitle)
        }
        .multilineTextAlignment(.center)
    }

    private func skipButton(_ s: CGFloat) -> some View {
        Button(action: skip) {
            HStack(spacing: 6 * s) {
                Text("Skip")
                Image(systemName: "forward.fill").font(.system(size: TextSize.scaled(14 * s), weight: .bold))
            }
            .font(.system(size: TextSize.scaled(19 * s), weight: .heavy, design: .rounded))
            .foregroundStyle(Palette.title)
            .padding(.horizontal, 24 * s)
            .frame(height: 52 * s)
            .background(Capsule().fill(.white))
            .shadow(color: .black.opacity(0.08), radius: 6 * s, y: 3 * s)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Skips this activity")
    }

    private func skip() {
        stopListening()
        coachStep = nil
        if let onFinish { onFinish() } else { dismiss() }
    }

    // MARK: - Hint card

    private var hintTitle: String {
        if session.isFinished { return "You read the whole sentence!" }
        if session.isCelebrating { return "You did it!" }
        return session.currentWordIndex == 0 ? "Start with the glowing word!" : "Now the next glowing word!"
    }

    private func hintCard(_ s: CGFloat) -> some View {
        HStack(spacing: 0) {
            Circle()
                .fill(Palette.noteCircle)
                .frame(width: 58 * s, height: 58 * s)
                .overlay {
                    Image(systemName: "music.note")
                        .font(.system(size: TextSize.scaled(24 * s), weight: .semibold))
                        .foregroundStyle(Palette.accent)
                }

            VStack(spacing: 8 * s) {
                Text(hintTitle)
                    .font(.system(size: TextSize.scaled(27 * s), weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.title)
                    .contentTransition(.opacity)

                HStack(spacing: 10 * s) {
                    Text("Say each letter sound:")
                        .font(.system(size: TextSize.scaled(18 * s), weight: .medium, design: .rounded))
                        .foregroundStyle(Palette.subtitle)
                    letterSequence(s)
                }
            }
            .frame(maxWidth: .infinity)

            // Balances the circle on the left so the text stays centred.
            Color.clear.frame(width: 58 * s, height: 1)
        }
        .padding(.horizontal, 26 * s)
        .frame(width: 960 * s, height: 112 * s)
        .safariCard(cornerRadius: 28 * s, scale: s)
    }

    /// "T → H → E" as little letter tiles that mirror the big letters' states.
    private func letterSequence(_ s: CGFloat) -> some View {
        let letters = session.currentWord.letters
        return HStack(spacing: 6 * s) {
            ForEach(Array(letters.enumerated()), id: \.offset) { index, letter in
                HintTile(letter: letter, state: letterState(at: index), scale: s)
                if index < letters.count - 1 {
                    Image(systemName: "arrow.right")
                        .font(.system(size: TextSize.scaled(12 * s), weight: .heavy))
                        .foregroundStyle(Palette.subtitle.opacity(0.55))
                }
            }
        }
        .id(session.currentWordIndex)
        .transition(.opacity)
    }

    private func letterState(at index: Int) -> LetterState {
        if index < session.heardLetterCount { return .heard }
        if let mistake = session.mistake, mistake.letterIndex == index { return .wrong }
        // The letter to say next is always shown in focus, so the child knows where to start
        // even before tapping the mic.
        if !session.isCelebrating && !session.isFinished && index == session.heardLetterCount { return .next }
        return .pending
    }

    // MARK: - Sentence card

    private func sentenceCard(_ s: CGFloat) -> some View {
        let half = session.words.count / 2
        let rows = [Array(0..<half), Array(half..<session.words.count)]

        return VStack(spacing: 0) {
            Text("READ THE SENTENCE")
                .font(.system(size: TextSize.scaled(15 * s), weight: .bold, design: .rounded))
                .tracking(1.6 * s)
                .foregroundStyle(Palette.label)
                .padding(.bottom, 6 * s)

            ForEach(rows, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(row, id: \.self) { index in
                        wordCell(index, s)
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 128 * s)
                // A soft dotted reading line under each row helps the eye stay on track.
                .background(alignment: .bottom) {
                    ReadingTrail()
                        .stroke(Palette.trail, style: StrokeStyle(lineWidth: 3 * s, lineCap: .round, dash: [0.1, 12 * s]))
                        .frame(height: 3 * s)
                        .padding(.horizontal, 24 * s)
                        .padding(.bottom, 10 * s)
                }
            }
        }
        .padding(.horizontal, 30 * s)
        .padding(.top, 22 * s)
        .padding(.bottom, 16 * s)
        .frame(width: 1140 * s)
        .safariCard(cornerRadius: 40 * s, scale: s)
    }

    @ViewBuilder
    private func wordCell(_ index: Int, _ s: CGFloat) -> some View {
        let word = session.words[index]
        if index == session.currentWordIndex {
            activeWord(word, s)
                .transition(Self.wordSwap)
        } else if index < session.currentWordIndex {
            DoneWord(text: word.text, scale: s)
                .transition(Self.wordSwap)
        } else {
            Text(word.text)
                .font(.system(size: TextSize.scaled(40 * s), weight: .semibold, design: .rounded))
                .tracking(1.2 * s)
                .foregroundStyle(Palette.upcomingWord)
                .fixedSize()
                .transition(Self.wordSwap)
        }
    }

    /// The outgoing text fades out quickly and the incoming text fades in once the
    /// golden box is on its way, so the two never sit on top of each other.
    private static let wordSwap: AnyTransition = .asymmetric(
        insertion: .opacity.combined(with: .scale(scale: 0.92))
            .animation(.easeOut(duration: 0.35).delay(0.18)),
        removal: .opacity.animation(.easeIn(duration: 0.12))
    )

    /// The glowing word: uppercase letters inside the golden box, each with a status badge underneath.
    private func activeWord(_ word: SafariWord, _ s: CGFloat) -> some View {
        let characters = Array(word.text.uppercased())
        var letterIndex = -1
        let letterIndices: [Int?] = characters.map { ch in
            guard ch.isLetter else { return nil }
            letterIndex += 1
            return letterIndex
        }
        let success = session.isCelebrating || session.isFinished

        return HStack(alignment: .lastTextBaseline, spacing: 22 * s) {
            ForEach(Array(characters.enumerated()), id: \.offset) { position, character in
                if let index = letterIndices[position] {
                    GlowLetter(
                        character: character,
                        state: letterState(at: index),
                        shakeTrigger: session.mistake?.letterIndex == index ? session.mistake?.id : nil,
                        focus: letterFocus,
                        scale: s
                    )
                } else {
                    // Punctuation such as "." has no sound, so it never takes focus.
                    Text(String(character))
                        .font(.system(size: TextSize.scaled(56 * s), weight: .bold, design: .rounded))
                        .foregroundStyle(Palette.letterUpcoming)
                        .fixedSize()
                }
            }
        }
        .fixedSize()
        .padding(.horizontal, 30 * s)
        .padding(.top, 36 * s)   // room for the active letter to lift up
        .padding(.bottom, 14 * s)
        .background {
            GoldBox(success: success, scale: s)
                .matchedGeometryEffect(id: "glowBox", in: glow)
        }
        // The whole word does one gentle, happy hop when it is finished.
        .keyframeAnimator(initialValue: 0.0, trigger: session.completedWordCount) { content, hop in
            content
                .scaleEffect(1 + hop * 0.06)
                .offset(y: -hop * 8 * s)
        } keyframes: { _ in
            SpringKeyframe(reduceMotion ? 0 : 1, duration: 0.2)
            SpringKeyframe(0, duration: 0.5, spring: .bouncy)
        }
        .overlay {
            if session.isCelebrating {
                SparkleBurst(scale: s)
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .top) {
            if session.isCelebrating {
                PraiseBubble(text: praise, scale: s)
                    .offset(y: -64 * s)
                    .transition(.scale(scale: 0.4, anchor: .bottom).combined(with: .opacity))
            } else if session.isFinished {
                CelebrationStars(scale: s)
                    .offset(y: -34 * s)
                    .transition(.scale(scale: 0.3).combined(with: .opacity))
            }
        }
        .anchorPreference(key: CoachAnchorKey.self, value: .bounds) { [.word: $0] }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Current word: \(word.text)")
    }

    private var praise: String {
        let options = ["Great job!", "Super!", "Well done!", "Awesome!", "You got it!", "Brilliant!"]
        return options[session.completedWordCount % options.count]
    }

    // MARK: - Mic card

    private var micTitle: String {
        if session.isFinished { return "Amazing reading!" }
        switch speech.state {
        case .denied: return "The microphone is off"
        case .unavailable: return "I can't listen right now"
        default: break
        }
        if session.isCelebrating { return praise }
        if session.mistake != nil { return "So close!" }
        return session.isListening ? "I'm listening…" : "Your turn!"
    }

    private var micSubtitle: String {
        if session.isFinished { return "Tap the mic to read it again" }
        switch speech.state {
        case .denied: return "Ask a grown-up to allow the microphone and speech in Settings"
        case .unavailable(let message): return message
        default: break
        }
        if session.isCelebrating { return "Get ready for the next word" }
        if let mistake = session.mistake, let expected = session.expectedLetter {
            return "That sounded like “\(mistake.heard)”. Let's try “\(expected)” again"
        }
        let letters = session.currentWord.letters.map(String.init).joined(separator: ", ")
        if session.isListening, let expected = session.expectedLetter {
            return "Now say “\(expected)”"
        }
        return "Tap the mic and say \(letters)"
    }

    private func micCard(_ s: CGFloat) -> some View {
        HStack(spacing: 36 * s) {
            VStack(spacing: 6 * s) {
                Text(micTitle)
                    .font(.system(size: TextSize.scaled(30 * s), weight: .bold, design: .rounded))
                    .foregroundStyle(session.mistake != nil ? Palette.mistake : Palette.title)
                Text(micSubtitle)
                    .font(.system(size: TextSize.scaled(18 * s), weight: .medium, design: .rounded))
                    .foregroundStyle(Palette.subtitle)
                    .multilineTextAlignment(.center)
            }
            .contentTransition(.opacity)
            .animation(.easeInOut(duration: 0.2), value: micTitle)
            .frame(maxWidth: .infinity)

            MicButton(
                isListening: session.isListening,
                level: speech.level,
                isInviting: !session.isListening && !session.isFinished,
                scale: s,
                action: micTapped
            )
            .anchorPreference(key: CoachAnchorKey.self, value: .bounds) { [.mic: $0] }
        }
        .padding(.leading, 40 * s)
        .padding(.trailing, 34 * s)
        .frame(width: 670 * s, height: 188 * s)
        .safariCard(cornerRadius: 34 * s, scale: s)
    }

    // MARK: - Listening

    private func micTapped() {
        if session.isFinished {
            session.restart()
            return
        }
        if session.isListening {
            stopListening()
            return
        }
        Task {
            guard await speech.requestPermission() else { return }
            startListening()
        }
    }

    private func startListening() {
        speech.onNewWords = { words in handleSpoken(words) }
        speech.start(hints: LetterSoundMatcher.hints(for: session.currentWord))
        guard speech.state == .listening else { return }
        withAnimation(.easeInOut(duration: 0.25)) { session.isListening = true }
    }

    private func stopListening() {
        speech.stop()
        withAnimation(.easeInOut(duration: 0.25)) { session.isListening = false }
    }

    /// Feeds each newly recognised word into the session, one at a time.
    private func handleSpoken(_ words: [String]) {
        for word in words {
            guard session.isListening, !session.isCelebrating else { return }

            if session.didHearWord(word) == .wordComplete {
                finishWord()
                return
            }

            // Spelled-out letters said quickly can arrive as one chunk in capitals ("TH"):
            // walk through it letter by letter. Ordinary lowercase words are ignored,
            // so chatter like "okay" or "yes" is never marked as a mistake.
            let letters = word.filter(\.isLetter)
            let chunk: [Set<Character>]
            let single = LetterSoundMatcher.candidates(for: word)
            if !single.isEmpty {
                chunk = [single]
            } else if (2...4).contains(letters.count), letters == letters.uppercased() {
                chunk = letters.map { [$0] }
            } else {
                continue
            }

            for candidates in chunk {
                switch session.didHear(candidates: candidates) {
                case .wordComplete:
                    finishWord()
                    return
                case .wrong:
                    if let id = session.mistake?.id {
                        Task {
                            try? await Task.sleep(for: .milliseconds(1600))
                            session.clearMistake(id)
                        }
                    }
                default:
                    break
                }
            }
        }
    }

    /// Lets the celebration play, then moves on and keeps listening for the next word.
    private func finishWord() {
        Task {
            try? await Task.sleep(for: .milliseconds(1300))
            session.advanceToNextWord()
            if session.isFinished {
                speech.stop()
                if let onFinish {
                    try? await Task.sleep(for: .seconds(2.5))
                    onFinish()
                }
            } else if session.isListening {
                // A fresh recognition pass per word, biased towards that word's letters.
                speech.start(hints: LetterSoundMatcher.hints(for: session.currentWord))
            }
        }
    }
}

// MARK: - Letter states

private enum LetterState {
    case pending, next, heard, wrong
}

/// One big letter in the glowing word. The letters themselves show what to do:
/// • upcoming – normal size, calm neutral colour
/// • active – about 22% bigger, floats gently above the line on a soft highlight
/// • correct – turns green with a small bounce, then focus slides to the next letter
/// • wrong – turns red with a little wiggle, then returns to active so the child can try again
private struct GlowLetter: View {
    let character: Character
    let state: LetterState
    let shakeTrigger: UUID?
    let focus: Namespace.ID
    let scale: CGFloat

    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    /// iOS Reduce Motion, or "Reduce animations" in Parent Settings.
    private var reduceMotion: Bool { systemReduceMotion || AppSettings.shared.reduceAnimations }

    private var isFocused: Bool { state == .next || state == .wrong }

    private var color: Color {
        switch state {
        case .heard: Palette.success
        case .wrong: Palette.mistake
        case .next: Palette.letterPending
        case .pending: Palette.letterUpcoming
        }
    }

    var body: some View {
        Text(String(character))
            .font(.system(size: TextSize.scaled(56 * scale), weight: .bold, design: .rounded))
            .foregroundStyle(color)
            .fixedSize()
            .scaleEffect(isFocused ? 1.22 : 1, anchor: .bottom)
            .offset(y: isFocused ? -8 * scale : 0)
            // Soft highlight behind the active letter; it slides to the next letter.
            .background {
                if isFocused {
                    RoundedRectangle(cornerRadius: 16 * scale, style: .continuous)
                        .fill(state == .wrong ? Palette.mistakeSoft : Palette.focusSoft)
                        .overlay {
                            RoundedRectangle(cornerRadius: 16 * scale, style: .continuous)
                                .strokeBorder(state == .wrong ? Palette.mistake.opacity(0.35) : Palette.accent.opacity(0.25),
                                              lineWidth: 2 * scale)
                        }
                        .padding(.horizontal, -10 * scale)
                        .padding(.top, -14 * scale)
                        .padding(.bottom, -4 * scale)
                        .offset(y: -8 * scale)
                        .matchedGeometryEffect(id: "focus", in: focus)
                }
            }
            // Active: a slow, gentle float.
            .phaseAnimator(state == .next && !reduceMotion ? [0.0, 1.0] : [0.0]) { content, phase in
                content.offset(y: -phase * 4 * scale)
            } animation: { _ in
                .easeInOut(duration: 1.3)
            }
            // Correct: a small happy bounce.
            .keyframeAnimator(initialValue: 0.0, trigger: state == .heard) { content, lift in
                content
                    .offset(y: -lift * 10 * scale)
                    .scaleEffect(1 + lift * 0.12, anchor: .bottom)
            } keyframes: { _ in
                SpringKeyframe(state == .heard && !reduceMotion ? 1.0 : 0.0, duration: 0.15)
                SpringKeyframe(0.0, duration: 0.4, spring: .bouncy)
            }
            // Wrong: a gentle side-to-side wiggle.
            .keyframeAnimator(initialValue: 0.0, trigger: shakeTrigger) { content, x in
                content.offset(x: x * scale)
            } keyframes: { _ in
                let amount: CGFloat = shakeTrigger == nil || reduceMotion ? 0 : 1
                CubicKeyframe(-8 * amount, duration: 0.07)
                CubicKeyframe(8 * amount, duration: 0.09)
                CubicKeyframe(-5 * amount, duration: 0.09)
                CubicKeyframe(3 * amount, duration: 0.08)
                CubicKeyframe(0, duration: 0.08)
            }
            .animation(.spring(duration: 0.45, bounce: 0.25), value: state)
            .accessibilityHidden(true)
    }
}

// MARK: - Golden box

private struct GoldBox: View {
    /// Turns the border green with a soft green glow when the word is finished.
    let success: Bool
    let scale: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 24 * scale, style: .continuous)
        shape
            .fill(
                LinearGradient(
                    colors: [Palette.goldTop, Palette.goldBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay {
                // A soft highlight along the top edge, like a glossy sticker.
                shape.strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.9), Palette.goldBorder], startPoint: .top, endPoint: .bottom),
                    lineWidth: 3 * scale
                )
            }
            .overlay {
                shape
                    .strokeBorder(Palette.success, lineWidth: 4 * scale)
                    .opacity(success ? 1 : 0)
            }
            .shadow(
                color: (success ? Palette.success : Palette.goldGlow).opacity(success ? 0.55 : 0.45),
                radius: (success ? 24 : 18) * scale,
                y: 6 * scale
            )
            .animation(.easeOut(duration: 0.3), value: success)
    }
}

// MARK: - Finished words

/// A word the child has already read: soft green pill with a paw-print stamp.
private struct DoneWord: View {
    let text: String
    let scale: CGFloat
    @State private var stamped = false

    var body: some View {
        Text(text)
            .font(.system(size: TextSize.scaled(40 * scale), weight: .semibold, design: .rounded))
            .tracking(1.2 * scale)
            .foregroundStyle(Palette.doneWord)
            .fixedSize()
            .padding(.horizontal, 18 * scale)
            .padding(.vertical, 6 * scale)
            .background {
                RoundedRectangle(cornerRadius: 18 * scale, style: .continuous)
                    .fill(Palette.successSoft)
            }
            .overlay(alignment: .topTrailing) {
                Circle()
                    .fill(Palette.success)
                    .frame(width: 30 * scale, height: 30 * scale)
                    .overlay {
                        Image(systemName: "pawprint.fill")
                            .font(.system(size: TextSize.scaled(14 * scale), weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .overlay(Circle().strokeBorder(.white, lineWidth: 2.5 * scale))
                    .rotationEffect(.degrees(stamped ? -10 : -60))
                    .scaleEffect(stamped ? 1 : 0.1)
                    .opacity(stamped ? 1 : 0)
                    .offset(x: 12 * scale, y: -12 * scale)
            }
            .onAppear {
                withAnimation(.spring(duration: 0.5, bounce: 0.5).delay(0.25)) { stamped = true }
            }
            .accessibilityLabel("\(text), done")
    }
}

// MARK: - Celebration pieces

/// Little stars and dots that fly out of the box and fade, once.
private struct SparkleBurst: View {
    let scale: CGFloat
    @State private var burst = false

    private let pieces: [(angle: Double, distance: CGFloat, symbol: String, size: CGFloat)] = [
        (-80, 120, "star.fill", 20), (-35, 140, "circle.fill", 10), (5, 150, "star.fill", 16),
        (40, 135, "sparkle", 20), (85, 110, "circle.fill", 9), (130, 130, "star.fill", 18),
        (175, 150, "sparkle", 16), (-130, 135, "circle.fill", 11), (-170, 140, "star.fill", 15),
    ]

    var body: some View {
        ZStack {
            ForEach(Array(pieces.enumerated()), id: \.offset) { index, piece in
                let radians = piece.angle * .pi / 180
                Image(systemName: piece.symbol)
                    .font(.system(size: TextSize.scaled(piece.size * scale), weight: .bold))
                    .foregroundStyle(index.isMultiple(of: 2) ? Palette.starBottom : Palette.success)
                    .offset(
                        x: burst ? cos(radians) * piece.distance * scale : 0,
                        y: burst ? sin(radians) * piece.distance * 0.7 * scale : 0
                    )
                    .scaleEffect(burst ? 1 : 0.3)
                    .opacity(burst ? 0 : 1)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.9)) { burst = true }
        }
        .accessibilityHidden(true)
    }
}

/// "Great job!" speech bubble that pops up above the finished word.
private struct PraiseBubble: View {
    let text: String
    let scale: CGFloat

    var body: some View {
        Text(text)
            .font(.system(size: TextSize.scaled(22 * scale), weight: .heavy, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 18 * scale)
            .padding(.vertical, 9 * scale)
            .background(Capsule().fill(Palette.success))
            .overlay(alignment: .bottom) {
                Triangle()
                    .fill(Palette.success)
                    .frame(width: 18 * scale, height: 10 * scale)
                    .offset(y: 9 * scale)
            }
            .shadow(color: Palette.success.opacity(0.35), radius: 8 * scale, y: 4 * scale)
            .fixedSize()
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct CelebrationStars: View {
    let scale: CGFloat

    var body: some View {
        HStack(alignment: .bottom, spacing: 6 * scale) {
            star(size: 18, tilt: -14)
            star(size: 26, tilt: 0)
                .offset(y: -6 * scale)
            star(size: 18, tilt: 14)
        }
        .accessibilityHidden(true)
    }

    private func star(size: CGFloat, tilt: Double) -> some View {
        Image(systemName: "star.fill")
            .font(.system(size: TextSize.scaled(size * scale)))
            .foregroundStyle(
                LinearGradient(colors: [Palette.starTop, Palette.starBottom], startPoint: .top, endPoint: .bottom)
            )
            .shadow(color: Palette.goldGlow.opacity(0.5), radius: 4 * scale, y: 2 * scale)
            .rotationEffect(.degrees(tilt))
    }
}

// MARK: - Hint letter tile

private struct HintTile: View {
    let letter: Character
    let state: LetterState
    let scale: CGFloat

    private var fill: Color {
        switch state {
        case .heard: Palette.success
        case .wrong: Palette.mistake
        case .next: .white
        case .pending: Palette.noteCircle
        }
    }

    var body: some View {
        Text(String(letter))
            .font(.system(size: TextSize.scaled(17 * scale), weight: .heavy, design: .rounded))
            .foregroundStyle(state == .heard || state == .wrong ? .white : Palette.title)
            .frame(width: 30 * scale, height: 30 * scale)
            .background {
                RoundedRectangle(cornerRadius: 9 * scale, style: .continuous).fill(fill)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 9 * scale, style: .continuous)
                    .strokeBorder(Palette.accent, lineWidth: state == .next ? 2 * scale : 0)
            }
            .scaleEffect(state == .next ? 1.1 : 1)
            .animation(.spring(duration: 0.3, bounce: 0.35), value: state)
    }
}

// MARK: - Reading trail

private struct ReadingTrail: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

// MARK: - Mic button

private struct MicButton: View {
    let isListening: Bool
    /// Live microphone loudness 0…1; the glow ring grows with the child's voice.
    let level: Double
    /// When idle, the button gently "breathes" to invite the child to tap it.
    let isInviting: Bool
    let scale: CGFloat
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    /// iOS Reduce Motion, or "Reduce animations" in Parent Settings.
    private var reduceMotion: Bool { systemReduceMotion || AppSettings.shared.reduceAnimations }

    var body: some View {
        Button(action: action) {
            ZStack {
                if isListening {
                    Circle()
                        .fill(Palette.micTop.opacity(0.22))
                        .frame(width: 124 * scale, height: 124 * scale)
                        .scaleEffect(1 + level * 0.45)
                        .animation(.easeOut(duration: 0.12), value: level)
                }
                Circle()
                    .fill(Palette.micRing)
                    .frame(width: 124 * scale, height: 124 * scale)
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Palette.micTop, Palette.micBottom],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay {
                        Circle().strokeBorder(.white.opacity(0.25), lineWidth: 2 * scale)
                    }
                    .frame(width: 104 * scale, height: 104 * scale)
                    .shadow(color: Palette.micBottom.opacity(0.35), radius: 10 * scale, y: 5 * scale)
                Image(systemName: isListening ? "waveform" : "mic.fill")
                    .font(.system(size: TextSize.scaled(42 * scale), weight: .semibold))
                    .foregroundStyle(.white)
                    .symbolEffect(.variableColor.iterative, isActive: isListening)
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(width: 124 * scale, height: 124 * scale)
            .phaseAnimator(isInviting && !reduceMotion ? [1.0, 1.045] : [1.0]) { content, phase in
                content.scaleEffect(phase)
            } animation: { _ in
                .easeInOut(duration: 1.4)
            }
            .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(isListening ? "Stop listening" : "Start speaking")
    }
}

/// Squishes slightly under the finger, like a real toy button.
private struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.4), value: configuration.isPressed)
    }
}

// MARK: - Guided tutorial (spotlight / coach marks)

private enum CoachStep {
    case word, mic

    var target: CoachTarget {
        switch self {
        case .word: .word
        case .mic: .mic
        }
    }

    var title: String {
        switch self {
        case .word: "This is your word!"
        case .mic: "Tap here to talk!"
        }
    }

    var icon: String {
        switch self {
        case .word: "eye.fill"
        case .mic: "mic.fill"
        }
    }
}

private enum CoachTarget: Hashable {
    case word, mic
}

/// Collects the on-screen frames of the things the tutorial can point at.
private struct CoachAnchorKey: PreferenceKey {
    static let defaultValue: [CoachTarget: Anchor<CGRect>] = [:]
    static func reduce(value: inout [CoachTarget: Anchor<CGRect>], nextValue: () -> [CoachTarget: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

/// Dims the whole screen except one element, points at it with a tapping hand and a short
/// message, and only lets that element be tapped.
private struct CoachMarkOverlay: View {
    let step: CoachStep
    let anchor: Anchor<CGRect>
    let scale: CGFloat
    let onTargetTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    /// iOS Reduce Motion, or "Reduce animations" in Parent Settings.
    private var reduceMotion: Bool { systemReduceMotion || AppSettings.shared.reduceAnimations }

    var body: some View {
        GeometryReader { proxy in
            let hole = holeRect(proxy[anchor])
            let corner = step == .mic ? hole.width / 2 : 30 * scale
            let bubbleAbove = hole.midY > proxy.size.height * 0.55

            ZStack(alignment: .topLeading) {
                // Dimmed screen with a see-through window over the target.
                SpotlightShape(hole: hole, cornerRadius: corner)
                    .fill(Color.black.opacity(0.55), style: FillStyle(eoFill: true))

                // Soft pulsing ring around the window.
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .stroke(.white, lineWidth: 4 * scale)
                    .frame(width: hole.width, height: hole.height)
                    .phaseAnimator(reduceMotion ? [0.0] : [0.0, 1.0]) { content, pulse in
                        content
                            .scaleEffect(1 + pulse * 0.06)
                            .opacity(1 - pulse * 0.5)
                    } animation: { _ in .easeInOut(duration: 0.9) }
                    .position(x: hole.midX, y: hole.midY)

                // A little hand that taps on the target.
                Image(systemName: "hand.point.up.left.fill")
                    .font(.system(size: TextSize.scaled(54 * scale)))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.25), radius: 6 * scale, y: 3 * scale)
                    .phaseAnimator(reduceMotion ? [0.0] : [0.0, 1.0]) { content, tap in
                        content
                            .offset(x: -tap * 8 * scale, y: -tap * 12 * scale)
                            .scaleEffect(1 - tap * 0.08)
                    } animation: { _ in .easeInOut(duration: 0.7) }
                    .position(x: hole.maxX - 10 * scale, y: hole.maxY + 22 * scale)
                    .allowsHitTesting(false)

                // Short instruction in a friendly bubble.
                CoachBubble(text: step.title, icon: step.icon, scale: scale)
                    .fixedSize()
                    .position(
                        x: min(max(hole.midX, 200 * scale), proxy.size.width - 200 * scale),
                        y: bubbleAbove ? hole.minY - 64 * scale : hole.maxY + 96 * scale
                    )
                    .id(step)
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
            }
            // Only taps inside the bright window count; everything else is blocked.
            .contentShape(Rectangle())
            .gesture(
                SpatialTapGesture().onEnded { tap in
                    if hole.insetBy(dx: -10 * scale, dy: -10 * scale).contains(tap.location) {
                        onTargetTap()
                    }
                }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(step.title)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { onTargetTap() }
        }
        .ignoresSafeArea()
    }

    /// The target's frame with a little breathing room around it.
    private func holeRect(_ frame: CGRect) -> CGRect {
        let padding = (step == .mic ? 12 : 16) * scale
        if step == .mic {
            // Keep the mic window perfectly round.
            let side = max(frame.width, frame.height) + padding * 2
            return CGRect(x: frame.midX - side / 2, y: frame.midY - side / 2, width: side, height: side)
        }
        return frame.insetBy(dx: -padding, dy: -padding)
    }
}

/// The dim layer: the whole screen minus a rounded window. The window's position and size
/// animate, so the spotlight glides smoothly from one step to the next.
private struct SpotlightShape: Shape {
    var hole: CGRect
    var cornerRadius: CGFloat

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGFloat>> {
        get {
            AnimatablePair(
                AnimatablePair(hole.origin.x, hole.origin.y),
                AnimatablePair(AnimatablePair(hole.size.width, hole.size.height), cornerRadius)
            )
        }
        set {
            hole = CGRect(
                x: newValue.first.first,
                y: newValue.first.second,
                width: newValue.second.first.first,
                height: newValue.second.first.second
            )
            cornerRadius = newValue.second.second
        }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addRoundedRect(in: hole, cornerSize: CGSize(width: cornerRadius, height: cornerRadius), style: .continuous)
        return path
    }
}

private struct CoachBubble: View {
    let text: String
    let icon: String
    let scale: CGFloat

    var body: some View {
        HStack(spacing: 12 * scale) {
            Image(systemName: icon)
                .font(.system(size: TextSize.scaled(22 * scale), weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 44 * scale, height: 44 * scale)
                .background(Circle().fill(Palette.accent))
            Text(text)
                .font(.system(size: TextSize.scaled(28 * scale), weight: .heavy, design: .rounded))
                .foregroundStyle(Palette.title)
        }
        .padding(.leading, 12 * scale)
        .padding(.trailing, 26 * scale)
        .padding(.vertical, 12 * scale)
        .background(Capsule().fill(.white))
        .shadow(color: .black.opacity(0.2), radius: 14 * scale, y: 6 * scale)
    }
}

// MARK: - Styling

private enum Palette {
    static let backgroundTop = Color(hex: 0xF9F6FF)
    static let backgroundBottom = Color(hex: 0xEFE9FD)
    static let title = Color(hex: 0x35286A)
    static let subtitle = Color(hex: 0x6A6386)
    static let label = Color(hex: 0x8A7EC0)
    static let accent = Color(hex: 0x7B5CC9)
    static let noteCircle = Color(hex: 0xEFE8FD)
    static let cardBorder = Color(hex: 0xE8E2F8)
    static let cardShadow = Color(hex: 0x6B4FBF)

    static let upcomingWord = Color(hex: 0x9C95B6)
    static let doneWord = Color(hex: 0x23774B)
    static let trail = Color(hex: 0xE3DBFA)

    /// Friendly green for "correct" (matches the green used in the other Figma games).
    static let success = Color(hex: 0x34B36B)
    static let successSoft = Color(hex: 0xE4F6EB)
    /// Soft coral red for "try again" – clear, but not alarming.
    static let mistake = Color(hex: 0xE5534B)

    static let goldTop = Color(hex: 0xFFF9E6)
    static let goldBottom = Color(hex: 0xFDE6AE)
    static let goldBorder = Color(hex: 0xE7C272)
    static let goldGlow = Color(hex: 0xF2C25B)
    static let letterPending = Color(hex: 0x45357E)
    /// Calm, neutral colour for letters that aren't in focus yet.
    static let letterUpcoming = Color(hex: 0x8C84A8)
    /// Soft highlight behind the active letter.
    static let focusSoft = Color.white.opacity(0.85)
    static let mistakeSoft = Color(hex: 0xFDE7E5)
    static let starTop = Color(hex: 0xFFD966)
    static let starBottom = Color(hex: 0xF5A623)


    static let micTop = Color(hex: 0x9B78E3)
    static let micBottom = Color(hex: 0x7550C9)
    static let micRing = Color(hex: 0xDFD3F8)
}

private extension View {
    func safariCard(cornerRadius: CGFloat, scale: CGFloat) -> some View {
        background {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(.white)
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Palette.cardBorder, lineWidth: 1.5 * scale)
                }
                // Two soft shadows: a tight one for the edge and a wide one for lift.
                .shadow(color: Palette.cardShadow.opacity(0.06), radius: 2 * scale, y: 1 * scale)
                .shadow(color: Palette.cardShadow.opacity(0.08), radius: 22 * scale, y: 10 * scale)
        }
    }
}

#Preview(traits: .landscapeLeft) {
    SoundSafariStartView()
}

#Preview("Portrait", traits: .portrait) {
    SoundSafariStartView()
}

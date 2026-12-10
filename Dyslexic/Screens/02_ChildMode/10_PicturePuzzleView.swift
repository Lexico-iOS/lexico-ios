// 10 · Picture Puzzle
// Figma: Frame 20 (page "version 2"), with its right answer (Frame 29) and wrong answer
// (Frame 65) as the same springy sheets used in Listen & Match.
//
// "Which one starts with D?" Three picture cards; tapping a card picks it (and says the word),
// "Check" checks it. Three rounds: Dog / Van / Lion, Duck / Cat / Sun, Drum / Apple / Fish.
// • Right: the card turns green and pops, the boy hops, "Correct! · N right so far".
// • Wrong: the card wiggles and goes soft pink, a friendly "Oops! Not this time" sheet.
// • Lives: hidden at first; the first mistake is free, then each mistake takes one heart.

import SwiftUI

struct PicturePuzzleView: View {
    enum Feedback: Equatable { case right, wrong }

    /// Lets the 11 / 12 screens open straight on the right or wrong state.
    var startWith: Feedback? = nil
    /// Called after the last round (used by the learning journey).
    var onFinish: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var speech = SpeechService.shared

    @State private var round = 0
    @State private var cards: [Picture] = []
    @State private var picked: Picture?
    @State private var feedback: Feedback?
    @State private var rightCount = 0
    @State private var hearts = 3
    @State private var heartsVisible = false
    @State private var shake = 0
    @State private var hop = 0
    @State private var showIntro = true

    struct Picture: Identifiable, Equatable {
        let name: String
        let emoji: String
        let tint: UInt32
        var id: String { name }
        var startsWithD: Bool { name.lowercased().hasPrefix("d") }
    }

    private static let rounds: [[Picture]] = [
        [Picture(name: "Dog", emoji: "🐶", tint: 0xE2EDD9), Picture(name: "Van", emoji: "🚐", tint: 0xDCE8F5), Picture(name: "Lion", emoji: "🦁", tint: 0xFBEBC8)],
        [Picture(name: "Duck", emoji: "🦆", tint: 0xFBEBC8), Picture(name: "Cat", emoji: "🐱", tint: 0xF6DCD7), Picture(name: "Sun", emoji: "☀️", tint: 0xDCE8F5)],
        [Picture(name: "Drum", emoji: "🥁", tint: 0xF6DCD7), Picture(name: "Apple", emoji: "🍎", tint: 0xE2EDD9), Picture(name: "Fish", emoji: "🐟", tint: 0xDCE8F5)],
    ]

    var body: some View {
        GeometryReader { geo in
            let portrait = geo.size.height > geo.size.width
            let s = portrait ? min(geo.size.width / 1024, geo.size.height / 1366)
                             : min(geo.size.width / 1366, geo.size.height / 1024)
            ZStack(alignment: .bottom) {
                Palette.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    topBar(s)
                        .padding(.horizontal, 32 * s)
                        .padding(.top, 24 * s)
                    header(s)
                        .padding(.leading, portrait ? 50 * s : 100 * s)
                        .padding(.top, 6 * s)
                    Spacer(minLength: 0)
                    cardsRow(s)
                        .introTarget()
                    HStack {
                        Spacer()
                        checkButton(s)
                    }
                    .padding(.horizontal, portrait ? 50 * s : 118 * s)
                    .padding(.top, 50 * s)
                    Spacer(minLength: 0)
                    Color.clear.frame(height: 120 * s)
                }

                if let feedback {
                    AnswerFeedbackBar(isRight: feedback == .right,
                                      subtitle: feedback == .right ? "\(rightCount) right so far"
                                                                   : "Say each word. Which one starts with D?",
                                      s: s) {
                        if feedback == .right { nextRound() } else { tryAgain() }
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(1)
                }
            }
            .animation(.spring(duration: 0.55, bounce: 0.38), value: feedback)
        }
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.success, trigger: rightCount)
        .sensoryFeedback(.impact(weight: .light), trigger: shake)
        .activityIntro($showIntro,
                       message: "Tap the picture that starts with D!",
                       voice: "Look at the pictures. Tap the one that starts with D, then tap Check.") {}
        .task { start() }
        .onDisappear { speech.stop() }
    }

    // MARK: - Pieces

    private func topBar(_ s: CGFloat) -> some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: TextSize.scaled(22 * s), weight: .bold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 60 * s, height: 60 * s)
                    .background(RoundedRectangle(cornerRadius: 16 * s, style: .continuous).fill(.white))
                    .shadow(color: .black.opacity(0.06), radius: 6 * s, y: 3 * s)
            }
            .buttonStyle(Squish())
            .accessibilityLabel("Back")
            Spacer()
            HStack(spacing: 10 * s) {
                ForEach(0..<3, id: \.self) { i in
                    Image(systemName: i < hearts ? "heart.fill" : "heart")
                        .font(.system(size: TextSize.scaled(34 * s), weight: .bold))
                        .foregroundStyle(i < hearts ? Color(hex: 0xEE7B72) : Color(hex: 0xD3CCC0))
                        .contentTransition(.symbolEffect(.replace))
                        .scaleEffect(heartsVisible ? 1 : 0.01)
                        .opacity(heartsVisible ? 1 : 0)
                        .animation(.spring(duration: 0.5, bounce: 0.5).delay(heartsVisible ? Double(i) * 0.12 : 0), value: heartsVisible)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(heartsVisible ? "\(hearts) hearts left" : "")
            .accessibilityHidden(!heartsVisible)
        }
    }

    private func header(_ s: CGFloat) -> some View {
        HStack(spacing: 30 * s) {
            Image(feedback == .wrong ? "BoyWorried" : "BoyMascot")
                .resizable()
                .scaledToFit()
                .frame(height: 250 * s)
                .keyframeAnimator(initialValue: 0.0, trigger: hop) { content, y in
                    content.offset(y: y)
                } keyframes: { _ in
                    KeyframeTrack {
                        CubicKeyframe(-34, duration: 0.2)
                        CubicKeyframe(0, duration: 0.2)
                        CubicKeyframe(-12, duration: 0.14)
                        CubicKeyframe(0, duration: 0.14)
                    }
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8 * s) {
                Text("PICTURE PUZZLE")
                    .font(.system(size: TextSize.scaled(15 * s), weight: .heavy, design: .rounded))
                    .tracking(1 * s)
                    .foregroundStyle(Palette.label)
                HStack(spacing: 14 * s) {
                    (Text("Which one starts with ").foregroundStyle(Palette.ink)
                     + Text("D").foregroundStyle(Palette.green).font(.system(size: TextSize.scaled(42 * s), weight: .heavy, design: .rounded))
                     + Text(" ?").foregroundStyle(Palette.ink))
                        .font(.system(size: TextSize.scaled(34 * s), weight: .bold, design: .rounded))
                    Button { speech.say("Which one starts with D?") } label: {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: TextSize.scaled(20 * s), weight: .bold))
                            .foregroundStyle(Palette.blue)
                            .frame(width: 60 * s, height: 60 * s)
                            .background(Circle().fill(Palette.blueSoft))
                    }
                    .buttonStyle(Squish())
                    .accessibilityLabel("Hear the question")
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func cardsRow(_ s: CGFloat) -> some View {
        HStack(spacing: 44 * s) {
            ForEach(cards) { card in
                PictureCard(picture: card, state: state(of: card), shake: picked == card ? shake : 0, s: s,
                            speak: { speech.say("\(card.name).") }) {
                    guard feedback == nil else { return }
                    picked = card
                    speech.say("\(card.name).")
                }
            }
        }
        .id(round)
        .transition(.scale(scale: 0.9).combined(with: .opacity))
    }

    private func state(of card: Picture) -> PictureCard.CardState {
        guard picked == card else { return feedback == nil ? .normal : .quiet }
        switch feedback {
        case .right: return .right
        case .wrong: return .wrong
        case nil: return .picked
        }
    }

    private func checkButton(_ s: CGFloat) -> some View {
        let ready = picked != nil && feedback == nil
        return Button(action: check) {
            Text("Check")
                .font(.system(size: TextSize.scaled(26 * s), weight: .heavy, design: .rounded))
                .foregroundStyle(ready ? .white : Color(hex: 0xA39E90))
                .frame(width: 388 * s, height: 80 * s)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 22 * s, style: .continuous)
                            .fill(ready ? Color(hex: 0x5F8A4C) : Color(hex: 0xCFC9BB))
                            .offset(y: 7 * s)
                        RoundedRectangle(cornerRadius: 22 * s, style: .continuous)
                            .fill(ready ? Color(hex: 0x8DB873) : Color(hex: 0xE4DFD3))
                    }
                )
        }
        .buttonStyle(Squish())
        .disabled(!ready)
        .animation(.spring(duration: 0.3), value: ready)
    }

    // MARK: - Flow

    private func start() {
        cards = Self.rounds[0].shuffled()
        var lines = ["Which one starts with D?"]
        for r in Self.rounds { lines += r.map { "\($0.name)." } }
        speech.prefetch(lines: lines + ["Yes! Dog starts with D!", "Oopsie! Let's try again."])
        if let startWith {
            picked = startWith == .right ? cards.first { $0.startsWithD } : cards.first { !$0.startsWithD }
            if startWith == .wrong { heartsVisible = true; hearts = 2 } else { rightCount = 1 }
            feedback = startWith
            showIntro = false
        }
    }

    private func check() {
        guard let picked, feedback == nil else { return }
        PracticeLog.shared.record(correct: picked.startsWithD, letter: "D")
        if picked.startsWithD {
            rightCount += 1
            hop += 1
            feedback = .right
            speech.say("Yes! \(picked.name) starts with D!")
        } else {
            shake += 1
            if !heartsVisible {
                heartsVisible = true                 // first mistake is free
            } else {
                withAnimation(.spring(duration: 0.4, bounce: 0.5)) { hearts = max(hearts - 1, 0) }
            }
            feedback = .wrong
            speech.say("Oopsie! \(picked.name) starts with \(picked.name.prefix(1)). Let's try again.")
        }
    }

    private func tryAgain() {
        feedback = nil
        picked = nil
    }

    private func nextRound() {
        guard round < Self.rounds.count - 1 else {
            speech.stop()
            if let onFinish { onFinish() } else { dismiss() }
            return
        }
        feedback = nil
        picked = nil
        withAnimation(.spring(duration: 0.5, bounce: 0.3)) {
            round += 1
            cards = Self.rounds[round].shuffled()
        }
    }
}

// MARK: - Card

private struct PictureCard: View {
    enum CardState { case normal, picked, right, wrong, quiet }

    let picture: PicturePuzzleView.Picture
    let state: CardState
    let shake: Int
    let s: CGFloat
    let speak: () -> Void
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 18 * s) {
                RoundedRectangle(cornerRadius: 26 * s, style: .continuous)
                    .fill(Color(hex: picture.tint))
                    .frame(width: 232 * s, height: 232 * s)
                    .overlay(Text(picture.emoji).font(.system(size: TextSize.scaled(120 * s))))
                HStack(spacing: 10 * s) {
                    Text(picture.name)
                        .font(.system(size: TextSize.scaled(28 * s), weight: .heavy, design: .rounded))
                        .foregroundStyle(Palette.ink)
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: TextSize.scaled(16 * s), weight: .bold))
                        .foregroundStyle(Palette.blue)
                        .onTapGesture(perform: speak)
                }
            }
            .padding(.vertical, 26 * s)
            .frame(width: 338 * s)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 30 * s, style: .continuous).fill(shade).offset(y: 7 * s)
                    RoundedRectangle(cornerRadius: 30 * s, style: .continuous).fill(fill)
                }
            )
            .overlay(RoundedRectangle(cornerRadius: 30 * s, style: .continuous).strokeBorder(border, lineWidth: (state == .normal || state == .quiet ? 2.5 : 5) * s))
            .overlay { if state == .right { CardSparkles(s: s) } }
        }
        .buttonStyle(Squish())
        .opacity(state == .quiet ? 0.55 : 1)
        .scaleEffect(state == .picked || state == .right ? 1.05 : 1)
        .offset(y: state == .picked ? -8 * s : 0)
        .keyframeAnimator(initialValue: 0.0, trigger: shake) { content, x in
            content.offset(x: x).rotationEffect(.degrees(x * 0.3))
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(-14, duration: 0.08)
                CubicKeyframe(11, duration: 0.09)
                CubicKeyframe(-7, duration: 0.09)
                CubicKeyframe(3, duration: 0.08)
                CubicKeyframe(0, duration: 0.08)
            }
        }
        .animation(.spring(duration: 0.4, bounce: 0.5), value: state)
        .accessibilityLabel(picture.name)
        .accessibilityAddTraits(state == .picked ? .isSelected : [])
    }

    private var fill: Color {
        switch state {
        case .right: Color(hex: 0xE1F0D8)
        case .wrong: Color(hex: 0xF8DFD9)
        default: Color(hex: 0xFDFBF3)
        }
    }
    private var border: Color {
        switch state {
        case .picked: Palette.blue
        case .right: Color(hex: 0x8DC27A)
        case .wrong: Color(hex: 0xE39A8E)
        default: Color(hex: 0xE5DFCF)
        }
    }
    private var shade: Color {
        switch state {
        case .picked: Color(hex: 0x346FC0).opacity(0.5)
        case .right: Color(hex: 0x8DC27A)
        case .wrong: Color(hex: 0xE39A8E)
        default: Color(hex: 0xE2D9C3)
        }
    }
}

private struct CardSparkles: View {
    let s: CGFloat
    @State private var go = false
    var body: some View {
        ZStack {
            ForEach(0..<10, id: \.self) { i in
                let a = Double(i) / 10 * 2 * .pi
                Image(systemName: i.isMultiple(of: 3) ? "circle.fill" : "star.fill")
                    .font(.system(size: TextSize.scaled((i.isMultiple(of: 3) ? 10 : 20) * s)))
                    .foregroundStyle([Color(hex: 0xF2C94C), Color(hex: 0x74C163), Color(hex: 0x7BAEE5)][i % 3])
                    .offset(x: go ? cos(a) * 200 * s : 0, y: go ? sin(a) * 200 * s : 0)
                    .scaleEffect(go ? 1 : 0.3)
                    .opacity(go ? 0 : 1)
            }
        }
        .allowsHitTesting(false)
        .onAppear { withAnimation(.easeOut(duration: 0.9)) { go = true } }
    }
}

private struct Squish: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(duration: 0.2, bounce: 0.4), value: configuration.isPressed)
    }
}

private enum Palette {
    static let background = Color(hex: 0xF6F1E6)
    static let ink = Color(hex: 0x2B2B2B)
    static let label = Color(hex: 0x8A8577)
    static let green = Color(hex: 0x5B8A45)
    static let blue = Color(hex: 0x4A7BC8)
    static let blueSoft = Color(hex: 0xDDE8F5)
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { PicturePuzzleView() }
}

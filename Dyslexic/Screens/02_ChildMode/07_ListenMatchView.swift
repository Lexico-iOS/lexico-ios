// 07 · Listen & Match
// Figma: Frame 18 (page "version 2"), with its right answer (Frame 63) and wrong answer
// (Frame 19) shown as sheets that spring up from the bottom.
//
// The voice plays a letter sound ("duh"); the child taps the letter that makes it.
// • Right: the tile turns green and pops with sparkles, the boy hops, and a green sheet springs
//   up: "Correct! · N right so far · Next task".
// • Wrong: the tile wiggles and goes soft pink, the boy scratches his head, and a playful pink
//   sheet bounces up: "Oops! Not this time · Listen again — you've got this! · Try Again".
//   Nothing judgy: no red crosses, a friendly face, a gentle wobble.
// • Lives: hidden at first. The first mistake costs nothing (the hearts pop in); after that
//   each mistake takes one heart.
// • Three rounds: d (d e c o), a (a e c o), and d among its mirror letters (b d p q).
//   After the last round "Next task" goes on to Picture Puzzle.
// The green progress bar and the "Checkpoint 1" pill from Figma are left out for now.

import SwiftUI

struct ListenMatchView: View {
    enum Feedback: Equatable { case right, wrong }

    /// Lets the 08 / 09 screens open straight on the right or wrong state.
    var startWith: Feedback? = nil
    /// Called after the last round (used by the learning journey).
    var onFinish: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var speech = SpeechService.shared

    @State private var round = 0
    @State private var rightCount = 0
    @State private var picked: String?
    @State private var feedback: Feedback?
    @State private var hearts = 3
    @State private var heartsVisible = false
    @State private var playing = false
    @State private var shake = 0
    @State private var hop = 0
    @State private var goNext = false
    @State private var flow: Task<Void, Never>?
    @State private var showIntro = true

    private struct Round { let target: String; let options: [String] }
    private static let rounds = [
        Round(target: "d", options: ["d", "e", "c", "o"]),
        Round(target: "a", options: ["a", "e", "c", "o"]),
        Round(target: "d", options: ["b", "d", "p", "q"]),
    ]
    /// How each letter's sound is written for the voice.
    private static let sounds = ["a": "ah", "b": "buh", "c": "kuh", "d": "duh", "e": "eh", "o": "oh", "p": "puh", "q": "kwuh"]

    private var current: Round { Self.rounds[round] }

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
                        .padding(.top, 10 * s)
                        .padding(.leading, portrait ? 60 * s : 120 * s)
                    Spacer(minLength: 0)
                    if portrait {
                        VStack(spacing: 70 * s) { bigListenButton(s).introTarget(); tiles(s) }
                    } else {
                        HStack(spacing: 170 * s) { bigListenButton(s).introTarget(); tiles(s) }
                    }
                    Spacer(minLength: 0)
                    // Room for the feedback sheet so it never covers the tiles.
                    Color.clear.frame(height: 150 * s)
                }
                .frame(maxWidth: .infinity)

                if let feedback {
                    AnswerFeedbackBar(isRight: feedback == .right,
                                      subtitle: feedback == .right ? "\(rightCount) right so far" : "Listen again — you've got this!",
                                      s: s) {
                        if feedback == .right { nextTask() } else { tryAgain() }
                    }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .zIndex(1)
                }
            }
            .animation(.spring(duration: 0.55, bounce: 0.38), value: feedback)
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(isPresented: $goNext) { PicturePuzzleView() }
        .sensoryFeedback(.success, trigger: rightCount)
        .sensoryFeedback(.impact(weight: .light), trigger: shake)
        .task { await start() }
        .activityIntro($showIntro,
                       message: "Tap to hear, then pick the letter!",
                       voice: "Tap the big button to hear a sound. Then tap the letter that makes it.") {
            playSound()
        }
        .onDisappear {
            flow?.cancel()
            speech.stop()
        }
    }

    // MARK: - Top bar & header

    private func topBar(_ s: CGFloat) -> some View {
        HStack(spacing: 18 * s) {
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

            // Hearts keep their space but stay hidden until the first (free) mistake.
            HStack(spacing: 10 * s) {
                ForEach(0..<3, id: \.self) { i in
                    Image(systemName: i < hearts ? "heart.fill" : "heart")
                        .font(.system(size: TextSize.scaled(34 * s), weight: .bold))
                        .foregroundStyle(i < hearts ? Palette.heart : Palette.heartEmpty)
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
        HStack(alignment: .center, spacing: 30 * s) {
            Image(feedback == .wrong ? "BoyWorried" : "BoyMascot")
                .resizable()
                .scaledToFit()
                .frame(height: 250 * s)
                .keyframeAnimator(initialValue: BoyMove(), trigger: hop) { content, m in
                    content.offset(y: m.lift).rotationEffect(.degrees(m.tilt), anchor: .bottom)
                } keyframes: { _ in
                    KeyframeTrack(\.lift) {
                        CubicKeyframe(-34, duration: 0.2)
                        CubicKeyframe(0, duration: 0.2)
                        CubicKeyframe(-12, duration: 0.14)
                        CubicKeyframe(0, duration: 0.14)
                    }
                    KeyframeTrack(\.tilt) {
                        CubicKeyframe(-5, duration: 0.2)
                        CubicKeyframe(5, duration: 0.2)
                        CubicKeyframe(0, duration: 0.28)
                    }
                }
                .keyframeAnimator(initialValue: 0.0, trigger: shake) { content, x in
                    content.rotationEffect(.degrees(x), anchor: .bottom)
                } keyframes: { _ in
                    KeyframeTrack {
                        CubicKeyframe(-4, duration: 0.12)
                        CubicKeyframe(4, duration: 0.14)
                        CubicKeyframe(-2, duration: 0.12)
                        CubicKeyframe(0, duration: 0.12)
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: feedback)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 8 * s) {
                Text("LISTEN & MATCH")
                    .font(.system(size: TextSize.scaled(15 * s), weight: .heavy, design: .rounded))
                    .tracking(1 * s)
                    .foregroundStyle(Palette.label)
                HStack(spacing: 22 * s) {
                    Text("Which letter makes this sound?")
                        .font(.system(size: TextSize.scaled(34 * s), weight: .bold, design: .rounded))
                        .foregroundStyle(Palette.ink)
                    Button(action: playSound) {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: TextSize.scaled(20 * s), weight: .bold))
                            .foregroundStyle(Palette.blue)
                            .frame(width: 60 * s, height: 60 * s)
                            .background(Circle().fill(Palette.blueSoft))
                    }
                    .buttonStyle(Squish())
                    .accessibilityLabel("Hear the sound again")
                }
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - Listen button & tiles

    private func bigListenButton(_ s: CGFloat) -> some View {
        Button(action: playSound) {
            VStack(spacing: 10 * s) {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: TextSize.scaled(64 * s), weight: .bold))
                    .symbolEffect(.variableColor.iterative, options: .repeating, isActive: playing)
                Text("Tap to hear")
                    .font(.system(size: TextSize.scaled(20 * s), weight: .bold, design: .rounded))
            }
            .foregroundStyle(.white)
            .frame(width: 265 * s, height: 265 * s)
            .background(
                ZStack {
                    Circle().fill(Palette.blueDeep).offset(y: 12 * s)
                    Circle().fill(LinearGradient(colors: [Palette.blueTop, Palette.blueMid], startPoint: .top, endPoint: .bottom))
                }
            )
            .scaleEffect(playing ? 1.05 : 1)
            .animation(.spring(duration: 0.4, bounce: 0.4), value: playing)
        }
        .buttonStyle(Squish())
        .accessibilityLabel("Tap to hear the sound")
    }

    private func tiles(_ s: CGFloat) -> some View {
        let options = current.options
        return VStack(spacing: 20 * s) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: 28 * s) {
                    ForEach(0..<2, id: \.self) { col in
                        let letter = options[row * 2 + col]
                        LetterOption(letter: letter, state: state(of: letter),
                                     shake: picked == letter ? shake : 0, s: s) {
                            choose(letter)
                        }
                    }
                }
            }
        }
        .id(round)   // fresh tiles each round
        .transition(.scale(scale: 0.9).combined(with: .opacity))
    }

    private func state(of letter: String) -> LetterOption.TileState {
        guard picked == letter, let feedback else { return feedback == nil ? .normal : .quiet }
        return feedback == .right ? .right : .wrong
    }

    // MARK: - Flow

    private func start() async {
        var lines: [String] = []
        for r in Self.rounds {
            for o in r.options { lines.append(rightLine(o)); lines.append(wrongLine(o)) }
            lines.append(soundLine(r.target))
        }
        speech.prefetch(lines: lines)
        if let startWith {
            // 08 / 09 previews: show that state straight away.
            picked = startWith == .right ? current.target : current.options.first { $0 != current.target }
            if startWith == .wrong { heartsVisible = true; hearts = 2 } else { rightCount = 1 }
            feedback = startWith
            showIntro = false
            return
        }
    }

    private func playSound() {
        guard feedback == nil else { return }
        run {
            playing = true
            speech.say(soundLine(current.target))
            await waitForSpeech()
            playing = false
        }
    }

    private func choose(_ letter: String) {
        guard feedback == nil else { return }
        picked = letter
        PracticeLog.shared.record(correct: letter == current.target, letter: current.target.first)
        if letter == current.target {
            rightCount += 1
            hop += 1
            feedback = .right
            run { speech.say(rightLine(letter)) }
        } else {
            shake += 1
            if !heartsVisible {
                heartsVisible = true          // first mistake is free
            } else {
                withAnimation(.spring(duration: 0.4, bounce: 0.5)) { hearts = max(hearts - 1, 0) }
            }
            feedback = .wrong
            run { speech.say(wrongLine(letter)) }
        }
    }

    private func tryAgain() {
        feedback = nil
        picked = nil
        playSound()
    }

    private func nextTask() {
        guard round < Self.rounds.count - 1 else {
            speech.stop()
            if let onFinish { onFinish() } else { goNext = true }
            return
        }
        feedback = nil
        picked = nil
        withAnimation(.spring(duration: 0.5, bounce: 0.3)) { round += 1 }
        run {
            try? await Task.sleep(for: .seconds(0.5))
            guard !Task.isCancelled else { return }
            playing = true
            speech.say(soundLine(current.target))
            await waitForSpeech()
            playing = false
        }
    }

    private func run(_ work: @escaping @MainActor () async -> Void) {
        flow?.cancel()
        playing = false
        flow = Task { await work() }
    }

    private func waitForSpeech() async {
        try? await Task.sleep(for: .milliseconds(250))
        var waited = 0
        while speech.isBusy, waited < 80, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(100))
            waited += 1
        }
    }

    private func soundLine(_ l: String) -> String { "\(Self.sounds[l] ?? l)." }
    private func rightLine(_ l: String) -> String { "Yes! \(l) says \(Self.sounds[l] ?? l)!" }
    private func wrongLine(_ l: String) -> String { "Oopsie! That one is \(l). Let's listen again!" }
}

// MARK: - Letter tile

private struct LetterOption: View {
    enum TileState { case normal, right, wrong, quiet }

    let letter: String
    let state: TileState
    let shake: Int
    let s: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(letter)
                .font(.system(size: TextSize.scaled(80 * s), weight: .bold, design: .rounded))
                .foregroundStyle(ink)
                .frame(width: 212 * s, height: 165 * s)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 24 * s, style: .continuous)
                            .fill(shade)
                            .offset(y: 6 * s)
                        RoundedRectangle(cornerRadius: 24 * s, style: .continuous)
                            .fill(fill)
                    }
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 24 * s, style: .continuous)
                        .strokeBorder(border, lineWidth: 3 * s)
                )
                .overlay { if state == .right { Sparkles(s: s) } }
        }
        .buttonStyle(Squish())
        .opacity(state == .quiet ? 0.55 : 1)
        .keyframeAnimator(initialValue: 0.0, trigger: shake) { content, x in
            content.offset(x: x).rotationEffect(.degrees(x * 0.4))
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(-14, duration: 0.08)
                CubicKeyframe(11, duration: 0.09)
                CubicKeyframe(-7, duration: 0.09)
                CubicKeyframe(3, duration: 0.08)
                CubicKeyframe(0, duration: 0.08)
            }
        }
        .scaleEffect(state == .right ? 1.06 : 1)
        .animation(.spring(duration: 0.4, bounce: 0.5), value: state)
        .accessibilityLabel("Letter \(letter)")
    }

    private var fill: Color {
        switch state {
        case .right: Palette.rightFill
        case .wrong: Palette.wrongFill
        default: Palette.tile
        }
    }
    private var border: Color {
        switch state {
        case .right: Palette.rightBorder
        case .wrong: Palette.wrongBorder
        default: Palette.tileBorder
        }
    }
    private var shade: Color {
        switch state {
        case .right: Palette.rightBorder
        case .wrong: Palette.wrongBorder
        default: Palette.tileShade
        }
    }
    private var ink: Color {
        switch state {
        case .right: Palette.rightInk
        case .wrong: Palette.wrongInk
        default: Palette.ink
        }
    }
}

private struct BoyMove {
    var lift: CGFloat = 0
    var tilt: Double = 0
}

/// Little stars that burst out of the right tile.
private struct Sparkles: View {
    let s: CGFloat
    @State private var go = false

    var body: some View {
        ZStack {
            ForEach(0..<10, id: \.self) { i in
                let angle = Double(i) / 10 * 2 * .pi
                Image(systemName: i.isMultiple(of: 3) ? "circle.fill" : "star.fill")
                    .font(.system(size: TextSize.scaled((i.isMultiple(of: 3) ? 10 : 18) * s)))
                    .foregroundStyle([Color(hex: 0xF2C94C), Color(hex: 0x74C163), Color(hex: 0x7BAEE5)][i % 3])
                    .offset(x: go ? cos(angle) * 140 * s : 0, y: go ? sin(angle) * 120 * s : 0)
                    .scaleEffect(go ? 1 : 0.3)
                    .opacity(go ? 0 : 1)
            }
        }
        .allowsHitTesting(false)
        .onAppear { withAnimation(.easeOut(duration: 0.8)) { go = true } }
    }
}

private struct Squish: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(duration: 0.2, bounce: 0.4), value: configuration.isPressed)
    }
}

private enum Palette {
    static let background = Color(hex: 0xF6F1E6)
    static let ink = Color(hex: 0x2B2B2B)
    static let label = Color(hex: 0x8A8577)
    static let blue = Color(hex: 0x4A7BC8)
    static let blueSoft = Color(hex: 0xDDE8F5)
    static let blueTop = Color(hex: 0x86B6EA)
    static let blueMid = Color(hex: 0x6FA3DF)
    static let blueDeep = Color(hex: 0x4E86C9)
    static let heart = Color(hex: 0xEE7B72)
    static let heartEmpty = Color(hex: 0xD3CCC0)
    static let tile = Color(hex: 0xFDFBF3)
    static let tileBorder = Color(hex: 0xE5DFCF)
    static let tileShade = Color(hex: 0xE2D9C3)
    static let rightFill = Color(hex: 0xE1F0D8)
    static let rightBorder = Color(hex: 0x8DC27A)
    static let rightInk = Color(hex: 0x5C9548)
    static let wrongFill = Color(hex: 0xF4D3CE)
    static let wrongBorder = Color(hex: 0xE39A8E)
    static let wrongInk = Color(hex: 0x8A3A32)
    static let rightSheet = Color(hex: 0xE3EED9)
    static let rightBadge = Color(hex: 0x6BA35A)
    static let rightText = Color(hex: 0x4E7A3E)
    static let rightButton = Color(hex: 0x8DB873)
    static let rightButtonShade = Color(hex: 0x5F8A4C)
    static let wrongSheet = Color(hex: 0xF8DFD9)
    static let wrongBadge = Color(hex: 0xEB8B7B)
    static let wrongText = Color(hex: 0xC4554A)
    static let wrongButton = Color(hex: 0xEC8E7E)
    static let wrongButtonShade = Color(hex: 0xC9675A)
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { ListenMatchView() }
}

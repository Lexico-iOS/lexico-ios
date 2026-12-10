// 21 · Tap the Letter
// Figma: Frame 117 (page "version 2")
//
// The voice says a letter ("Touch the letter B."). 16 random letter tiles are shown; every tile
// says its own letter when touched. The right tile turns green with sparkles, the fox hops,
// and a new set of letters is dealt. A wrong tile wiggles, says its letter and "Try again!".
// After two misses the right tile glows softly as a hint. "Replay" (or the speaker) repeats
// the letter.

import SwiftUI

struct TapTheLetterView: View {
    /// How many letters to find before finishing (nil = keep playing). The journey uses 3.
    var rounds: Int? = nil
    /// Called after the last round (used by the learning journey).
    var onFinish: (() -> Void)? = nil

    @State private var game = TapTheLetterGame()
    @State private var speech = SpeechService.shared

    /// Tiles are on the board (false while a new set is being dealt).
    @State private var dealt = false
    /// The voice is saying the instruction (animates the speaker icon).
    @State private var prompting = false
    /// Tile that was just touched by mistake (shown in soft red for a moment).
    @State private var flashing: Character?
    @State private var shakes: [Character: Int] = [:]
    @State private var taps = 0
    @State private var flow: Task<Void, Never>?
    @State private var showIntro = true

    private static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width / 1400, geo.size.height / 1000)
            ZStack {
                TapLetterBackground()

                ZStack(alignment: .topLeading) {
                    Bunting(s: s)
                    ScallopedGround(s: s)
                        .frame(width: 1400 * s, height: 90 * s)
                        .offset(y: 910 * s)

                    replayButton(s).offset(x: 1168 * s, y: 30 * s)
                    promptPill(s).introTarget().offset(x: 299 * s, y: 98 * s)
                    board(s).offset(x: 116 * s, y: 272 * s)
                    fox(s).offset(x: 962 * s, y: 470 * s)
                }
                .frame(width: 1400 * s, height: 1000 * s, alignment: .topLeading)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
        .sensoryFeedback(.success, trigger: game.totalFound)
        .task { await start() }
        .activityIntro($showIntro,
                       message: "Listen, then tap the letter you hear!",
                       voice: "Listen to the letter. Then tap it on the board!") {
            runFlow { await prompt() }
        }
        .onDisappear {
            flow?.cancel()
            speech.stop()
        }
    }

    // MARK: - Pieces

    private func promptPill(_ s: CGFloat) -> some View {
        Button(action: replay) {
            HStack(spacing: 22 * s) {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: TextSize.scaled(44 * s), weight: .semibold))
                    .foregroundStyle(.white)
                    .symbolEffect(.variableColor.iterative, options: .repeating, isActive: prompting)
                    .frame(width: 104 * s, height: 104 * s)
                    .background(
                        Circle().fill(LinearGradient(colors: [Color(hex: 0x9479D8), Color(hex: 0x6D54B7)],
                                                     startPoint: .top, endPoint: .bottom))
                    )
                    .shadow(color: Color(hex: 0x6D54B7, opacity: 0.35), radius: 8 * s, y: 4 * s)
                VStack(alignment: .leading, spacing: 2 * s) {
                    Text("Listen to the sound and")
                        .font(.system(size: TextSize.scaled(30 * s), weight: .regular))
                        .foregroundStyle(Color(hex: 0x5A4E7A))
                    Text("touch the correct letter.")
                        .font(.system(size: TextSize.scaled(30 * s), weight: .bold))
                        .foregroundStyle(Color(hex: 0x3E3266))
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14 * s)
            .frame(width: 719 * s, height: 131 * s)
            .background(Capsule().fill(.white.opacity(0.92)))
            .shadow(color: Color(hex: 0x6D54B7, opacity: 0.08), radius: 12 * s, y: 4 * s)
        }
        .buttonStyle(SoftPressStyle())
        .accessibilityLabel("Listen again")
    }

    private func replayButton(_ s: CGFloat) -> some View {
        Button(action: replay) {
            HStack(spacing: 8 * s) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: TextSize.scaled(20 * s), weight: .bold))
                Text("Replay")
                    .font(.system(size: TextSize.scaled(22 * s), weight: .bold))
            }
            .foregroundStyle(Color(hex: 0x5B4A9E))
            .frame(width: 174 * s, height: 64 * s)
            .background(Capsule().fill(.white.opacity(0.9)))
            .overlay(Capsule().strokeBorder(Color(hex: 0xB7A6E0), lineWidth: 2.5 * s))
        }
        .buttonStyle(SoftPressStyle())
    }

    private func board(_ s: CGFloat) -> some View {
        let columns = 4
        return VStack(alignment: .leading, spacing: 24 * s) {
            ForEach(0..<(TapTheLetterGame.tileCount / columns), id: \.self) { row in
                HStack(spacing: 38 * s) {
                    ForEach(0..<columns, id: \.self) { col in
                        let index = row * columns + col
                        if game.letters.indices.contains(index) {
                            tile(index: index, s: s)
                        }
                    }
                }
            }
        }
    }

    private func tile(index: Int, s: CGFloat) -> some View {
        let letter = game.letters[index]
        let isRight = game.isSolved && letter == game.target
        let state: LetterTileButton.TileState =
            isRight ? .correct
            : flashing == letter ? .wrong
            : game.showsHint && letter == game.target ? .hint
            : game.isSolved ? .faded
            : game.missed.contains(letter) ? .tried
            : .normal
        return LetterTileButton(letter: letter, state: state, shake: shakes[letter, default: 0],
                                pop: isRight ? game.round : 0, s: s) {
            touched(letter)
        }
        .scaleEffect(dealt ? 1 : 0.4)
        .opacity(dealt ? 1 : 0)
        .animation(.spring(duration: 0.45, bounce: 0.35).delay(dealt ? Double(index) * 0.03 : 0), value: dealt)
    }

    private func fox(_ s: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            Ellipse()
                .fill(Color(hex: 0xC9A8DE))
                .frame(width: 420 * s, height: 133 * s)
                .offset(y: 62 * s)
            Image("FoxMascot")
                .resizable()
                .scaledToFit()
                .frame(height: 460 * s)
                .phaseAnimator([0.0, 1.0]) { content, phase in
                    // Gentle idle breathing.
                    content.scaleEffect(x: 1, y: 1 + 0.015 * phase, anchor: .bottom)
                } animation: { _ in .easeInOut(duration: 1.6) }
                .keyframeAnimator(initialValue: FoxHop(), trigger: game.totalFound) { content, hop in
                    content
                        .scaleEffect(x: hop.squash, y: 2 - hop.squash, anchor: .bottom)
                        .rotationEffect(.degrees(hop.tilt), anchor: .bottom)
                        .offset(y: hop.lift)
                } keyframes: { _ in
                    KeyframeTrack(\.lift) {
                        CubicKeyframe(0, duration: 0.08)
                        SpringKeyframe(-46, duration: 0.22, spring: .snappy)
                        CubicKeyframe(0, duration: 0.2)
                        SpringKeyframe(-16, duration: 0.15, spring: .snappy)
                        CubicKeyframe(0, duration: 0.15)
                    }
                    KeyframeTrack(\.squash) {
                        CubicKeyframe(1.06, duration: 0.08)
                        CubicKeyframe(0.96, duration: 0.2)
                        CubicKeyframe(1.0, duration: 0.2)
                        CubicKeyframe(1.04, duration: 0.08)
                        SpringKeyframe(1.0, duration: 0.24)
                    }
                    KeyframeTrack(\.tilt) {
                        CubicKeyframe(0, duration: 0.1)
                        CubicKeyframe(-6, duration: 0.15)
                        CubicKeyframe(6, duration: 0.18)
                        CubicKeyframe(-3, duration: 0.15)
                        SpringKeyframe(0, duration: 0.2)
                    }
                }
                .accessibilityHidden(true)
        }
        .frame(width: 420 * s, alignment: .bottom)
    }

    // MARK: - Flow

    private func start() async {
        speech.prefetch(lines: Self.alphabet.flatMap { [promptLine($0), rightLine($0), wrongLine($0)] })
        try? await Task.sleep(for: .seconds(0.3))
        dealt = true
    }

    private func replay() {
        guard !game.isSolved else { return }
        runFlow { await prompt() }
    }

    private func touched(_ letter: Character) {
        taps += 1
        switch game.tap(letter) {
        case .correct:
            PracticeLog.shared.record(correct: true)
            runFlow {
                speech.say(rightLine(letter))
                await waitForSpeech()
                try? await Task.sleep(for: .seconds(0.3))
                guard !Task.isCancelled else { return }
                if let rounds, game.totalFound >= rounds {
                    speech.say("Well done! You found them all!")
                    await waitForSpeech()
                    guard !Task.isCancelled else { return }
                    onFinish?()
                    return
                }
                dealt = false
                try? await Task.sleep(for: .seconds(0.35))
                guard !Task.isCancelled else { return }
                game.newRound()
                dealt = true
                try? await Task.sleep(for: .seconds(0.75))
                guard !Task.isCancelled else { return }
                await prompt()
            }
        case .wrong:
            PracticeLog.shared.record(correct: false, letter: game.target)
            shakes[letter, default: 0] += 1
            flashing = letter
            runFlow {
                speech.say(wrongLine(letter))
                try? await Task.sleep(for: .seconds(0.7))
                if flashing == letter { flashing = nil }
                await waitForSpeech()
            }
        case .ignored:
            break
        }
    }

    private func prompt() async {
        prompting = true
        speech.say(promptLine(game.target))
        await waitForSpeech()
        prompting = false
    }

    /// Runs one step of the game, cancelling the previous one (so speech never piles up).
    private func runFlow(_ work: @escaping @MainActor () async -> Void) {
        flow?.cancel()
        prompting = false
        flow = Task { await work() }
    }

    private func waitForSpeech() async {
        try? await Task.sleep(for: .milliseconds(250))
        var waited = 0
        while speech.isBusy, waited < 120, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(100))
            waited += 1
        }
    }

    private func promptLine(_ c: Character) -> String { "Touch the letter \(c)." }
    private func rightLine(_ c: Character) -> String { "\(c)! Well done!" }
    private func wrongLine(_ c: Character) -> String { "That is \(c). Try again!" }
}

// MARK: - Tile

private struct LetterTileButton: View {
    enum TileState { case normal, correct, wrong, hint, tried, faded }

    let letter: Character
    let state: TileState
    let shake: Int
    let pop: Int
    let s: CGFloat
    let action: () -> Void

    @State private var hintGlow = false

    var body: some View {
        Button(action: action) {
            Text(String(letter))
                .font(.system(size: TextSize.scaled(84 * s), weight: .bold))
                .foregroundStyle(ink)
                .frame(width: 174 * s, height: 132 * s)
                .background(RoundedRectangle(cornerRadius: 28 * s, style: .continuous).fill(fill))
                .overlay(
                    RoundedRectangle(cornerRadius: 28 * s, style: .continuous)
                        .strokeBorder(border, lineWidth: (state == .hint ? 4 : 3) * s)
                )
                .shadow(color: state == .hint ? Color(hex: 0xF2C94C, opacity: hintGlow ? 0.7 : 0.15) : Color(hex: 0x6D54B7, opacity: 0.07),
                        radius: (state == .hint ? 16 : 6) * s, y: (state == .hint ? 0 : 3) * s)
                .overlay { if state == .correct { SparkleBurst(s: s).id(pop) } }
        }
        .buttonStyle(SoftPressStyle())
        .opacity(state == .faded ? 0.45 : 1)
        .keyframeAnimator(initialValue: 0.0, trigger: shake) { content, x in
            content.offset(x: x)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(-12, duration: 0.07)
                CubicKeyframe(10, duration: 0.08)
                CubicKeyframe(-7, duration: 0.08)
                CubicKeyframe(4, duration: 0.07)
                CubicKeyframe(0, duration: 0.08)
            }
        }
        .keyframeAnimator(initialValue: 1.0, trigger: pop) { content, scale in
            content.scaleEffect(scale)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(1.0, duration: 0.01)
                SpringKeyframe(1.16, duration: 0.18, spring: .snappy)
                SpringKeyframe(1.0, duration: 0.35, spring: .bouncy)
            }
        }
        .animation(.easeOut(duration: 0.25), value: state)
        .onChange(of: state == .hint, initial: true) { _, on in
            if on {
                withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { hintGlow = true }
            } else {
                hintGlow = false
            }
        }
        .accessibilityLabel("Letter \(String(letter))")
    }

    private var fill: Color {
        switch state {
        case .correct: Color(hex: 0xE3F5DD)
        case .wrong: Color(hex: 0xFDECEC)
        case .hint: Color(hex: 0xFFF8E1)
        default: Color(hex: 0xFFFDF7)
        }
    }

    private var border: Color {
        switch state {
        case .correct: Color(hex: 0x74C163)
        case .wrong: Color(hex: 0xE99A9A)
        case .hint: Color(hex: 0xF2C94C)
        default: Color(hex: 0xD8CDEF)
        }
    }

    private var ink: Color {
        switch state {
        case .correct: Color(hex: 0x3E8A35)
        case .wrong: Color(hex: 0xC0504D)
        case .tried: Color(hex: 0x4E3F7A, opacity: 0.45)
        default: Color(hex: 0x4E3F7A)
        }
    }
}

/// Little stars that fly out of the correct tile.
private struct SparkleBurst: View {
    let s: CGFloat
    @State private var go = false

    var body: some View {
        ZStack {
            ForEach(0..<10, id: \.self) { i in
                let angle = Double(i) / 10 * 2 * .pi + 0.3
                let distance = (i.isMultiple(of: 2) ? 120 : 95) * s
                Image(systemName: i.isMultiple(of: 3) ? "circle.fill" : "star.fill")
                    .font(.system(size: TextSize.scaled((i.isMultiple(of: 3) ? 10 : 18) * s)))
                    .foregroundStyle([Color(hex: 0xF2C94C), Color(hex: 0x74C163), Color(hex: 0x9479D8), Color(hex: 0xF29CB7)][i % 4])
                    .offset(x: go ? cos(angle) * distance : 0, y: go ? sin(angle) * distance : 0)
                    .scaleEffect(go ? 1 : 0.2)
                    .opacity(go ? 0 : 1)
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(.easeOut(duration: 0.8)) { go = true }
        }
    }
}

private struct FoxHop {
    var lift: CGFloat = 0
    var squash: CGFloat = 1
    var tilt: Double = 0
}

private struct SoftPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(duration: 0.2, bounce: 0.4), value: configuration.isPressed)
    }
}

// MARK: - Background

private struct TapLetterBackground: View {
    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [Color(hex: 0xF0ECFD), Color(hex: 0xE6E0FA)], startPoint: .top, endPoint: .bottom)
            // Lighter wash across the top, as in the design.
            Ellipse()
                .fill(Color.white.opacity(0.35))
                .frame(width: 1900, height: 520)
                .offset(y: -300)
                .blur(radius: 2)
        }
        .ignoresSafeArea()
    }
}

/// Party bunting with little flags and stars along the top.
private struct Bunting: View {
    let s: CGFloat

    var body: some View {
        Canvas { context, _ in
            context.scaleBy(x: s, y: s)
            let string = Color(hex: 0xC8AEDB)
            let flagColors = [Color(hex: 0xC9A3D6), Color(hex: 0xDDBCE6)]
            let strings: [(CGPoint, CGPoint, CGPoint, [CGFloat])] = [
                (CGPoint(x: -10, y: 40), CGPoint(x: 230, y: 190), CGPoint(x: 460, y: -6), [0.42, 0.66]),
                (CGPoint(x: 860, y: -6), CGPoint(x: 1120, y: 200), CGPoint(x: 1410, y: 46), [0.4, 0.68]),
            ]
            for (a, c, b, flags) in strings {
                var path = Path()
                path.move(to: a)
                path.addQuadCurve(to: b, control: c)
                context.stroke(path, with: .color(string), lineWidth: 2.5)
                for (i, t) in flags.enumerated() {
                    let p = quad(a, c, b, t)
                    var flag = Path()
                    flag.move(to: CGPoint(x: p.x - 18, y: p.y))
                    flag.addLine(to: CGPoint(x: p.x + 18, y: p.y))
                    flag.addLine(to: CGPoint(x: p.x, y: p.y + 36))
                    flag.closeSubpath()
                    context.fill(flag, with: .color(flagColors[i % 2]))
                }
            }
            let stars: [CGPoint] = [CGPoint(x: 158, y: 86), CGPoint(x: 254, y: 112), CGPoint(x: 995, y: 72), CGPoint(x: 1158, y: 128)]
            for p in stars {
                context.draw(Text(Image(systemName: "asterisk")).font(.system(size: TextSize.scaled(22), weight: .bold)).foregroundStyle(Color(hex: 0xCDB2DE)), at: p)
            }
        }
        .frame(width: 1400 * s, height: 260 * s)
        .allowsHitTesting(false)
    }

    private func quad(_ a: CGPoint, _ c: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
        let u = 1 - t
        return CGPoint(x: u * u * a.x + 2 * u * t * c.x + t * t * b.x,
                       y: u * u * a.y + 2 * u * t * c.y + t * t * b.y)
    }
}

/// The soft scalloped ground along the bottom.
private struct ScallopedGround: View {
    let s: CGFloat

    var body: some View {
        Canvas { context, size in
            let r = 26 * s
            let top = r
            context.fill(Path(CGRect(x: 0, y: top, width: size.width, height: size.height - top)),
                         with: .color(Color(hex: 0xD9D0F4)))
            var x: CGFloat = 0
            while x < size.width + r {
                context.fill(Path(ellipseIn: CGRect(x: x - r, y: top - r * 0.75, width: r * 2, height: r * 2)),
                             with: .color(Color(hex: 0xD9D0F4)))
                x += r * 1.9
            }
        }
        .allowsHitTesting(false)
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { TapTheLetterView() }
}

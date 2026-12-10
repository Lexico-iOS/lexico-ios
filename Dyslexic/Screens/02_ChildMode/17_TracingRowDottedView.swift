// 17 · Tracing – Row Dotted
// Figma: Frame 116 (page "version 2")
//
// Two rows of four dotted capital D's on handwriting lines. The child traces them with the
// Apple Pencil (see `TracingBoard` in TracingCanvas.swift). A green dot shows where to start the
// next D. When a D is traced well, its ink turns green, it sparkles and the voice praises the
// child. After all eight: a "Well done!" card with "Write again".
//
// Tutorial: before writing, the grey spotlight (SpotlightOverlay) dims the screen around the
// next D, a finger slowly traces it in stroke order (1: straight down, 2: back to the top and
// round), with numbered start dots and arrows, while the voice explains. "Let's Try!" starts.
// Lives: hidden at first. The first mistake (a stroke far from the dots) costs nothing and
// shows the tutorial again; then the three hearts appear and later mistakes each take one.

import SwiftUI

struct TracingRowDottedView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var board = TracingBoard(letterRects: Self.letterRects)
    @State private var speech = SpeechService.shared
    @State private var praiseCount = 0
    @State private var startPulse = false
    @State private var showTutorial = false
    @State private var hearts = 3
    @State private var heartsVisible = false
    @State private var flow: Task<Void, Never>?

    /// The writing card, in the scene image's coordinates (1280 × 889).
    private static let card = CGRect(x: 243, y: 226, width: 797, height: 474)
    /// Letter boxes inside the card: 2 rows × 4.
    private static let letterRects: [CGRect] = (0..<8).map { i in
        CGRect(x: 52 + CGFloat(i % 4) * 195, y: i < 4 ? 52 : 266, width: 112, height: 150)
    }
    private static let praise = ["Great job!", "Super!", "Well done!", "Wonderful!", "Nice writing!"]
    private static let intro = "Let's write the letter D. Start at the green dot."
    private static let tutorialLine = "Watch me write the letter D. Start at the green dot. First, a straight line down. Then, go back to the top, and make a big curve, round to the bottom. Now it's your turn!"
    private static let yourTurn = "Your turn! Start at the green dot."
    private static let firstOops = "Oops! Let's watch it once more."
    private static let oops = "Oops! Follow the dots, you can do it."
    private static let finale = "Amazing! You wrote D eight times!"

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width / 1280, geo.size.height / 889)
            ZStack {
                Color(hex: 0xA9DEDA).ignoresSafeArea()

                ZStack(alignment: .topLeading) {
                    Image("WritingBoardScene")
                        .resizable()
                        .frame(width: 1280 * s, height: 889 * s)
                        .accessibilityHidden(true)

                    signLetter(s)
                        .position(x: 640 * s, y: 92 * s)

                    card(s)
                        .frame(width: Self.card.width * s, height: Self.card.height * s)
                        .offset(x: Self.card.minX * s, y: Self.card.minY * s)

                    roundButton("chevron.left", label: "Back", s: s) { dismiss() }
                        .offset(x: 28 * s, y: 28 * s)
                    roundButton("arrow.counterclockwise", label: "Start over", s: s) { startOver() }
                        .offset(x: (1280 - 28 - 64) * s, y: 28 * s)

                    TracingHearts(hearts: hearts, visible: heartsVisible, s: s)
                        .offset(x: (1280 - 28 - 64 - 24 - 180) * s, y: 36 * s)
                }
                .frame(width: 1280 * s, height: 889 * s)

                if showTutorial {
                    tutorial(s: s, size: geo.size)
                        .transition(.opacity)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .coordinateSpace(.named("tracingRoot"))
            .animation(.easeInOut(duration: 0.35), value: showTutorial)
            .onAppear { board.setScale(s) }
            .onChange(of: s) { _, new in board.setScale(new) }
        }
        .ignoresSafeArea()
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.success, trigger: board.doneCount)
        .task {
            board.onLetterDone = { _ in letterDone() }
            board.onMistake = { mistake() }
            speech.prefetch(lines: [Self.tutorialLine, Self.yourTurn, Self.firstOops, Self.oops, Self.finale, "D."] + Self.praise)
            try? await Task.sleep(for: .seconds(0.5))
            openTutorial()
        }
        .onDisappear {
            flow?.cancel()
            speech.stop()
        }
    }

    // MARK: - Pieces

    private func signLetter(_ s: CGFloat) -> some View {
        Button { speech.say("D.") } label: {
            Text("D")
                .font(.system(size: TextSize.scaled(92 * s), weight: .heavy, design: .rounded))
                .foregroundStyle(Color(hex: 0x5E5873))
                .padding(.horizontal, 60 * s)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Letter D. Tap to hear it.")
    }

    private func card(_ s: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24 * s, style: .continuous)
                .fill(Color(hex: 0xFFFDF8))
                .overlay(
                    RoundedRectangle(cornerRadius: 24 * s, style: .continuous)
                        .strokeBorder(Color(hex: 0xE6E0D6), lineWidth: 2 * s)
                )
                .shadow(color: .black.opacity(0.08), radius: 10 * s, y: 4 * s)

            guides(s)

            TracingCanvas(board: board)
                .clipShape(RoundedRectangle(cornerRadius: 24 * s, style: .continuous))
                .accessibilityLabel("Writing area. Trace the dotted letters.")

            // Sparkles and a tick on finished letters.
            ForEach(board.letterRects.indices, id: \.self) { i in
                if board.done[i] {
                    let r = board.letterRects[i]
                    ZStack {
                        TraceSparkles(s: s)
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: TextSize.scaled(30 * s)))
                            .foregroundStyle(.white, Color(hex: 0x4DA84A))
                            .offset(x: r.width * 0.55 * s, y: -r.height * 0.5 * s)
                            .transition(.scale.combined(with: .opacity))
                    }
                    .position(x: r.midX * s, y: r.midY * s)
                    .allowsHitTesting(false)
                }
            }

            if board.allDone {
                finishedOverlay(s)
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
            }
        }
        .animation(.spring(duration: 0.4, bounce: 0.3), value: board.done)
    }

    /// Handwriting lines and the dotted letters (drawn under the ink).
    private func guides(_ s: CGFloat) -> some View {
        Canvas { context, _ in
            let lineColor = Color(hex: 0xC9C3B8)
            for top in [52.0, 266.0] {
                let left = 28 * s, right = (Self.card.width - 28) * s
                for (y, dashed) in [(top, false), (top + 75, true), (top + 150, false)] {
                    var line = Path()
                    line.move(to: CGPoint(x: left, y: y * s))
                    line.addLine(to: CGPoint(x: right, y: y * s))
                    context.stroke(line, with: .color(lineColor),
                                   style: StrokeStyle(lineWidth: (dashed ? 1.5 : 2) * s, dash: dashed ? [10 * s, 8 * s] : []))
                }
            }
            for (i, rect) in board.letterRects.enumerated() {
                let box = rect.applying(CGAffineTransform(scaleX: s, y: s))
                let dots = TracingBoard.dOutline(in: box, spacing: 11 * s)
                let color = Color(hex: 0xB0A99E).opacity(board.done[i] ? 0.25 : 1)
                for p in dots {
                    context.fill(Path(ellipseIn: CGRect(x: p.x - 3 * s, y: p.y - 3 * s, width: 6 * s, height: 6 * s)),
                                 with: .color(color))
                }
            }
        }
        .overlay {
            // Green start dot on the next letter (top of the stem), gently pulsing.
            if let next = board.nextIndex {
                let r = board.letterRects[next]
                Circle()
                    .fill(Color(hex: 0x4DA84A))
                    .frame(width: 18 * s, height: 18 * s)
                    .background(
                        Circle().fill(Color(hex: 0x4DA84A).opacity(0.25))
                            .scaleEffect(startPulse ? 2.2 : 1.2)
                    )
                    .position(x: r.minX * s, y: r.minY * s)
                    .onAppear {
                        withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { startPulse = true }
                    }
                    .allowsHitTesting(false)
            }
        }
        .allowsHitTesting(false)
    }

    private func finishedOverlay(_ s: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24 * s, style: .continuous)
                .fill(.white.opacity(0.82))
            VStack(spacing: 18 * s) {
                HStack(spacing: 10 * s) {
                    ForEach(0..<3) { i in
                        Image(systemName: "star.fill")
                            .font(.system(size: TextSize.scaled((i == 1 ? 54 : 40) * s)))
                            .foregroundStyle(Color(hex: 0xF2C94C))
                            .phaseAnimator([0.0, 1.0]) { content, phase in
                                content.scaleEffect(1 + 0.08 * phase).rotationEffect(.degrees(phase * (i == 1 ? 0 : 8)))
                            } animation: { _ in .easeInOut(duration: 0.8).delay(Double(i) * 0.12) }
                    }
                }
                Text("Well done!")
                    .font(.system(size: TextSize.scaled(52 * s), weight: .heavy, design: .rounded))
                    .foregroundStyle(Color(hex: 0x3E8A35))
                Text("You wrote D eight times.")
                    .font(.system(size: TextSize.scaled(24 * s), weight: .semibold, design: .rounded))
                    .foregroundStyle(Color(hex: 0x5E5873))
                Button(action: startOver) {
                    Label("Write again", systemImage: "pencil.tip")
                        .font(.system(size: TextSize.scaled(22 * s), weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 30 * s)
                        .frame(height: 60 * s)
                        .background(Capsule().fill(Color(hex: 0x5AA463)))
                        .shadow(color: Color(hex: 0x5AA463).opacity(0.35), radius: 8 * s, y: 4 * s)
                }
                .buttonStyle(.plain)
                .padding(.top, 6 * s)
            }
        }
    }

    private func roundButton(_ icon: String, label: String, s: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: TextSize.scaled(24 * s), weight: .bold))
                .foregroundStyle(Color(hex: 0x2F7F79))
                .frame(width: 64 * s, height: 64 * s)
                .background(Circle().fill(.white.opacity(0.92)))
                .shadow(color: .black.opacity(0.1), radius: 6 * s, y: 3 * s)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: - Actions

    private func letterDone() {
        if board.allDone {
            speech.say(Self.finale)
        } else {
            speech.say(Self.praise[praiseCount % Self.praise.count])
            praiseCount += 1
        }
    }

    private func startOver() {
        withAnimation(.easeInOut(duration: 0.3)) {
            board.clear()
            hearts = 3
            heartsVisible = false
        }
        speech.say(Self.yourTurn)
    }

    // MARK: - Tutorial & lives

    /// The grey spotlight around the next D, with the finger demo and "Let's Try!".
    private func tutorial(s: CGFloat, size: CGSize) -> some View {
        let letter = Self.letterRects[board.nextIndex ?? 0]
        let sceneOrigin = CGPoint(x: (size.width - 1280 * s) / 2, y: (size.height - 889 * s) / 2)
        let box = CGRect(x: sceneOrigin.x + (Self.card.minX + letter.minX) * s,
                         y: sceneOrigin.y + (Self.card.minY + letter.minY) * s,
                         width: letter.width * s, height: letter.height * s)
        let pad = CGSize(width: 46 * s, height: 36 * s)
        return SpotlightOverlay(
            hole: box.insetBy(dx: -pad.width, dy: -pad.height),
            space: "tracingRoot",
            message: "Watch, then trace the D!",
            icon: "hand.draw.fill",
            scale: s,
            showsTapHand: false,
            actionTitle: "Let's Try!",
            onAction: letsTry,
            demo: { hole in
                AnyView(TracingDemo(letter: hole.insetBy(dx: pad.width, dy: pad.height), s: s))
            },
            onTargetTap: letsTry
        )
    }

    private func openTutorial() {
        showTutorial = true
        speech.say(Self.tutorialLine)
    }

    private func letsTry() {
        guard showTutorial else { return }
        showTutorial = false
        speech.say(Self.yourTurn)
    }

    /// A stroke far from the dots. First time: no life lost, the hearts appear and the
    /// tutorial plays again. After that: one heart per mistake.
    private func mistake() {
        guard !showTutorial, !board.allDone else { return }
        if !heartsVisible {
            withAnimation(.spring(duration: 0.5, bounce: 0.4)) { heartsVisible = true }
            flow?.cancel()
            flow = Task {
                speech.say(Self.firstOops)
                try? await Task.sleep(for: .milliseconds(300))
                var waited = 0
                while speech.isBusy, waited < 60, !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(100))
                    waited += 1
                }
                guard !Task.isCancelled else { return }
                openTutorial()
            }
        } else {
            withAnimation(.spring(duration: 0.4, bounce: 0.3)) { hearts = max(hearts - 1, 0) }
            speech.say(Self.oops)
        }
    }
}

/// The tutorial demo: a finger slowly traces the D in stroke order, leaving a green line.
/// Numbered dots show where each stroke starts; arrows show which way to go.
private struct TracingDemo: View {
    let letter: CGRect
    let s: CGFloat
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    /// iOS Reduce Motion, or "Reduce animations" in Parent Settings.
    private var reduceMotion: Bool { systemReduceMotion || AppSettings.shared.reduceAnimations }

    // Timings in seconds (slow on purpose).
    private let stemStart = 0.8, stemEnd = 2.8, bowlStart = 3.6, bowlEnd = 6.8, cycle = 8.4

    var body: some View {
        let stem = TracingBoard.dStem(in: letter, spacing: 2 * s)
        let bowl = TracingBoard.dBowl(in: letter, spacing: 2 * s)
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let t = reduceMotion ? bowlEnd : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: cycle)
            let p1 = progress(t, stemStart, stemEnd)
            let p2 = progress(t, bowlStart, bowlEnd)
            let finger = t < bowlStart - 0.3 ? point(stem, p1) : point(bowl, p2)
            let fade = t > cycle - 0.6 ? (cycle - t) / 0.6 : 1

            ZStack {
                Canvas { context, _ in
                    let green = Color(hex: 0x4DA84A)
                    // Faint guide arrows along each stroke.
                    for (path, show) in [(stem, true), (bowl, t >= stemEnd)] where show {
                        drawArrow(context, path, at: 0.5, color: .white.opacity(0.95))
                    }
                    // The traced part.
                    for (path, p) in [(stem, p1), (bowl, p2)] where p > 0 {
                        var line = Path()
                        let n = max(Int(Double(path.count - 1) * p), 1)
                        line.addLines(Array(path.prefix(n + 1)))
                        context.stroke(line, with: .color(green),
                                       style: StrokeStyle(lineWidth: 13 * s, lineCap: .round, lineJoin: .round))
                    }
                    // Numbered start dots.
                    startDot(context, number: 1, at: stem[0], active: t < bowlStart - 0.3)
                    startDot(context, number: 2, at: CGPoint(x: bowl[0].x + 30 * s, y: bowl[0].y - 30 * s),
                             active: t >= stemEnd)
                }
                .opacity(fade)

                Image(systemName: "hand.point.up.left.fill")
                    .font(.system(size: TextSize.scaled(64 * s)))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35), radius: 6 * s, y: 3 * s)
                    // Put the fingertip (top-left of the symbol) on the line.
                    .position(x: finger.x + 22 * s, y: finger.y + 30 * s)
                    .scaleEffect(isPressing(t) ? 0.94 : 1, anchor: .topLeading)
                    .opacity(fade)
            }
        }
    }

    private func progress(_ t: Double, _ a: Double, _ b: Double) -> Double {
        let x = min(max((t - a) / (b - a), 0), 1)
        return x * x * (3 - 2 * x)   // ease in and out
    }

    private func isPressing(_ t: Double) -> Bool {
        (t > stemStart && t < stemEnd) || (t > bowlStart && t < bowlEnd)
    }

    private func point(_ path: [CGPoint], _ p: Double) -> CGPoint {
        path[min(Int(Double(path.count - 1) * p), path.count - 1)]
    }

    private func startDot(_ context: GraphicsContext, number: Int, at p: CGPoint, active: Bool) {
        let r = (active ? 19 : 15) * s
        context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                     with: .color(Color(hex: active ? 0x4DA84A : 0x9BCB98)))
        context.stroke(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                       with: .color(.white), lineWidth: 3 * s)
        context.draw(Text("\(number)").font(.system(size: TextSize.scaled(20 * s), weight: .heavy, design: .rounded)).foregroundStyle(.white), at: p)
    }

    /// A chevron arrow on the path at `fraction`, pointing the way the stroke goes, set a
    /// little to the outside of the line.
    private func drawArrow(_ context: GraphicsContext, _ path: [CGPoint], at fraction: Double, color: Color) {
        let i = min(max(Int(Double(path.count - 1) * fraction), 1), path.count - 2)
        let a = path[i - 1], b = path[i + 1]
        let angle = atan2(b.y - a.y, b.x - a.x)
        let normal = CGPoint(x: -sin(angle), y: cos(angle))
        let c = CGPoint(x: path[i].x - normal.x * 30 * s, y: path[i].y - normal.y * 30 * s)
        var arrow = Path()
        let len = 16 * s
        arrow.move(to: CGPoint(x: c.x - cos(angle - 0.6) * len, y: c.y - sin(angle - 0.6) * len))
        arrow.addLine(to: c)
        arrow.addLine(to: CGPoint(x: c.x - cos(angle + 0.6) * len, y: c.y - sin(angle + 0.6) * len))
        context.stroke(arrow, with: .color(color), style: StrokeStyle(lineWidth: 6 * s, lineCap: .round, lineJoin: .round))
    }
}

/// Three hearts. They take up their space from the start but stay invisible until the first
/// mistake, then pop in one by one; a lost heart turns into an outline with a little bounce.
private struct TracingHearts: View {
    let hearts: Int
    let visible: Bool
    let s: CGFloat

    var body: some View {
        HStack(spacing: 10 * s) {
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: i < hearts ? "heart.fill" : "heart")
                    .font(.system(size: TextSize.scaled(40 * s), weight: .bold))
                    .foregroundStyle(i < hearts ? Color(hex: 0xEE7B72) : Color(hex: 0xD3CCC0))
                    .shadow(color: .black.opacity(0.12), radius: 3 * s, y: 2 * s)
                    .contentTransition(.symbolEffect(.replace))
                    .scaleEffect(visible ? 1 : 0.01)
                    .opacity(visible ? 1 : 0)
                    .animation(.spring(duration: 0.5, bounce: 0.5).delay(visible ? Double(i) * 0.12 : 0), value: visible)
                    .animation(.spring(duration: 0.4, bounce: 0.6), value: hearts)
            }
        }
        .frame(width: 180 * s, height: 56 * s)
        .background(Capsule().fill(.white.opacity(visible ? 0.85 : 0)))
        .accessibilityElement()
        .accessibilityLabel(visible ? "\(hearts) hearts left" : "")
        .accessibilityHidden(!visible)
    }
}

/// A small burst of stars around a finished letter.
private struct TraceSparkles: View {
    let s: CGFloat
    @State private var go = false

    var body: some View {
        ZStack {
            ForEach(0..<8, id: \.self) { i in
                let angle = Double(i) / 8 * 2 * .pi
                Image(systemName: "star.fill")
                    .font(.system(size: TextSize.scaled((i.isMultiple(of: 2) ? 18 : 12) * s)))
                    .foregroundStyle([Color(hex: 0xF2C94C), Color(hex: 0x74C163), Color(hex: 0xF29CB7)][i % 3])
                    .offset(x: go ? cos(angle) * 105 * s : 0, y: go ? sin(angle) * 105 * s : 0)
                    .scaleEffect(go ? 1 : 0.3)
                    .opacity(go ? 0 : 1)
            }
        }
        .onAppear { withAnimation(.easeOut(duration: 0.9)) { go = true } }
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { TracingRowDottedView() }
}

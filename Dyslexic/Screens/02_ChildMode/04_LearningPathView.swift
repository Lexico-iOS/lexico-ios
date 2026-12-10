// 04 · Learning Path
// Figma: Frame 126 (page "version 2")
//
// The child's home map for Unit 1: a winding road through the letters (B, D, E, F, a checkpoint,
// then G, I, K), green on the left and peach on the right.
// • Letter stops are chunky, toy-like buttons: a thick base, a glossy top and a big letter.
//   Done = coral with three stars. Now = blue, bouncing gently with a pulsing ring and a
//   "Start!" tag. Locked = soft beige with a small padlock.
// • Tapping the current letter starts its lesson. Done letters cheer; locked ones wiggle and the
//   voice says which letter to finish first.
// • Progress comes from `LearningProgress` (D turns into a done stop after its lesson).

import SwiftUI

struct LearningPathView: View {
    /// Starts the lesson for a letter (set by the learning journey). Without it, D plays the short
    /// letter-D video (Components/LetterVideo.swift) and then opens the story.
    var onStartLetter: ((Character) -> Void)? = nil
    /// Shows a "‹" back button in the top-left corner (used by the journey to go back to "Who's using?").
    var onBack: (() -> Void)? = nil

    @State private var progress = LearningProgress.shared
    @State private var speech = SpeechService.shared
    @State private var wiggle: [Character: Int] = [:]
    @State private var cheer: [Character: Int] = [:]
    @State private var appeared = false
    @State private var showIntro = !LearningPathView.introShown
    @State private var openStory = false

    private static var introShown = false

    /// Stops along the road, in the 1366 × 1024 design space.
    private struct Stop: Identifiable {
        let id: Int
        let letter: Character?          // nil = checkpoint
        let point: CGPoint
    }
    private static let stops: [Stop] = [
        Stop(id: 0, letter: "B", point: CGPoint(x: 132, y: 519)),
        Stop(id: 1, letter: "D", point: CGPoint(x: 279, y: 617)),
        Stop(id: 2, letter: "E", point: CGPoint(x: 424, y: 576)),
        Stop(id: 3, letter: "F", point: CGPoint(x: 556, y: 434)),
        Stop(id: 4, letter: nil, point: CGPoint(x: 715, y: 305)),
        Stop(id: 5, letter: "G", point: CGPoint(x: 904, y: 300)),
        Stop(id: 6, letter: "I", point: CGPoint(x: 1048, y: 416)),
        Stop(id: 7, letter: "K", point: CGPoint(x: 1198, y: 563)),
    ]

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width / 1366, geo.size.height / 1024)
            ZStack {
                MapBackground()

                ZStack(alignment: .topLeading) {
                    Clouds(s: s)
                    Road(points: Self.stops.map(\.point) + [CGPoint(x: 1380, y: 690)],
                         doneUpTo: doneRoadIndex, s: s)

                    ForEach(Self.stops) { stop in
                        stopView(stop, s: s)
                            .position(x: stop.point.x * s, y: stop.point.y * s)
                            .scaleEffect(appeared ? 1 : 0.3)
                            .opacity(appeared ? 1 : 0)
                            .animation(.spring(duration: 0.55, bounce: 0.45).delay(Double(stop.id) * 0.06), value: appeared)
                    }

                    // Animated boy from Components/Mascot.swift: breathes, blinks, waves; tap him and he hops.
                    Mascot(.boy, isPaused: openStory)
                        .frame(height: 200 * s)
                        .position(x: 200 * s, y: 924 * s)
                        .accessibilityHidden(true)

                    if let onBack {
                        RoundBackButton(size: 58 * s, action: onBack)
                            .position(x: 66 * s, y: 93 * s)
                    }
                    unitCard(s).position(x: (onBack == nil ? 284 : 364) * s, y: 93 * s)
                    statsRow(s).position(x: 1180 * s, y: 93 * s)
                }
                .frame(width: 1366 * s, height: 1024 * s, alignment: .topLeading)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(isPresented: $openStory) {
            PlayVideoFirst(video: "letter-d") { StoryView() }
        }
        .activityIntro($showIntro,
                       message: "Tap D to start your lesson!",
                       voice: "This is your learning path. Tap the letter D to start!",
                       icon: "star.fill") {
            Self.introShown = true
        }
        .onAppear { appeared = true }
        .onDisappear { speech.stop() }
    }

    /// Index of the last stop the green "done" road reaches.
    private var doneRoadIndex: Int {
        let currentStop = Self.stops.firstIndex { $0.letter == progress.current } ?? Self.stops.count - 1
        return currentStop
    }

    // MARK: - Stops

    @ViewBuilder
    private func stopView(_ stop: Stop, s: CGFloat) -> some View {
        if let letter = stop.letter {
            let state: LetterStop.State = progress.completed.contains(letter) ? .done
                : progress.current == letter ? .now : .locked
            let node = LetterStop(letter: letter, state: state, stars: progress.stars[letter] ?? 0,
                                  wiggle: wiggle[letter, default: 0], cheer: cheer[letter, default: 0], s: s) {
                tapped(letter, state: state)
            }
            if state == .now { node.introTarget() } else { node }
        } else {
            CheckpointStop(s: s) {
                speech.say("This checkpoint opens after letter F.")
            }
        }
    }

    private func tapped(_ letter: Character, state: LetterStop.State) {
        switch state {
        case .now:
            if letter == "D" {
                if let onStartLetter { onStartLetter(letter) } else { openStory = true }
            } else {
                cheer[letter, default: 0] += 1
                speech.say("Letter \(letter) is coming soon!")
            }
        case .done:
            cheer[letter, default: 0] += 1
            speech.say("You finished \(letter)! Great job!")
        case .locked:
            wiggle[letter, default: 0] += 1
            if let now = progress.current { speech.say("Finish \(now) first!") }
        }
    }

    // MARK: - Top bar

    private func unitCard(_ s: CGFloat) -> some View {
        HStack(spacing: 16 * s) {
            Text("1")
                .font(.system(size: TextSize.scaled(26 * s), weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 52 * s, height: 52 * s)
                .background(RoundedRectangle(cornerRadius: 14 * s, style: .continuous).fill(Palette.green))
            VStack(alignment: .leading, spacing: 2 * s) {
                Text("UNIT 1 · ALPHABET")
                    .font(.system(size: TextSize.scaled(15 * s), weight: .heavy, design: .rounded))
                    .tracking(0.8 * s)
                    .foregroundStyle(Palette.ink)
                Text("\(progress.completed.count) of \(LearningProgress.unitLetters.count) letters")
                    .font(.system(size: TextSize.scaled(14 * s), weight: .semibold, design: .rounded))
                    .foregroundStyle(Palette.muted)
                    .contentTransition(.numericText())
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14 * s)
        .frame(width: 496 * s, height: 80 * s)
        .background(RoundedRectangle(cornerRadius: 24 * s, style: .continuous).fill(.white.opacity(0.92)))
        .shadow(color: .black.opacity(0.05), radius: 8 * s, y: 3 * s)
    }

    private func statsRow(_ s: CGFloat) -> some View {
        HStack(spacing: 12 * s) {
            pill(icon: "flame.fill", tint: Color(hex: 0xEE7B5C), text: "6", s: s)
            pill(icon: "star.fill", tint: Color(hex: 0xF2B93B), text: "\(320 + progress.completed.count * 20)", s: s)
            Image(systemName: "person.crop.circle.fill")
                .font(.system(size: TextSize.scaled(44 * s)))
                .foregroundStyle(Palette.ink)
        }
    }

    private func pill(icon: String, tint: Color, text: String, s: CGFloat) -> some View {
        HStack(spacing: 8 * s) {
            Image(systemName: icon).foregroundStyle(tint)
            Text(text).foregroundStyle(Palette.ink).contentTransition(.numericText())
        }
        .font(.system(size: TextSize.scaled(18 * s), weight: .heavy, design: .rounded))
        .padding(.horizontal, 16 * s)
        .frame(height: 48 * s)
        .background(Capsule().fill(.white.opacity(0.92)))
    }
}

// MARK: - Letter stop

/// A chunky, toy-like letter button: thick coloured base, glossy top, big rounded letter.
private struct LetterStop: View {
    enum State { case done, now, locked }

    let letter: Character
    let state: State
    let stars: Int
    let wiggle: Int
    let cheer: Int
    let s: CGFloat
    let action: () -> Void

    @SwiftUI.State private var pulse = false

    private var size: CGFloat { state == .now ? 132 : 112 }
    private var colors: (top: Color, bottom: Color, side: Color, letter: Color) {
        switch state {
        case .done: (Color(hex: 0xFF9E8F), Color(hex: 0xEC6F60), Color(hex: 0xC2513F), .white)
        case .now: (Color(hex: 0x8EC5FF), Color(hex: 0x4F92E8), Color(hex: 0x346FC0), .white)
        case .locked: (Color(hex: 0xF4ECDF), Color(hex: 0xE6D9C5), Color(hex: 0xCDBDA4), Color(hex: 0xB5A288))
        }
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                // Soft ground shadow
                Ellipse().fill(Color.black.opacity(0.10))
                    .frame(width: size * s * 0.9, height: size * s * 0.22)
                    .offset(y: size * s * 0.52)

                // Pulsing ring around the current stop
                if state == .now {
                    Circle()
                        .stroke(colors.bottom.opacity(0.45), lineWidth: 8 * s)
                        .frame(width: size * s * 1.25, height: size * s * 1.25)
                        .scaleEffect(pulse ? 1.18 : 0.95)
                        .opacity(pulse ? 0 : 1)
                        .animation(.easeOut(duration: 1.4).repeatForever(autoreverses: false), value: pulse)
                }

                // Thick side (3D)
                Circle().fill(colors.side)
                    .frame(width: size * s, height: size * s)
                    .offset(y: 10 * s)
                // Top
                Circle()
                    .fill(LinearGradient(colors: [colors.top, colors.bottom], startPoint: .top, endPoint: .bottom))
                    .frame(width: size * s, height: size * s)
                    .overlay(
                        Circle().strokeBorder(.white.opacity(state == .locked ? 0.6 : 0.35), lineWidth: 4 * s)
                    )
                // Shine
                Ellipse()
                    .fill(.white.opacity(state == .locked ? 0.55 : 0.45))
                    .frame(width: size * s * 0.42, height: size * s * 0.2)
                    .rotationEffect(.degrees(-25))
                    .offset(x: -size * s * 0.2, y: -size * s * 0.28)

                Text(String(letter))
                    .font(.system(size: TextSize.scaled(size * s * 0.48), weight: .heavy, design: .rounded))
                    .foregroundStyle(colors.letter)
                    .shadow(color: state == .locked ? .clear : colors.side.opacity(0.6), radius: 0, y: 3 * s)

                if state == .locked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: TextSize.scaled(16 * s), weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 34 * s, height: 34 * s)
                        .background(Circle().fill(Color(hex: 0xBFAE95)))
                        .overlay(Circle().strokeBorder(.white, lineWidth: 2.5 * s))
                        .offset(x: size * s * 0.36, y: size * s * 0.34)
                }

                if state == .done {
                    HStack(spacing: 2 * s) {
                        ForEach(0..<3, id: \.self) { i in
                            Image(systemName: i < stars ? "star.fill" : "star")
                                .font(.system(size: TextSize.scaled((i == 1 ? 26 : 22) * s), weight: .bold))
                                .foregroundStyle(Color(hex: 0xF5B83D))
                                .shadow(color: Color(hex: 0xC98A1C).opacity(0.5), radius: 0, y: 2 * s)
                                .offset(y: i == 1 ? 4 * s : 0)
                                .transition(.scale(scale: 0.1).combined(with: .opacity))
                        }
                    }
                    .offset(y: size * s * 0.72)
                }

                if state == .now {
                    Text("Start!")
                        .font(.system(size: TextSize.scaled(20 * s), weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18 * s)
                        .frame(height: 40 * s)
                        .background(Capsule().fill(Color(hex: 0x346FC0)))
                        .overlay(alignment: .bottom) {
                            Triangle().fill(Color(hex: 0x346FC0))
                                .frame(width: 16 * s, height: 10 * s)
                                .offset(y: 9 * s)
                        }
                        .offset(y: -size * s * 0.82)
                }
            }
            .frame(width: size * s * 1.3, height: size * s * 1.3)
            .contentShape(Circle())
        }
        .buttonStyle(Press())
        // The current stop bounces gently; others cheer or wiggle when tapped.
        .phaseAnimator(state == .now ? [0.0, 1.0] : [0.0]) { content, p in
            content.offset(y: -8 * s * p)
        } animation: { _ in .easeInOut(duration: 0.9) }
        .keyframeAnimator(initialValue: 0.0, trigger: wiggle) { content, a in
            content.rotationEffect(.degrees(a))
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(-10, duration: 0.07)
                CubicKeyframe(9, duration: 0.08)
                CubicKeyframe(-6, duration: 0.08)
                CubicKeyframe(3, duration: 0.07)
                CubicKeyframe(0, duration: 0.07)
            }
        }
        .keyframeAnimator(initialValue: 1.0, trigger: cheer) { content, sc in
            content.scaleEffect(sc)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(1.18, duration: 0.14)
                CubicKeyframe(0.94, duration: 0.12)
                CubicKeyframe(1.0, duration: 0.16)
            }
        }
        .animation(.spring(duration: 0.5, bounce: 0.4), value: state)
        .onAppear { pulse = true }
        .accessibilityLabel("Letter \(String(letter)), \(state == .done ? "done" : state == .now ? "start here" : "locked")")
    }
}

private struct CheckpointStop: View {
    let s: CGFloat
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 10 * s) {
                ZStack {
                    RoundedRectangle(cornerRadius: 30 * s, style: .continuous)
                        .fill(Color(hex: 0xCDBDA4))
                        .offset(y: 9 * s)
                    RoundedRectangle(cornerRadius: 30 * s, style: .continuous)
                        .fill(LinearGradient(colors: [Color(hex: 0xF4ECDF), Color(hex: 0xE6D9C5)], startPoint: .top, endPoint: .bottom))
                    Image(systemName: "lock.fill")
                        .font(.system(size: TextSize.scaled(40 * s), weight: .bold))
                        .foregroundStyle(Color(hex: 0xB5A288))
                }
                .frame(width: 124 * s, height: 124 * s)
                Text("CHECKPOINT")
                    .font(.system(size: TextSize.scaled(14 * s), weight: .heavy, design: .rounded))
                    .tracking(1 * s)
                    .foregroundStyle(Color(hex: 0x9C8B73))
            }
            .offset(y: 16 * s)
        }
        .buttonStyle(Press())
        .accessibilityLabel("Checkpoint, locked")
    }
}

// MARK: - Map pieces

/// The road: a soft green band with a dashed white middle line; the part already travelled is a
/// deeper green.
private struct Road: View {
    let points: [CGPoint]
    let doneUpTo: Int
    let s: CGFloat

    var body: some View {
        ZStack {
            path(upTo: points.count - 1)
                .stroke(Color(hex: 0xBFDCA9), style: StrokeStyle(lineWidth: 40 * s, lineCap: .round, lineJoin: .round))
            path(upTo: doneUpTo)
                .stroke(Color(hex: 0x86C06A), style: StrokeStyle(lineWidth: 40 * s, lineCap: .round, lineJoin: .round))
            path(upTo: points.count - 1)
                .stroke(.white.opacity(0.9), style: StrokeStyle(lineWidth: 5 * s, lineCap: .round, dash: [14 * s, 14 * s]))
        }
        .animation(.easeInOut(duration: 0.8), value: doneUpTo)
        .allowsHitTesting(false)
    }

    /// A smooth curve through the points (Catmull-Rom turned into Bézier curves).
    private func path(upTo last: Int) -> Path {
        var p = Path()
        let pts = points.map { CGPoint(x: $0.x * s, y: $0.y * s) }
        guard pts.count > 1, last > 0 else { return p }
        p.move(to: pts[0])
        for i in 0..<min(last, pts.count - 1) {
            let p0 = pts[max(i - 1, 0)], p1 = pts[i], p2 = pts[i + 1], p3 = pts[min(i + 2, pts.count - 1)]
            let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
            let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
            p.addCurve(to: p2, control1: c1, control2: c2)
        }
        return p
    }
}

private struct Clouds: View {
    let s: CGFloat
    var body: some View {
        ZStack(alignment: .topLeading) {
            cloud(width: 150).position(x: 95 * s, y: 222 * s)
            cloud(width: 170).position(x: 560 * s, y: 168 * s)
            cloud(width: 150).position(x: 1024 * s, y: 222 * s)
        }
        .allowsHitTesting(false)
    }

    private func cloud(width: CGFloat) -> some View {
        ZStack {
            Circle().fill(.white).frame(width: width * 0.45 * s).offset(x: -width * 0.22 * s, y: 8 * s)
            Circle().fill(.white).frame(width: width * 0.55 * s).offset(y: -8 * s)
            Circle().fill(.white).frame(width: width * 0.42 * s).offset(x: width * 0.24 * s, y: 10 * s)
            Capsule().fill(.white).frame(width: width * s, height: width * 0.3 * s).offset(y: width * 0.14 * s)
        }
        .shadow(color: .black.opacity(0.04), radius: 6 * s, y: 3 * s)
        .phaseAnimator([0.0, 1.0]) { content, p in content.offset(x: 10 * s * p) } animation: { _ in .easeInOut(duration: 4) }
    }
}

private struct MapBackground: View {
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                HStack(spacing: 0) {
                    Palette.leftZone.frame(width: geo.size.width * 0.573)
                    Palette.rightZone
                }
                // Soft hills along the bottom
                Path { p in
                    let w = geo.size.width, h = geo.size.height
                    p.move(to: CGPoint(x: 0, y: h * 0.9))
                    p.addQuadCurve(to: CGPoint(x: w * 0.5, y: h * 0.92), control: CGPoint(x: w * 0.25, y: h * 0.84))
                    p.addQuadCurve(to: CGPoint(x: w, y: h * 0.9), control: CGPoint(x: w * 0.75, y: h * 0.98))
                    p.addLine(to: CGPoint(x: w, y: h))
                    p.addLine(to: CGPoint(x: 0, y: h))
                    p.closeSubpath()
                }
                .fill(.white.opacity(0.45))
            }
        }
        .ignoresSafeArea()
    }
}

private struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

private struct Press: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(duration: 0.2, bounce: 0.5), value: configuration.isPressed)
    }
}

private enum Palette {
    static let ink = Color(hex: 0x2B2B2B)
    static let muted = Color(hex: 0x7C7A70)
    static let green = Color(hex: 0x7DB467)
    static let leftZone = Color(hex: 0xE7F0DD)
    static let rightZone = Color(hex: 0xF8E7DF)
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { LearningPathView() }
}

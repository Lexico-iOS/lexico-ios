// 13 · Bubble Pop
// Figma: Group 91 (page "version 2")
//
// "Pop every d bubble!" – the child pops the bubbles with the target letter and leaves the
// look-alikes (b, p, q, o). Bubbles drift gently while they wait.
//
// • Correct bubble: it squishes under the finger, flashes, bursts into droplets and sparkles
//   with a shockwave ring, and its letter flies up into the next empty slot.
// • Wrong bubble: it wobbles like jelly, shakes "no", blushes red, a heart drops away, and a
//   small label says which letter it really is while the target letter in the instruction pulses.
// • All found: the leftover bubbles float away, confetti bursts and a "You did it!" card appears.
//
// The boy mascot from Figma is left out for now; it will be added with the other character art.

import AVFoundation
import SwiftUI

struct BubblePopView: View {
    /// Called by "Continue" on the celebration card (used by the learning journey).
    var onFinish: (() -> Void)? = nil

    @State private var game = BubblePopGame()
    @State private var showIntro = true
    private let voice = SpeechService.shared
    @State private var showCelebration = false
    /// Letters currently flying from a popped bubble to their slot.
    @State private var flights: [LetterFlight] = []
    /// How many slots show a letter (a slot fills when its letter lands).
    @State private var landed = 0
    @State private var slotFrames: [Int: CGRect] = [:]
    @State private var playFrame: CGRect = .zero
    /// After the first (forgiven) mistake, a spotlight guides the child to a correct bubble.
    @State private var guideBubbleID: Int?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    /// iOS Reduce Motion, or "Reduce animations" in Parent Settings.
    private var reduceMotion: Bool { systemReduceMotion || AppSettings.shared.reduceAnimations }

    private static let space = "bubblePop"

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width / 1200, geo.size.height / 1000, 1.15)
            ZStack {
                Palette.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    topBar(s)
                        .padding(.horizontal, 40 * s)
                        .padding(.top, 20 * s)
                    titleRow(s)
                        .introTarget()
                        .padding(.horizontal, 64 * s)
                        .padding(.top, 26 * s)
                    playArea(s)
                        .padding(.horizontal, 30 * s)
                        .padding(.bottom, 30 * s)
                }

                // Letters flying up to their slots, above everything else.
                ZStack {
                    ForEach(flights) { flight in
                        FlyingLetter(flight: flight, scale: s)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .allowsHitTesting(false)

                // Guide after the first mistake: spotlight on a correct bubble.
                if let id = guideBubbleID,
                   let bubble = game.bubbles.first(where: { $0.id == id && !$0.isPopped }),
                   playFrame != .zero {
                    let side = bubble.size * s + 36 * s
                    let center = CGPoint(x: playFrame.minX + bubble.x * playFrame.width,
                                         y: playFrame.minY + bubble.y * playFrame.height)
                    SpotlightOverlay(
                        hole: CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side),
                        space: Self.space,
                        isCircle: true,
                        message: "Pop this one!",
                        icon: "sparkles",
                        scale: s
                    ) {
                        withAnimation(.easeOut(duration: 0.3)) { guideBubbleID = nil }
                        tap(bubble, scale: s)
                    }
                    .transition(.opacity)
                }

                if showCelebration {
                    CelebrationCard(target: game.target, scale: s, onPlayAgain: playAgain, onContinue: onFinish)
                        .transition(.scale(scale: 0.7).combined(with: .opacity))
                }
            }
            .coordinateSpace(.named(Self.space))
        }
        .toolbar(.hidden, for: .navigationBar)
        .activityIntro($showIntro,
                       message: "Pop every \(game.target) bubble!",
                       voice: "Pop every bubble that has the letter \(game.target). Tap a bubble to pop it!",
                       icon: "bubbles.and.sparkles.fill") {
            speakInstruction()
        }
    }

    // MARK: - Top bar (back · hearts). The green progress bar is left out until the full
    // activity count is known.

    private func topBar(_ s: CGFloat) -> some View {
        HStack(spacing: 28 * s) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: TextSize.scaled(22 * s), weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 56 * s, height: 56 * s)
                    .background(RoundedRectangle(cornerRadius: 16 * s, style: .continuous).fill(.white))
                    .shadow(color: .black.opacity(0.06), radius: 6 * s, y: 3 * s)
            }
            .buttonStyle(SquishStyle())
            .accessibilityLabel("Back")

            Spacer(minLength: 0)

            // The hearts always take up their space (so nothing shifts), but stay invisible
            // until the first mistake, when they pop in one after another.
            HStack(spacing: 8 * s) {
                ForEach(0..<game.maxHearts, id: \.self) { index in
                    HeartView(isFull: index < game.hearts, scale: s)
                        .scaleEffect(game.heartsVisible ? 1 : 0.01)
                        .rotationEffect(.degrees(game.heartsVisible ? 0 : -30))
                        .opacity(game.heartsVisible ? 1 : 0)
                        .animation(
                            .spring(duration: 0.55, bounce: 0.55).delay(Double(index) * 0.12),
                            value: game.heartsVisible
                        )
                        .background {
                            if game.heartsVisible {
                                RevealSparkle(delay: Double(index) * 0.12, scale: s)
                            }
                        }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(game.heartsVisible ? "\(game.hearts) hearts left" : "")
            .accessibilityHidden(!game.heartsVisible)
        }
    }

    // MARK: - Title row (instruction · speaker · slots)

    private func titleRow(_ s: CGFloat) -> some View {
        HStack(alignment: .center, spacing: 18 * s) {
            VStack(alignment: .leading, spacing: 4 * s) {
                Text("BUBBLE POP")
                    .font(.system(size: TextSize.scaled(14 * s), weight: .heavy, design: .rounded))
                    .tracking(1.4 * s)
                    .foregroundStyle(Palette.label)
                HStack(alignment: .firstTextBaseline, spacing: 10 * s) {
                    Text("Pop every")
                    TargetLetter(letter: game.target, pulse: game.mistakes, scale: s)
                    Text("bubble!")
                }
                .font(.system(size: TextSize.scaled(34 * s), weight: .bold, design: .rounded))
                .foregroundStyle(Palette.ink)
                .accessibilityElement(children: .combine)
            }

            Button(action: speakInstruction) {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: TextSize.scaled(18 * s), weight: .semibold))
                    .foregroundStyle(Palette.speaker)
                    .frame(width: 48 * s, height: 48 * s)
                    .background(Circle().fill(Palette.speakerBackground))
            }
            .buttonStyle(SquishStyle())
            .accessibilityLabel("Hear the instruction")

            Spacer(minLength: 0)

            HStack(spacing: 12 * s) {
                ForEach(0..<game.totalTargets, id: \.self) { index in
                    SlotView(letter: game.target, isFilled: index < landed, scale: s)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: { frame in
                            slotFrames[index] = frame
                        }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(game.found.count) of \(game.totalTargets) found")
        }
    }

    // MARK: - Play area

    private func playArea(_ s: CGFloat) -> some View {
        GeometryReader { area in
            TimelineView(.animation(paused: reduceMotion)) { timeline in
                let time = timeline.date.timeIntervalSinceReferenceDate
                ZStack {
                    ForEach(game.bubbles) { bubble in
                        let float = floatOffset(for: bubble, time: time, scale: s)
                        BubbleView(
                            bubble: bubble,
                            showHint: game.hintBubbleID == bubble.id,
                            isLeaving: game.isComplete && !bubble.isPopped,
                            scale: s,
                            onTap: { tap(bubble, scale: s) }
                        )
                        .position(
                            x: bubble.x * area.size.width + float.width,
                            y: bubble.y * area.size.height + float.height
                        )
                        // Bubbles that are popped or leaving sit underneath the others.
                        .zIndex(bubble.isPopped ? 0 : 1)
                    }
                }
            }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: { frame in
            playFrame = frame
        }
    }

    /// A slow, gentle drift so each bubble feels alive (each on its own rhythm).
    private func floatOffset(for bubble: BubblePopGame.Bubble, time: TimeInterval, scale s: CGFloat) -> CGSize {
        // The bubble under the guide's spotlight holds still so it stays inside the bright window.
        guard !reduceMotion, !bubble.isPopped, bubble.id != guideBubbleID else { return .zero }
        let phase = Double(bubble.id) * 1.7
        let speed = 0.55 + Double(bubble.id % 3) * 0.12
        return CGSize(
            width: cos(time * speed * 0.7 + phase) * 6 * s,
            height: sin(time * speed + phase) * 10 * s
        )
    }

    // MARK: - Actions

    private func tap(_ bubble: BubblePopGame.Bubble, scale s: CGFloat) {
        let slotIndex = game.found.count
        let result = withAnimation(.spring(duration: 0.5, bounce: 0.3)) {
            game.tap(bubble.id)
        }
        switch result {
        case .correct, .complete:
            PracticeLog.shared.record(correct: true)
            launchLetter(from: bubble, toSlot: slotIndex, scale: s)
            if result == .complete {
                Task {
                    // Let the last letter land in its slot first.
                    try? await Task.sleep(for: .milliseconds(1200))
                    withAnimation(.easeInOut(duration: 1.2)) { game.markComplete() }
                    try? await Task.sleep(for: .milliseconds(500))
                    withAnimation(.spring(duration: 0.6, bounce: 0.35)) { showCelebration = true }
                }
            }
        case .wrong:
            PracticeLog.shared.record(correct: false, letter: game.target)
            Task {
                try? await Task.sleep(for: .milliseconds(1800))
                withAnimation(.easeOut(duration: 0.3)) { game.clearHint(for: bubble.id) }
            }
        case .forgivenMistake:
            PracticeLog.shared.record(correct: false, letter: game.target)
            // No heart is lost. The hearts pop in, and once the wobble has played,
            // a spotlight shows the child a bubble they can pop.
            Task {
                try? await Task.sleep(for: .milliseconds(900))
                if let target = game.nextTarget {
                    withAnimation(.easeOut(duration: 0.4)) { guideBubbleID = target.id }
                }
                try? await Task.sleep(for: .milliseconds(900))
                withAnimation(.easeOut(duration: 0.3)) { game.clearHint(for: bubble.id) }
            }
        case .ignored:
            break
        }
    }

    /// The popped bubble's letter jumps up, arcs across the screen and lands in its slot.
    private func launchLetter(from bubble: BubblePopGame.Bubble, toSlot slotIndex: Int, scale s: CGFloat) {
        guard let slot = slotFrames[slotIndex], playFrame != .zero else {
            withAnimation(.spring(duration: 0.4, bounce: 0.5)) { landed += 1 }
            return
        }
        let start = CGPoint(x: playFrame.minX + bubble.x * playFrame.width,
                            y: playFrame.minY + bubble.y * playFrame.height)
        let letterSize = bubble.size * s * 0.42
        let flight = LetterFlight(id: bubble.id, letter: bubble.letter, from: start,
                                  to: CGPoint(x: slot.midX, y: slot.midY), fontSize: letterSize,
                                  endScale: (26 * s) / letterSize)
        flights.append(flight)
        Task {
            try? await Task.sleep(for: .milliseconds(Int(LetterFlight.duration * 1000)))
            flights.removeAll { $0.id == flight.id }
            withAnimation(.spring(duration: 0.4, bounce: 0.5)) { landed += 1 }
        }
    }

    private func playAgain() {
        withAnimation(.easeOut(duration: 0.25)) { showCelebration = false }
        flights = []
        guideBubbleID = nil
        withAnimation(.spring(duration: 0.6, bounce: 0.3)) {
            landed = 0
            game.reset()
        }
    }

    private func speakInstruction() {
        voice.say("Pop every \(game.target) bubble!")
    }
}

// MARK: - Bubble

private struct BubbleView: View {
    let bubble: BubblePopGame.Bubble
    let showHint: Bool
    /// True once the round is won: unpopped bubbles drift up and away.
    let isLeaving: Bool
    let scale: CGFloat
    let onTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    /// iOS Reduce Motion, or "Reduce animations" in Parent Settings.
    private var reduceMotion: Bool { systemReduceMotion || AppSettings.shared.reduceAnimations }

    private var diameter: CGFloat { bubble.size * scale }
    private var tint: BubbleTint { BubbleTint.all[bubble.tint % BubbleTint.all.count] }

    var body: some View {
        ZStack {
            if bubble.isPopped {
                PopBurst(tint: tint, diameter: diameter)
            } else {
                Button(action: onTap) {
                    ZStack {
                        BubbleSkin(tint: tint, diameter: diameter)
                        Text(String(bubble.letter))
                            .font(.system(size: TextSize.scaled(diameter * 0.42), weight: .bold, design: .rounded))
                            .foregroundStyle(Palette.ink)
                    }
                    .frame(width: diameter, height: diameter)
                    // Wrong tap: blush red.
                    .overlay {
                        Circle()
                            .fill(Palette.wrong.opacity(0.22))
                            .overlay(Circle().strokeBorder(Palette.wrong.opacity(0.8), lineWidth: 4 * scale))
                            .keyframeAnimator(initialValue: 0.0, trigger: bubble.wrongTap) { content, glow in
                                content.opacity(glow)
                            } keyframes: { _ in
                                LinearKeyframe(bubble.wrongTap == nil ? 0 : 1, duration: 0.08)
                                LinearKeyframe(bubble.wrongTap == nil ? 0 : 1, duration: 0.7)
                                LinearKeyframe(0, duration: 0.45)
                            }
                            .allowsHitTesting(false)
                    }
                    // Wrong tap: it recoils like rubber, wobbles like jelly and shakes "no-no".
                    .keyframeAnimator(initialValue: Jelly(), trigger: bubble.wrongTap) { content, jelly in
                        content
                            .scaleEffect(x: jelly.stretchX, y: jelly.stretchY)
                            .rotationEffect(.degrees(jelly.tilt))
                            .offset(y: jelly.recoil * scale)
                    } keyframes: { _ in
                        let on: Double = bubble.wrongTap == nil || reduceMotion ? 0 : 1
                        KeyframeTrack(\.recoil) {
                            SpringKeyframe(16 * on, duration: 0.1)
                            SpringKeyframe(-6 * on, duration: 0.18)
                            SpringKeyframe(0, duration: 0.4, spring: .bouncy)
                        }
                        KeyframeTrack(\.stretchX) {
                            SpringKeyframe(1 + 0.18 * on, duration: 0.11)
                            SpringKeyframe(1 - 0.1 * on, duration: 0.12)
                            SpringKeyframe(1 + 0.06 * on, duration: 0.12)
                            SpringKeyframe(1, duration: 0.3)
                        }
                        KeyframeTrack(\.stretchY) {
                            SpringKeyframe(1 - 0.16 * on, duration: 0.11)
                            SpringKeyframe(1 + 0.1 * on, duration: 0.12)
                            SpringKeyframe(1 - 0.05 * on, duration: 0.12)
                            SpringKeyframe(1, duration: 0.3)
                        }
                        KeyframeTrack(\.tilt) {
                            CubicKeyframe(-9 * on, duration: 0.1)
                            CubicKeyframe(9 * on, duration: 0.12)
                            CubicKeyframe(-6 * on, duration: 0.12)
                            CubicKeyframe(4 * on, duration: 0.1)
                            CubicKeyframe(0, duration: 0.14)
                        }
                    }
                }
                .buttonStyle(BubblePressStyle())
                // Wrong tap: soft red ripples spread out from the bubble.
                .background {
                    if let tapID = bubble.wrongTap {
                        WrongRipple(diameter: diameter, scale: scale)
                            .id(tapID)
                    }
                }
                .accessibilityLabel("Bubble with letter \(String(bubble.letter))")
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.3).combined(with: .opacity),
                    removal: .scale(scale: 1.35).combined(with: .opacity).animation(.easeOut(duration: 0.16))
                ))
            }
        }
        .frame(width: diameter, height: diameter)
        // "That's b" label under a wrongly tapped bubble.
        .overlay(alignment: .bottom) {
            if showHint {
                LetterHint(letter: bubble.letter, scale: scale)
                    .offset(y: 46 * scale)
                    .transition(.scale(scale: 0.5, anchor: .top).combined(with: .opacity))
            }
        }
        // Round won: leftover bubbles float up and away, each at its own pace.
        .offset(y: isLeaving ? -900 * scale : 0)
        .opacity(isLeaving ? 0 : 1)
        .animation(isLeaving ? .easeIn(duration: 1.1).delay(Double(bubble.id % 4) * 0.08) : .default, value: isLeaving)
    }

    private struct Jelly {
        var stretchX = 1.0
        var stretchY = 1.0
        var tilt = 0.0
        var recoil = 0.0
    }
}

/// Squishes the bubble under the finger, like pressing a real soap bubble.
private struct BubblePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(x: configuration.isPressed ? 1.06 : 1, y: configuration.isPressed ? 0.9 : 1)
            .animation(.spring(duration: 0.18, bounce: 0.5), value: configuration.isPressed)
    }
}

/// A glossy soap bubble: soft colour, bright rim, a shine and a little rainbow sheen.
private struct BubbleSkin: View {
    let tint: BubbleTint
    let diameter: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [.white.opacity(0.95), tint.fill, tint.rim.opacity(0.85)],
                        center: UnitPoint(x: 0.38, y: 0.34),
                        startRadius: 0,
                        endRadius: diameter * 0.62
                    )
                )
            Circle()
                .strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.95), tint.rim], startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: max(2, diameter * 0.018)
                )
            // Soft rainbow sheen along the lower edge.
            Circle()
                .trim(from: 0.08, to: 0.3)
                .stroke(
                    AngularGradient(colors: [.pink.opacity(0.35), .yellow.opacity(0.3), .cyan.opacity(0.35), .pink.opacity(0.35)], center: .center),
                    style: StrokeStyle(lineWidth: diameter * 0.035, lineCap: .round)
                )
                .padding(diameter * 0.07)
            // Main shine.
            Ellipse()
                .fill(.white.opacity(0.9))
                .frame(width: diameter * 0.24, height: diameter * 0.12)
                .rotationEffect(.degrees(-35))
                .offset(x: -diameter * 0.2, y: -diameter * 0.25)
                .blur(radius: diameter * 0.006)
            Circle()
                .fill(.white.opacity(0.8))
                .frame(width: diameter * 0.05)
                .offset(x: -diameter * 0.04, y: -diameter * 0.33)
        }
        .frame(width: diameter, height: diameter)
        .shadow(color: tint.rim.opacity(0.4), radius: diameter * 0.08, y: diameter * 0.05)
    }
}

/// The burst when a correct bubble pops: a white flash, a shockwave ring, soapy droplets
/// that fly out and fall with a little gravity, and a few twinkling sparkles.
private struct PopBurst: View {
    let tint: BubbleTint
    let diameter: CGFloat
    var particleCount = 28
    /// Small version for slots and hearts: no flash or skin pieces, shorter reach.
    var isCompact = false

    @State private var start = Date.now
    @State private var particles: [Particle] = []
    @State private var shards = Shard.burst()
    @State private var finished = false

    /// Curved pieces of the bubble's skin that fly off and spin.
    struct Shard {
        let angle: Double
        let speed: Double
        let spin: Double

        static func burst() -> [Shard] {
            (0..<6).map { index in
                Shard(angle: Double(index) / 6 * 2 * .pi + Double.random(in: -0.3...0.3),
                      speed: Double.random(in: 120...220),
                      spin: Double.random(in: -5...5))
            }
        }
    }

    struct Particle {
        let angle: Double
        let speed: Double
        let radius: Double
        let life: Double
        let isSparkle: Bool
        let useRim: Bool

        static func burst(count: Int) -> [Particle] {
            (0..<count).map { index in
                Particle(
                    angle: Double(index) / Double(count) * 2 * .pi + Double.random(in: -0.25...0.25),
                    speed: Double.random(in: 260...560),
                    radius: Double.random(in: 5...13),
                    life: Double.random(in: 0.6...1.0),
                    isSparkle: index % 4 == 0,
                    useRim: index.isMultiple(of: 2)
                )
            }
        }
    }

    var body: some View {
        if !finished {
            TimelineView(.animation) { timeline in
                Canvas { context, size in
                    let t = timeline.date.timeIntervalSince(start)
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let r0 = diameter / 2
                    // Scales distances with bubble size (kept short for compact bursts).
                    let k = isCompact ? diameter / 260 : diameter / 150

                    // 1. Bright flash that swells slightly.
                    if t < 0.16 && !isCompact {
                        let p = t / 0.16
                        let r = r0 * (1 + p * 0.3)
                        context.fill(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)),
                                     with: .radialGradient(Gradient(colors: [.white.opacity(0.95 * (1 - p)), tint.fill.opacity(0.6 * (1 - p))]),
                                                           center: center, startRadius: 0, endRadius: r))
                    }

                    // 2. Two shockwave rings, one just after the other.
                    for (index, delay) in [0.0, 0.08].enumerated() {
                        let local = t - delay
                        guard local > 0, local < 0.45 else { continue }
                        let p = local / 0.45
                        let eased = 1 - pow(1 - p, 3)
                        let r = r0 * (1 + (index == 0 ? 0.9 : 0.55) * eased)
                        context.stroke(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)),
                                       with: .color((index == 0 ? tint.rim : .white).opacity(1 - p)),
                                       lineWidth: max(1, (index == 0 ? 10 : 6) * k * (1 - p)))
                    }

                    // 3. Pieces of the bubble skin flying off and spinning.
                    for shard in shards where t < 0.5 && !isCompact {
                        let p = t / 0.5
                        let drift = shard.speed * k * t
                        let c = CGPoint(x: center.x + cos(shard.angle) * drift,
                                        y: center.y + sin(shard.angle) * drift + 0.5 * 500 * k * t * t)
                        var arc = Path()
                        arc.addArc(center: c, radius: r0 * 0.95,
                                   startAngle: .radians(shard.angle - 0.28 + shard.spin * t),
                                   endAngle: .radians(shard.angle + 0.28 + shard.spin * t), clockwise: false)
                        context.stroke(arc, with: .color(tint.rim.opacity(0.9 * (1 - p))),
                                       style: StrokeStyle(lineWidth: 5 * k * (1 - 0.6 * p), lineCap: .round))
                    }

                    // 4. Droplets and sparkles.
                    for particle in particles where t < particle.life {
                        let p = t / particle.life
                        let distance = r0 * 0.85 + particle.speed * k * t * (1 - 0.35 * p)
                        let x = center.x + cos(particle.angle) * distance
                        let y = center.y + sin(particle.angle) * distance + 0.5 * 650 * k * t * t
                        let r = particle.radius * k * (1 - 0.55 * p)
                        let alpha = 1 - p * p

                        if particle.isSparkle {
                            var star = Path()
                            star.move(to: CGPoint(x: x, y: y - r * 1.8))
                            star.addQuadCurve(to: CGPoint(x: x + r * 1.8, y: y), control: CGPoint(x: x, y: y))
                            star.addQuadCurve(to: CGPoint(x: x, y: y + r * 1.8), control: CGPoint(x: x, y: y))
                            star.addQuadCurve(to: CGPoint(x: x - r * 1.8, y: y), control: CGPoint(x: x, y: y))
                            star.addQuadCurve(to: CGPoint(x: x, y: y - r * 1.8), control: CGPoint(x: x, y: y))
                            context.fill(star, with: .color(Palette.sparkle.opacity(alpha)))
                        } else {
                            let drop = Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
                            context.fill(drop, with: .color((particle.useRim ? tint.rim : .white).opacity(alpha)))
                            context.stroke(drop, with: .color(tint.rim.opacity(alpha * 0.8)), lineWidth: 1)
                        }
                    }
                }
            }
            .frame(width: diameter * 3.6, height: diameter * 3.6)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                if particles.isEmpty { particles = Particle.burst(count: particleCount) }
            }
            .task {
                try? await Task.sleep(for: .seconds(1.1))
                finished = true
            }
        }
    }
}

/// Small label under a wrong bubble: "That's b".
private struct LetterHint: View {
    let letter: Character
    let scale: CGFloat

    var body: some View {
        HStack(spacing: 6 * scale) {
            Text("That's")
                .font(.system(size: TextSize.scaled(17 * scale), weight: .semibold, design: .rounded))
            Text(String(letter))
                .font(.system(size: TextSize.scaled(22 * scale), weight: .heavy, design: .rounded))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14 * scale)
        .padding(.vertical, 6 * scale)
        .background(Capsule().fill(Palette.wrong))
        .shadow(color: Palette.wrong.opacity(0.3), radius: 6 * scale, y: 3 * scale)
        .fixedSize()
    }
}

// MARK: - Instruction letter

/// The green target letter in "Pop every d bubble!". After a wrong tap it does a big
/// friendly bounce so the child's eyes go back to the letter they are looking for.
private struct TargetLetter: View {
    let letter: Character
    let pulse: Int
    let scale: CGFloat

    var body: some View {
        Text(String(letter))
            .font(.system(size: TextSize.scaled(44 * scale), weight: .heavy, design: .rounded))
            .foregroundStyle(Palette.target)
            .padding(.horizontal, 12 * scale)
            .background(
                RoundedRectangle(cornerRadius: 12 * scale, style: .continuous)
                    .fill(Palette.targetBackground)
            )
            .keyframeAnimator(initialValue: 1.0, trigger: pulse) { content, value in
                content.scaleEffect(value)
            } keyframes: { _ in
                SpringKeyframe(pulse == 0 ? 1 : 1.35, duration: 0.18)
                SpringKeyframe(1, duration: 0.5, spring: .bouncy)
            }
    }
}

// MARK: - Slots

/// One of the empty circles at the top right. When a letter lands in it, it squashes,
/// bounces, turns green and gives off a little green sparkle ring.
private struct SlotView: View {
    let letter: Character
    let isFilled: Bool
    let scale: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(isFilled ? Palette.slotFilled : Palette.slotEmpty)
            Circle()
                .strokeBorder(isFilled ? Palette.target : Palette.slotRim, lineWidth: 2.5 * scale)
            if isFilled {
                Text(String(letter))
                    .font(.system(size: TextSize.scaled(26 * scale), weight: .heavy, design: .rounded))
                    .foregroundStyle(Palette.target)
                PopBurst(tint: BubbleTint.landing, diameter: 46 * scale, particleCount: 12, isCompact: true)
            }
        }
        .frame(width: 46 * scale, height: 46 * scale)
        .keyframeAnimator(initialValue: SlotBounce(), trigger: isFilled) { content, bounce in
            content.scaleEffect(x: bounce.width, y: bounce.height)
        } keyframes: { _ in
            let on: Double = isFilled ? 1 : 0
            KeyframeTrack(\.width) {
                SpringKeyframe(1 + 0.35 * on, duration: 0.1)
                SpringKeyframe(1 - 0.08 * on, duration: 0.14)
                SpringKeyframe(1, duration: 0.4, spring: .bouncy)
            }
            KeyframeTrack(\.height) {
                SpringKeyframe(1 + 0.15 * on, duration: 0.1)
                SpringKeyframe(1 + 0.12 * on, duration: 0.14)
                SpringKeyframe(1, duration: 0.4, spring: .bouncy)
            }
        }
    }

    private struct SlotBounce {
        var width = 1.0
        var height = 1.0
    }
}

// MARK: - Letter flight

/// A letter travelling from a popped bubble to its slot.
private struct LetterFlight: Identifiable {
    static let duration: Double = 0.85
    let id: Int
    let letter: Character
    let from: CGPoint
    let to: CGPoint
    let fontSize: CGFloat
    /// Final size relative to `fontSize`, to match the slot letter.
    let endScale: CGFloat
}

/// The letter leaps up out of the bubble, arcs across the screen with a little spin,
/// and shrinks into the slot.
private struct FlyingLetter: View {
    let flight: LetterFlight
    let scale: CGFloat
    @State private var progress = 0.0

    var body: some View {
        Text(String(flight.letter))
            .font(.system(size: TextSize.scaled(flight.fontSize), weight: .heavy, design: .rounded))
            .foregroundStyle(Palette.target)
            .shadow(color: .white, radius: 3 * scale)
            .shadow(color: Palette.target.opacity(0.35), radius: 10 * scale, y: 4 * scale)
            .modifier(ArcFlight(progress: progress, from: flight.from, to: flight.to,
                                endScale: flight.endScale, lift: 170 * scale))
            .onAppear {
                withAnimation(.timingCurve(0.3, 0.0, 0.25, 1.0, duration: LetterFlight.duration)) {
                    progress = 1
                }
            }
    }
}

private struct ArcFlight: ViewModifier, Animatable {
    var progress: Double
    let from: CGPoint
    let to: CGPoint
    let endScale: CGFloat
    let lift: CGFloat

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let p = progress
        let control = CGPoint(x: (from.x + to.x) / 2, y: min(from.y, to.y) - lift)
        let x = (1 - p) * (1 - p) * from.x + 2 * (1 - p) * p * control.x + p * p * to.x
        let y = (1 - p) * (1 - p) * from.y + 2 * (1 - p) * p * control.y + p * p * to.y
        // Grows a little as it leaps out, then shrinks into the slot.
        let leap = 1 + 0.3 * sin(.pi * min(p * 2.2, 1))
        let size = (1 + (endScale - 1) * p * p) * leap
        return content
            .scaleEffect(size)
            .rotationEffect(.degrees(-24 * sin(.pi * p)))
            .position(x: x, y: y)
    }
}

/// Soft red rings that ripple out from a bubble tapped by mistake.
private struct WrongRipple: View {
    let diameter: CGFloat
    let scale: CGFloat
    @State private var start = Date.now
    @State private var finished = false
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    /// iOS Reduce Motion, or "Reduce animations" in Parent Settings.
    private var reduceMotion: Bool { systemReduceMotion || AppSettings.shared.reduceAnimations }

    var body: some View {
        if !finished && !reduceMotion {
            TimelineView(.animation) { timeline in
                Canvas { context, size in
                    let t = timeline.date.timeIntervalSince(start)
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    for (index, delay) in [0.0, 0.16].enumerated() {
                        let local = t - delay
                        guard local > 0, local < 0.55 else { continue }
                        let p = local / 0.55
                        let r = diameter / 2 * (1 + 0.45 * (1 - pow(1 - p, 2)))
                        context.stroke(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)),
                                       with: .color(Palette.wrong.opacity((1 - p) * (index == 0 ? 0.7 : 0.45))),
                                       lineWidth: (index == 0 ? 6 : 4) * scale * (1 - p))
                    }
                }
            }
            .frame(width: diameter * 2, height: diameter * 2)
            .allowsHitTesting(false)
            .task {
                try? await Task.sleep(for: .seconds(0.8))
                finished = true
            }
        }
    }
}

// MARK: - Top bar pieces

/// A heart in the top bar. When one is lost it pops, turns into an outline, and a little
/// red heart drops away below it.
private struct HeartView: View {
    let isFull: Bool
    let scale: CGFloat

    var body: some View {
        ZStack {
            Image(systemName: isFull ? "heart.fill" : "heart")
                .font(.system(size: TextSize.scaled(30 * scale), weight: .semibold))
                .foregroundStyle(isFull ? Palette.heart : Palette.heartEmpty)
                .contentTransition(.symbolEffect(.replace))
                .keyframeAnimator(initialValue: 1.0, trigger: isFull) { content, value in
                    content.scaleEffect(value)
                } keyframes: { _ in
                    SpringKeyframe(1.35, duration: 0.12)
                    SpringKeyframe(1, duration: 0.4, spring: .bouncy)
                }

            // The falling piece.
            Image(systemName: "heart.fill")
                .font(.system(size: TextSize.scaled(30 * scale), weight: .semibold))
                .foregroundStyle(Palette.heart)
                .keyframeAnimator(initialValue: FallingHeart(), trigger: isFull) { content, piece in
                    content
                        .scaleEffect(piece.size)
                        .rotationEffect(.degrees(piece.spin))
                        .offset(y: piece.drop)
                        .opacity(piece.opacity)
                } keyframes: { _ in
                    let falls: Double = isFull ? 0 : 1
                    KeyframeTrack(\.opacity) {
                        LinearKeyframe(falls, duration: 0.01)
                        LinearKeyframe(falls, duration: 0.25)
                        LinearKeyframe(0, duration: 0.45)
                    }
                    KeyframeTrack(\.drop) {
                        CubicKeyframe(-6 * falls, duration: 0.15)
                        CubicKeyframe(46 * falls, duration: 0.55)
                    }
                    KeyframeTrack(\.spin) {
                        CubicKeyframe(28 * falls, duration: 0.7)
                    }
                    KeyframeTrack(\.size) {
                        CubicKeyframe(1 - 0.4 * falls, duration: 0.7)
                    }
                }
                .allowsHitTesting(false)
        }
    }

    private struct FallingHeart {
        var opacity = 0.0
        var drop = 0.0
        var spin = 0.0
        var size = 1.0
    }
}

/// A small sparkle ring behind a heart as it pops into view.
private struct RevealSparkle: View {
    let delay: Double
    let scale: CGFloat
    @State private var show = false

    var body: some View {
        ZStack {
            if show {
                PopBurst(tint: BubbleTint.heartReveal, diameter: 34 * scale, particleCount: 10, isCompact: true)
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(Int(delay * 1000) + 120))
            show = true
        }
    }
}

private struct SquishStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(duration: 0.22, bounce: 0.45), value: configuration.isPressed)
    }
}

// MARK: - Celebration

private struct CelebrationCard: View {
    let target: Character
    let scale: CGFloat
    let onPlayAgain: () -> Void
    var onContinue: (() -> Void)? = nil

    @State private var starsIn = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.18).ignoresSafeArea()

            // Big confetti burst behind the card.
            ForEach(0..<3, id: \.self) { index in
                PopBurst(tint: BubbleTint.all[index + 1], diameter: 260 * scale)
            }

            VStack(spacing: 18 * scale) {
                HStack(alignment: .bottom, spacing: 10 * scale) {
                    ForEach(0..<3, id: \.self) { index in
                        Image(systemName: "star.fill")
                            .font(.system(size: TextSize.scaled((index == 1 ? 64 : 48) * scale)))
                            .foregroundStyle(LinearGradient(colors: [Palette.starTop, Palette.starBottom], startPoint: .top, endPoint: .bottom))
                            .shadow(color: Palette.starBottom.opacity(0.4), radius: 6 * scale, y: 3 * scale)
                            .scaleEffect(starsIn ? 1 : 0.1)
                            .rotationEffect(.degrees(starsIn ? 0 : -40))
                            .opacity(starsIn ? 1 : 0)
                            .animation(.spring(duration: 0.55, bounce: 0.5).delay(0.15 + Double(index) * 0.15), value: starsIn)
                    }
                }

                Text("You found every \(String(target))!")
                    .font(.system(size: TextSize.scaled(38 * scale), weight: .heavy, design: .rounded))
                    .foregroundStyle(Palette.ink)

                HStack(spacing: 16 * scale) {
                    Button(action: onPlayAgain) {
                        Label("Play again", systemImage: "arrow.counterclockwise")
                            .font(.system(size: TextSize.scaled(22 * scale), weight: .bold, design: .rounded))
                            .foregroundStyle(onContinue == nil ? .white : Palette.ink)
                            .padding(.horizontal, 34 * scale)
                            .padding(.vertical, 16 * scale)
                            .background(Capsule().fill(onContinue == nil ? Palette.progress : Color(hex: 0xF1ECE0)))
                            .shadow(color: Palette.progress.opacity(onContinue == nil ? 0.4 : 0), radius: 8 * scale, y: 4 * scale)
                    }
                    .buttonStyle(SquishStyle())
                    if let onContinue {
                        Button(action: onContinue) {
                            Label("Continue", systemImage: "arrow.right")
                                .font(.system(size: TextSize.scaled(22 * scale), weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 34 * scale)
                                .padding(.vertical, 16 * scale)
                                .background(Capsule().fill(Palette.progress))
                                .shadow(color: Palette.progress.opacity(0.4), radius: 8 * scale, y: 4 * scale)
                        }
                        .buttonStyle(SquishStyle())
                    }
                }
            }
            .padding(.horizontal, 60 * scale)
            .padding(.vertical, 40 * scale)
            .background(RoundedRectangle(cornerRadius: 36 * scale, style: .continuous).fill(.white))
            .shadow(color: .black.opacity(0.12), radius: 30 * scale, y: 12 * scale)
        }
        .onAppear { starsIn = true }
    }
}

// MARK: - Styling

private struct BubbleTint {
    let fill: Color
    let rim: Color

    static let all: [BubbleTint] = [
        BubbleTint(fill: Color(hex: 0xE2EEFC), rim: Color(hex: 0xA9C9EE)),   // blue
        BubbleTint(fill: Color(hex: 0xFBE2E6), rim: Color(hex: 0xEDB1BC)),   // pink
        BubbleTint(fill: Color(hex: 0xFDF2CF), rim: Color(hex: 0xEDCF7A)),   // yellow
        BubbleTint(fill: Color(hex: 0xEDE4FA), rim: Color(hex: 0xC5AEEC)),   // purple
        BubbleTint(fill: Color(hex: 0xE2F3DF), rim: Color(hex: 0xA9D6A2)),   // green
    ]

    /// Used for the little sparkle when a letter lands in its slot.
    static let landing = BubbleTint(fill: Color(hex: 0xE4F3E2), rim: Color(hex: 0x5DBB72))
    /// Used for the sparkle when the hearts first appear.
    static let heartReveal = BubbleTint(fill: Color(hex: 0xFDE2DF), rim: Color(hex: 0xEE7B72))
}

private enum Palette {
    static let background = Color(hex: 0xF7F3EA)
    static let ink = Color(hex: 0x2F2B3D)
    static let label = Color(hex: 0x8B8577)

    static let target = Color(hex: 0x3F9A55)
    static let targetBackground = Color(hex: 0xE4F3E2)
    static let speaker = Color(hex: 0x5B8FD8)
    static let speakerBackground = Color(hex: 0xDCE9FA)

    static let slotEmpty = Color(hex: 0xEDE8DE)
    static let slotRim = Color(hex: 0xDDD6C8)
    static let slotFilled = Color(hex: 0xE4F3E2)

    static let track = Color(hex: 0xECE6D9)
    static let progress = Color(hex: 0x7DB467)
    static let progressLight = Color(hex: 0x9CCB86)

    static let heart = Color(hex: 0xEE7B72)
    static let heartEmpty = Color(hex: 0xD3CCC0)
    static let wrong = Color(hex: 0xE5534B)
    static let sparkle = Color(hex: 0xF7C64B)
    static let starTop = Color(hex: 0xFFD966)
    static let starBottom = Color(hex: 0xF5A623)
}

#Preview(traits: .landscapeLeft) {
    BubblePopView()
}

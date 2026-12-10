// 22 · Truck Game
// Figma: truck_letter_game_fixed_1366x1024 1 (page "version 2")
//
// "Listen, then drag the letter into the truck!"
// Eight letter clouds float in the sky. The voice says a letter with a word ("A, as in
// apple."); the child drags that cloud into the truck's trailer. A right letter drops into the
// trailer (it shows there, the truck bounces); a wrong one floats gently back to its spot and the
// letter is said again. When all eight are collected the truck drives off, cab first.
// Tap the speaker bubble to hear the letter again.

import SwiftUI

struct TruckGameView: View {
    /// Called when every letter is in the truck (used by the learning journey).
    var onFinish: (() -> Void)? = nil

    @State private var speech = SpeechService.shared

    @State private var clouds: [Cloud] = TruckGameView.makeClouds()
    @State private var target: String?
    @State private var collected: [String] = []
    @State private var dragging: String?
    @State private var dragOffset: CGSize = .zero
    @State private var shake: [String: Int] = [:]
    @State private var truckBounce = 0
    @State private var driveAway = false
    @State private var speaking = false
    @State private var showIntro = true
    @State private var flow: Task<Void, Never>?
    /// Wrong tries in this round; after two, the right cloud glows as a hint.
    @State private var missesThisRound = 0
    /// The hand that shows how to drag (until the child drags for the first time).
    @State private var showHowTo = false
    @State private var howToProgress = 0.0

    struct Cloud: Identifiable, Equatable {
        let letter: String
        let home: CGPoint            // in the 1366 × 1024 design space
        var id: String { letter }
    }

    private static let letters = ["D", "B", "M", "S", "P", "A", "T", "O"]
    /// The trailer opening (drop zone) in design space.
    private static let trailer = CGRect(x: 620, y: 690, width: 410, height: 250)

    private static func makeClouds() -> [Cloud] {
        let spots: [CGPoint] = [
            CGPoint(x: 170, y: 290), CGPoint(x: 1196, y: 290), CGPoint(x: 420, y: 250), CGPoint(x: 945, y: 255),
            CGPoint(x: 300, y: 460), CGPoint(x: 560, y: 430), CGPoint(x: 815, y: 440), CGPoint(x: 1075, y: 460),
        ]
        return zip(letters.shuffled(), spots).map { Cloud(letter: $0, home: $1) }
    }

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width / 1366, geo.size.height / 1024)
            ZStack {
                TruckBackground()

                ZStack(alignment: .topLeading) {
                    Hills(s: s)
                    speakerPill(s).position(x: 684 * s, y: 112 * s)

                    // "Drop it here!" while a letter is being dragged.
                    if dragging != nil {
                        DropHereTag(s: s)
                            .position(x: Self.trailer.midX * s, y: (Self.trailer.minY - 40) * s)
                            .transition(.scale(scale: 0.6).combined(with: .opacity))
                    }

                    truck(s)
                        .introTarget()
                        .position(x: 706 * s, y: 830 * s)
                        .offset(x: driveAway ? -1500 * s : 0)   // the cab faces left: drive forward

                    fox(s).position(x: 1250 * s, y: 835 * s)

                    ForEach(clouds) { cloud in
                        if !collected.contains(cloud.letter) {
                            cloudView(cloud, s: s)
                        }
                    }

                    // How to play: a hand drags the cloud into the truck, again and again,
                    // until the child drags something.
                    if showHowTo, dragging == nil, let target, let cloud = clouds.first(where: { $0.letter == target }) {
                        howToHand(from: cloud.home, s: s)
                    }
                }
                .animation(.spring(duration: 0.35, bounce: 0.4), value: dragging)
                .frame(width: 1366 * s, height: 1024 * s, alignment: .topLeading)

                if collected.count == Self.letters.count, onFinish == nil, driveAway {
                    playAgainButton(s)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.success, trigger: collected.count)
        .sensoryFeedback(.impact(weight: .light), trigger: shake.values.reduce(0, +))
        .activityIntro($showIntro,
                       message: "Drag the letter you hear into the truck!",
                       voice: "Listen to the letter. Then drag it into the truck!") {
            nextRound(after: 0.3)
            showHowTo = true
        }
        .task {
            var lines: [String] = []
            for l in Self.letters { lines += [soundLine(l), rightLine(l)] }
            speech.prefetch(lines: lines + ["Well done! The truck is full!"])
        }
        .onDisappear {
            flow?.cancel()
            speech.stop()
        }
    }

    // MARK: - Pieces

    private func speakerPill(_ s: CGFloat) -> some View {
        Button { playSound() } label: {
            HStack(spacing: 22 * s) {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: TextSize.scaled(42 * s), weight: .semibold))
                    .foregroundStyle(.white)
                    .symbolEffect(.variableColor.iterative, options: .repeating, isActive: speaking)
                    .frame(width: 100 * s, height: 100 * s)
                    .background(Circle().fill(LinearGradient(colors: [Color(hex: 0x9479D8), Color(hex: 0x6D54B7)], startPoint: .top, endPoint: .bottom)))
                VStack(alignment: .leading, spacing: 2 * s) {
                    Text("Listen, then drag")
                        .font(.system(size: TextSize.scaled(29 * s), weight: .regular))
                        .foregroundStyle(Color(hex: 0x5A4E7A))
                    Text("the letter into the truck!")
                        .font(.system(size: TextSize.scaled(29 * s), weight: .bold))
                        .foregroundStyle(Color(hex: 0x3E3266))
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16 * s)
            .frame(width: 709 * s, height: 130 * s)
            .background(Capsule().fill(.white.opacity(0.94)))
            .shadow(color: Color(hex: 0x6D54B7, opacity: 0.1), radius: 12 * s, y: 4 * s)
        }
        .buttonStyle(Squish())
        .accessibilityLabel("Hear the sound again")
    }

    private func cloudView(_ cloud: Cloud, s: CGFloat) -> some View {
        let isDragging = dragging == cloud.letter
        let hint = missesThisRound >= 2 && cloud.letter == target && !isDragging
        return LetterCloud(letter: cloud.letter, s: s, lifted: isDragging, hint: hint)
            .keyframeAnimator(initialValue: 0.0, trigger: shake[cloud.letter, default: 0]) { content, x in
                content.offset(x: x)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(-14, duration: 0.08)
                    CubicKeyframe(11, duration: 0.09)
                    CubicKeyframe(-6, duration: 0.09)
                    CubicKeyframe(0, duration: 0.1)
                }
            }
            .position(x: cloud.home.x * s, y: cloud.home.y * s)
            .offset(isDragging ? dragOffset : .zero)
            .zIndex(isDragging ? 10 : 0)
            .gesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { value in
                        guard !showIntro, !driveAway else { return }
                        if dragging == nil { dragging = cloud.letter; showHowTo = false }
                        guard dragging == cloud.letter else { return }
                        dragOffset = value.translation
                    }
                    .onEnded { value in
                        guard dragging == cloud.letter else { return }
                        drop(cloud, at: CGPoint(x: cloud.home.x + value.translation.width / s,
                                                y: cloud.home.y + value.translation.height / s))
                    }
            )
            .accessibilityLabel("Letter \(cloud.letter)")
            .accessibilityAction(named: "Put in the truck") { drop(cloud, at: CGPoint(x: Self.trailer.midX, y: Self.trailer.midY)) }
    }

    private func truck(_ s: CGFloat) -> some View {
        TruckArt(letters: collected, s: s)
            .frame(width: 660 * s, height: 300 * s)
            // The trailer glows while a letter is being dragged, to show where it goes.
            .overlay(alignment: .topLeading) {
                if dragging != nil {
                    RoundedRectangle(cornerRadius: 22 * s, style: .continuous)
                        .stroke(Color(hex: 0xF2C94C), lineWidth: 7 * s)
                        .shadow(color: Color(hex: 0xF2C94C), radius: 14 * s)
                        .frame(width: 420 * s, height: 210 * s)
                        .offset(x: 230 * s, y: 26 * s)
                        .phaseAnimator([0.5, 1.0]) { content, o in content.opacity(o) } animation: { _ in .easeInOut(duration: 0.5) }
                        .allowsHitTesting(false)
                }
            }
            .keyframeAnimator(initialValue: 0.0, trigger: truckBounce) { content, y in
                content.offset(y: y)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(10, duration: 0.1)
                    CubicKeyframe(-8, duration: 0.14)
                    CubicKeyframe(0, duration: 0.18)
                }
            }
            .animation(.easeIn(duration: 1.6), value: driveAway)
            .accessibilityLabel("Truck with \(collected.count) letters")
    }

    private func fox(_ s: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            Circle().fill(Color(hex: 0xB79BDE).opacity(0.75)).frame(width: 260 * s, height: 260 * s).offset(x: 20 * s, y: 40 * s)
            Image("FoxMascot")
                .resizable()
                .scaledToFit()
                .frame(height: 380 * s)
                .keyframeAnimator(initialValue: 0.0, trigger: collected.count) { content, y in
                    content.offset(y: y)
                } keyframes: { _ in
                    KeyframeTrack {
                        CubicKeyframe(-30, duration: 0.18)
                        CubicKeyframe(0, duration: 0.2)
                    }
                }
        }
        .accessibilityHidden(true)
    }

    private func playAgainButton(_ s: CGFloat) -> some View {
        Button {
            withAnimation(.spring(duration: 0.5)) {
                clouds = Self.makeClouds()
                collected = []
                driveAway = false
            }
            nextRound(after: 0.6)
        } label: {
            Label("Play again", systemImage: "arrow.counterclockwise")
                .font(.system(size: TextSize.scaled(26 * s), weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 36 * s)
                .frame(height: 72 * s)
                .background(Capsule().fill(Color(hex: 0x6D54B7)))
        }
        .buttonStyle(Squish())
    }

    // MARK: - Game

    private func drop(_ cloud: Cloud, at point: CGPoint) {
        let inTruck = Self.trailer.insetBy(dx: -60, dy: -80).contains(point)
        if inTruck, cloud.letter == target {
            PracticeLog.shared.record(correct: true)
            withAnimation(.spring(duration: 0.45, bounce: 0.3)) {
                collected.append(cloud.letter)
                dragging = nil
                dragOffset = .zero
            }
            truckBounce += 1
            target = nil
            missesThisRound = 0
            run {
                speech.say(rightLine(cloud.letter))
                await waitForSpeech()
                if collected.count == Self.letters.count { await finishGame() } else { nextRound(after: 0.2) }
            }
        } else {
            withAnimation(.spring(duration: 0.55, bounce: 0.45)) {
                dragging = nil
                dragOffset = .zero
            }
            if inTruck, let target {
                PracticeLog.shared.record(correct: false, letter: target.first)
                shake[cloud.letter, default: 0] += 1
                missesThisRound += 1
                run {
                    speaking = true
                    speech.say(wrongLine(cloud.letter, target: target))
                    await waitForSpeech()
                    speaking = false
                }
            }
        }
    }

    private func nextRound(after delay: Double) {
        let left = Self.letters.filter { !collected.contains($0) }
        guard let next = left.randomElement() else { return }
        target = next
        run {
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            speaking = true
            speech.say(soundLine(next))
            await waitForSpeech()
            speaking = false
        }
    }

    private func playSound() {
        guard let target, !showIntro else { return }
        run {
            speaking = true
            speech.say(soundLine(target))
            await waitForSpeech()
            speaking = false
        }
    }

    private func finishGame() async {
        driveAway = true
        speech.say("Well done! The truck is full!")
        await waitForSpeech()
        try? await Task.sleep(for: .seconds(0.4))
        guard !Task.isCancelled else { return }
        onFinish?()
    }

    private func run(_ work: @escaping @MainActor () async -> Void) {
        flow?.cancel()
        speaking = false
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

    private func soundLine(_ l: String) -> String { "Find the letter \(l)!" }
    private func rightLine(_ l: String) -> String { "Yes! That's \(l)!" }
    private func wrongLine(_ l: String, target: String) -> String { "That's \(l). Find the letter \(target)!" }

    /// A hand that picks up the cloud and carries it into the truck, slowly, on a loop.
    private func howToHand(from start: CGPoint, s: CGFloat) -> some View {
        let end = CGPoint(x: Self.trailer.midX, y: Self.trailer.midY - 20)
        return TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.6) / 2.6
            // 0–0.15 press, 0.15–0.75 carry, 0.75–1 fade out
            let carry = min(max((t - 0.15) / 0.6, 0), 1)
            let eased = carry * carry * (3 - 2 * carry)
            let x = start.x + (end.x - start.x) * eased
            let y = start.y + (end.y - start.y) * eased - sin(eased * .pi) * 60
            let fade = t > 0.8 ? max(0, 1 - (t - 0.8) / 0.2) : 1
            ZStack {
                // A faint cloud travelling with the hand, so it's clear the cloud goes in the truck.
                CloudShape()
                    .fill(Color.white.opacity(0.75))
                    .overlay(CloudShape().stroke(Color(hex: 0xCDBDEB), style: StrokeStyle(lineWidth: 3 * s, dash: [8 * s, 6 * s])))
                    .frame(width: 170 * s, height: 105 * s)
                    .position(x: x * s, y: y * s)
                    .opacity(carry > 0 ? 1 : 0)
                Image(systemName: "hand.point.up.left.fill")
                    .font(.system(size: TextSize.scaled(70 * s)))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35), radius: 8 * s, y: 4 * s)
                    .scaleEffect(t < 0.15 ? 1 - t : 0.88)
                    .position(x: (x + 26) * s, y: (y + 40) * s)
            }
            .opacity(fade)
        }
        .allowsHitTesting(false)
        .transition(.opacity)
    }
}

// MARK: - Art

/// A fluffy cloud carrying a letter; it bobs gently and lifts up while dragged.
private struct LetterCloud: View {
    let letter: String
    let s: CGFloat
    let lifted: Bool
    var hint = false

    var body: some View {
        ZStack {
            CloudShape()
                .fill(hint ? Color(hex: 0xFFF6D6) : Color(hex: 0xFFFDF6))
                .overlay(CloudShape().stroke(hint ? Color(hex: 0xF2C94C) : Color(hex: 0xCDBDEB), lineWidth: (hint ? 5 : 3) * s))
                .shadow(color: Color(hex: 0xF2C94C, opacity: hint ? 0.7 : 0), radius: 16 * s)
                .shadow(color: Color(hex: 0x6D54B7, opacity: lifted ? 0.3 : 0.12), radius: (lifted ? 18 : 8) * s, y: (lifted ? 12 : 5) * s)
            Text(letter)
                .font(.system(size: TextSize.scaled(64 * s), weight: .heavy, design: .rounded))
                .foregroundStyle(Color(hex: 0x4E3F7A))
                .offset(y: 6 * s)
        }
        .frame(width: 210 * s, height: 130 * s)
        .scaleEffect(lifted ? 1.12 : 1)
        .phaseAnimator(lifted ? [0.0] : [0.0, 1.0]) { content, p in
            content.offset(y: -6 * s * p).scaleEffect(hint ? 1 + 0.08 * p : 1)
        } animation: { _ in hint ? .easeInOut(duration: 0.6) : .easeInOut(duration: 1.8) }
        .animation(.spring(duration: 0.3, bounce: 0.4), value: lifted)
        .contentShape(Rectangle())
    }
}

/// "Drop it here!" with a bouncing arrow, shown above the trailer while dragging.
private struct DropHereTag: View {
    let s: CGFloat
    var body: some View {
        VStack(spacing: 4 * s) {
            Text("Drop it here!")
                .font(.system(size: TextSize.scaled(24 * s), weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 22 * s)
                .frame(height: 50 * s)
                .background(Capsule().fill(Color(hex: 0x6D54B7)))
            Image(systemName: "arrow.down")
                .font(.system(size: TextSize.scaled(30 * s), weight: .heavy))
                .foregroundStyle(Color(hex: 0x6D54B7))
        }
        .phaseAnimator([0.0, 1.0]) { content, p in content.offset(y: 8 * s * p) } animation: { _ in .easeInOut(duration: 0.5) }
        .allowsHitTesting(false)
    }
}

private struct CloudShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let w = r.width, h = r.height
        p.addEllipse(in: CGRect(x: r.minX, y: r.minY + h * 0.35, width: w * 0.42, height: h * 0.6))
        p.addEllipse(in: CGRect(x: r.minX + w * 0.2, y: r.minY + h * 0.05, width: w * 0.42, height: h * 0.75))
        p.addEllipse(in: CGRect(x: r.minX + w * 0.45, y: r.minY + h * 0.15, width: w * 0.4, height: h * 0.7))
        p.addEllipse(in: CGRect(x: r.minX + w * 0.6, y: r.minY + h * 0.4, width: w * 0.4, height: h * 0.58))
        p.addRoundedRect(in: CGRect(x: r.minX + w * 0.1, y: r.minY + h * 0.5, width: w * 0.8, height: h * 0.48), cornerSize: CGSize(width: h * 0.24, height: h * 0.24))
        return p.normalized(eoFill: false)
    }
}

/// The yellow-and-purple truck, drawn in code. Collected letters peek out of the trailer.
private struct TruckArt: View {
    let letters: [String]
    let s: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Ground shadow
            Ellipse().fill(Color.black.opacity(0.08))
                .frame(width: 620 * s, height: 34 * s)
                .offset(x: 20 * s, y: 270 * s)

            // Collected letters inside the trailer (peeking over the edge).
            ForEach(Array(letters.enumerated()), id: \.offset) { i, l in
                Text(l)
                    .font(.system(size: TextSize.scaled(34 * s), weight: .heavy, design: .rounded))
                    .foregroundStyle(Color(hex: 0x4E3F7A))
                    .frame(width: 52 * s, height: 52 * s)
                    .background(RoundedRectangle(cornerRadius: 12 * s).fill(Color(hex: 0xFFFDF6)))
                    .overlay(RoundedRectangle(cornerRadius: 12 * s).strokeBorder(Color(hex: 0xCDBDEB), lineWidth: 2 * s))
                    .rotationEffect(.degrees(Double((i * 37) % 21) - 10))
                    .offset(x: (262 + CGFloat(i % 4) * 88) * s, y: (i < 4 ? 8 : -20) * s)
                    .transition(.scale(scale: 0.2).combined(with: .offset(y: -80 * s)))
            }

            // Trailer
            RoundedRectangle(cornerRadius: 18 * s, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0xA07BDB), Color(hex: 0x7A55C2)], startPoint: .top, endPoint: .bottom))
                .frame(width: 400 * s, height: 190 * s)
                .offset(x: 240 * s, y: 40 * s)
            RoundedRectangle(cornerRadius: 8 * s)
                .fill(Color(hex: 0x4B3484))
                .frame(width: 400 * s, height: 22 * s)
                .offset(x: 240 * s, y: 34 * s)
            RoundedRectangle(cornerRadius: 6 * s)
                .fill(Color.white.opacity(0.25))
                .frame(width: 330 * s, height: 10 * s)
                .offset(x: 270 * s, y: 80 * s)

            // Cab
            UnevenRoundedRectangle(topLeadingRadius: 40 * s, bottomLeadingRadius: 16 * s, bottomTrailingRadius: 8 * s, topTrailingRadius: 16 * s, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0xF9CF5A), Color(hex: 0xEDB436)], startPoint: .top, endPoint: .bottom))
                .frame(width: 220 * s, height: 170 * s)
                .offset(x: 30 * s, y: 60 * s)
            RoundedRectangle(cornerRadius: 14 * s, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0xCFEBFA), Color(hex: 0x9FD2EE)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 120 * s, height: 78 * s)
                .offset(x: 70 * s, y: 80 * s)
            Capsule().fill(Color(hex: 0xC9902A)).frame(width: 40 * s, height: 8 * s).offset(x: 150 * s, y: 180 * s)
            Circle().fill(Color(hex: 0xFFF2B8)).frame(width: 26 * s, height: 26 * s).offset(x: 18 * s, y: 168 * s)

            // Wheels
            ForEach([110.0, 510.0], id: \.self) { x in
                ZStack {
                    Circle().fill(Color(hex: 0x3A2A55))
                    Circle().fill(Color(hex: 0xFFFDF6)).frame(width: 52 * s, height: 52 * s)
                    Circle().fill(Color(hex: 0xC4ADE8)).frame(width: 30 * s, height: 30 * s)
                }
                .frame(width: 96 * s, height: 96 * s)
                .offset(x: x * s, y: 196 * s)
            }
        }
        .frame(width: 660 * s, height: 300 * s, alignment: .topLeading)
        .animation(.spring(duration: 0.45, bounce: 0.4), value: letters)
    }
}

private struct Hills: View {
    let s: CGFloat
    var body: some View {
        ZStack(alignment: .topLeading) {
            // Back hills
            Path { p in
                p.move(to: CGPoint(x: 0, y: 610 * s))
                for i in 0...6 {
                    let x = CGFloat(i) * 230 * s
                    p.addQuadCurve(to: CGPoint(x: x + 230 * s, y: 600 * s), control: CGPoint(x: x + 115 * s, y: 520 * s))
                }
                p.addLine(to: CGPoint(x: 1366 * s, y: 1024 * s))
                p.addLine(to: CGPoint(x: 0, y: 1024 * s))
                p.closeSubpath()
            }
            .fill(Color(hex: 0xDCD0F3))
            // Sand
            Path { p in
                p.move(to: CGPoint(x: 0, y: 790 * s))
                p.addQuadCurve(to: CGPoint(x: 1366 * s, y: 770 * s), control: CGPoint(x: 680 * s, y: 730 * s))
                p.addLine(to: CGPoint(x: 1366 * s, y: 1024 * s))
                p.addLine(to: CGPoint(x: 0, y: 1024 * s))
                p.closeSubpath()
            }
            .fill(Color(hex: 0xFBEBC9))
        }
        .allowsHitTesting(false)
    }
}

private struct TruckBackground: View {
    var body: some View {
        LinearGradient(colors: [Color(hex: 0xEDE7FC), Color(hex: 0xE4DCF8), Color(hex: 0xFBEBC9)],
                       startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }
}

private struct Squish: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(duration: 0.2, bounce: 0.4), value: configuration.isPressed)
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { TruckGameView() }
}

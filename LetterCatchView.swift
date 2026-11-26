//
//  LetterCatchView.swift
//  Lexico
//
//  "Listen to the sound and collect the matching letter!" — iPad landscape game.
//  Tap (or drag) the cloud whose letter matches the sound into the truck.
//  All art is SwiftUI vector drawing; requires iOS 17+.
//
//  Audio: plays a bundled "sound_<LETTER>.m4a/.mp3/.wav" when present,
//  otherwise speaks the letter sound with the system voice.
//

import SwiftUI
import AVFoundation

// MARK: - Screen

struct LetterCatchView: View {
    @State private var clouds: [CloudItem] = Round.first.clouds
    @State private var target: String = Round.first.target
    @State private var dragging: UUID?
    @State private var dragOffset: CGSize = .zero
    @State private var flying: UUID?            // the correct cloud on its way into the truck
    @State private var wrongID: UUID?
    @State private var shakes: [UUID: Int] = [:]
    @State private var cargo: String?           // letter riding in the truck
    @State private var truckX: CGFloat = 0
    @State private var truckBump = 0
    @State private var driving = false           // spinning wheels, thick smoke, speed blur
    @State private var cheer = 0                // cat happy trigger + success haptic
    @State private var sad = 0                  // cat sad trigger + error haptic
    @State private var speaking = false
    @State private var locked = false

    var body: some View {
        GeometryReader { geo in
            // Design canvas is 906 x 682; height fits the screen, extra width extends the scenery.
            let s = geo.size.height / Layout.size.height
            let w = geo.size.width / s
            let dx = (w - Layout.size.width) / 2
            scene(width: w, dx: dx)
                .frame(width: w, height: Layout.size.height)
                .scaleEffect(s, anchor: .topLeading)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        .ignoresSafeArea()
        .background(Palette.skyTop)
        .sensoryFeedback(.success, trigger: cheer)
        .sensoryFeedback(.error, trigger: sad)
        .task {
            try? await Task.sleep(for: .seconds(0.7))
            playSound()
        }
    }

    private func scene(width w: CGFloat, dx: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            Scenery(width: w, dx: dx)

            instructionBanner
                .position(x: 451 + dx, y: 74)

            Truck(cargo: cargo, bump: truckBump, driving: driving)
                .position(x: 466 + dx + truckX, y: 562)

            // After the truck so the incoming truck passes behind the cat.
            CatMascot(happy: cheer, sad: sad)
                .position(x: 833 + 2 * dx, y: 546)

            ForEach(Array(clouds.enumerated()), id: \.element.id) { index, cloud in
                cloudView(cloud, index: index, dx: dx)
            }

            if cheer > 0 {
                ConfettiBurst()
                    .id(cheer)
                    .position(x: 545 + dx + truckX, y: 470)
            }
        }
        .coordinateSpace(.named("scene"))
    }

    // MARK: Banner

    private var instructionBanner: some View {
        HStack(spacing: 18) {
            Button(action: playSound) {
                Image(systemName: "speaker.wave.2")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.white)
                    .symbolEffect(.variableColor.iterative, isActive: speaking)
                    .frame(width: 74, height: 74)
                    .background(Circle().fill(Palette.purple))
            }
            .buttonStyle(SquishButtonStyle())
            .accessibilityLabel("Play the sound again")

            VStack(alignment: .leading, spacing: 2) {
                Text("Listen to the sound and")
                    .font(.system(size: 21, weight: .regular))
                Text("collect the matching letter!")
                    .font(.system(size: 22, weight: .bold))
            }
            .foregroundStyle(Palette.ink)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
        }
        .padding(.leading, 7)
        .frame(width: 474, height: 88)
        .background {
            Capsule()
                .fill(.white)
                .overlay(Capsule().stroke(Palette.lilacLine, lineWidth: 3))
                .shadow(color: Palette.purple.opacity(0.08), radius: 10, y: 6)
        }
    }

    // MARK: Clouds

    private func cloudView(_ cloud: CloudItem, index: Int, dx: CGFloat) -> some View {
        let isDragging = dragging == cloud.id
        let isFlying = flying == cloud.id
        let home = CGPoint(x: cloud.home.x + dx, y: cloud.home.y)
        let point: CGPoint = isFlying
            ? CGPoint(x: Layout.bedCenter.x + dx + truckX, y: Layout.bedCenter.y)
            : CGPoint(x: home.x + (isDragging ? dragOffset.width : 0), y: home.y + (isDragging ? dragOffset.height : 0))

        return CloudBubble(letter: cloud.letter, wrong: wrongID == cloud.id, floating: !isDragging && !isFlying,
                           phase: index, shake: shakes[cloud.id, default: 0])
            .scaleEffect(isFlying ? 0.35 : isDragging ? 1.08 : 1)
            .opacity(isFlying ? 0 : 1)
            .position(point)
            .zIndex(isDragging || isFlying ? 10 : 0)
            .transition(.scale(scale: 0.2).combined(with: .opacity)
                .animation(.spring(response: 0.5, dampingFraction: 0.6).delay(Double(index) * 0.07)))
            .onTapGesture { collect(cloud) }
            .gesture(
                DragGesture(minimumDistance: 6, coordinateSpace: .named("scene"))
                    .onChanged { value in
                        guard !locked else { return }
                        dragging = cloud.id
                        dragOffset = value.translation
                    }
                    .onEnded { value in
                        guard !locked else { return }
                        let drop = CGPoint(x: cloud.home.x + value.translation.width,
                                           y: cloud.home.y + value.translation.height)
                        if Layout.truckDrop.contains(drop) {
                            collect(cloud)
                        } else {
                            withAnimation(.spring(response: 0.45, dampingFraction: 0.65)) {
                                dragging = nil
                                dragOffset = .zero
                            }
                        }
                    }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Letter \(cloud.letter)")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { collect(cloud) }
    }

    // MARK: Game flow

    private func playSound() {
        LetterSound.shared.play(target)
        speaking = true
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            speaking = false
        }
    }

    private func collect(_ cloud: CloudItem) {
        guard !locked else { return }
        if cloud.letter == target {
            locked = true
            Task { await celebrate(cloud) }
        } else {
            miss(cloud)
        }
    }

    private func miss(_ cloud: CloudItem) {
        shakes[cloud.id, default: 0] += 1
        sad += 1
        withAnimation(.easeOut(duration: 0.15)) { wrongID = cloud.id }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.6)) {
            dragging = nil
            dragOffset = .zero
        }
        AccessibilityNotification.Announcement("Not quite. Listen again.").post()
        Task {
            try? await Task.sleep(for: .seconds(0.8))
            if wrongID == cloud.id { withAnimation(.easeOut(duration: 0.3)) { wrongID = nil } }
            playSound()
        }
    }

    private func celebrate(_ cloud: CloudItem) async {
        // 1. Cloud flies into the truck bed.
        withAnimation(.spring(response: 0.55, dampingFraction: 0.8)) {
            flying = cloud.id
            dragging = nil
            dragOffset = .zero
        }
        try? await Task.sleep(for: .seconds(0.45))

        // 2. Letter lands in the truck; truck bounces, cat cheers, confetti.
        withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) { cargo = cloud.letter }
        truckBump += 1
        cheer += 1
        AccessibilityNotification.Announcement("Great job! That's \(cloud.letter).").post()
        try? await Task.sleep(for: .seconds(1.5))

        // 3. Clouds pop away, engine revs, truck speeds off the way it faces (left).
        withAnimation(.easeIn(duration: 0.3)) { clouds = [] }
        driving = true
        try? await Task.sleep(for: .seconds(0.35))
        withAnimation(.easeIn(duration: 0.9)) { truckX = -1300 }
        try? await Task.sleep(for: .seconds(0.95))

        // 4. New round: empty truck races in from the right and brakes, new clouds pop in.
        let next = Round.random(avoiding: target)
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) {
            flying = nil
            cargo = nil
            truckX = 1300
            target = next.target
        }
        withAnimation(.timingCurve(0.2, 0.8, 0.3, 1, duration: 1.1)) { truckX = 0 }
        try? await Task.sleep(for: .seconds(0.9))
        driving = false
        truckBump += 1   // settles on its suspension as it brakes
        withAnimation { clouds = next.clouds }
        try? await Task.sleep(for: .seconds(0.7))
        locked = false
        playSound()
    }
}

// MARK: - Rounds

private struct CloudItem: Identifiable {
    let id = UUID()
    let letter: String
    let home: CGPoint
}

private struct Round {
    let clouds: [CloudItem]
    let target: String

    /// Cloud spots measured from the design (Z, P, Y, O, W positions).
    static let homes = [CGPoint(x: 100, y: 170), CGPoint(x: 573, y: 165), CGPoint(x: 808, y: 195),
                        CGPoint(x: 308, y: 272), CGPoint(x: 563, y: 342)]

    static let first = Round(letters: ["Z", "P", "Y", "O", "W"], target: "P")

    init(letters: [String], target: String) {
        clouds = zip(letters, Self.homes).map { CloudItem(letter: $0, home: $1) }
        self.target = target
    }

    static func random(avoiding previous: String) -> Round {
        let letters = Array(LetterSound.names.keys.shuffled().prefix(5))
        let target = letters.filter { $0 != previous }.randomElement() ?? letters[0]
        return Round(letters: letters, target: target)
    }
}

private enum Layout {
    static let size = CGSize(width: 906, height: 682)
    /// Where a dragged cloud counts as dropped into the truck (design coordinates, before centring).
    static let truckDrop = CGRect(x: 380, y: 420, width: 320, height: 220)
    static let bedCenter = CGPoint(x: 545, y: 486)
}

// MARK: - Sound

/// Shared with SoundSafariView.
@MainActor
final class LetterSound: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = LetterSound()
    private var finished: CheckedContinuation<Void, Never>?
    private var currentUtterance: ObjectIdentifier?   // so a late "cancelled" for an old line can't end the new one

    /// Letter names spelled the way the voice should say them ("Y" → "why", "P" → "pee").
    /// Spelled out because a bare letter is sometimes read as a word ("A" → "uh").
    nonisolated static let names: [String: String] = [
        "A": "ay", "B": "bee", "C": "see", "D": "dee", "E": "ee", "F": "eff", "G": "jee", "H": "aitch",
        "I": "eye", "J": "jay", "K": "kay", "L": "el", "M": "em", "N": "en", "O": "oh", "P": "pee",
        "Q": "cue", "R": "are", "S": "ess", "T": "tee", "U": "you", "V": "vee", "W": "double you",
        "X": "ex", "Y": "why", "Z": "zee",
    ]

    private let synthesizer = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?

    private override init() {
        super.init()
        synthesizer.delegate = self
        // Play even with the silent switch on: sound is the core of the game.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    func play(_ letter: String) {
        synthesizer.stopSpeaking(at: .immediate)
        player?.stop()

        // shortcut: system voice says the letter name; ship recorded sound_<LETTER> files for a consistent voice.
        if let url = ["m4a", "mp3", "wav"].lazy.compactMap({ Bundle.main.url(forResource: "sound_\(letter)", withExtension: $0) }).first,
           let recorded = try? AVAudioPlayer(contentsOf: url) {
            player = recorded
            recorded.play()
            return
        }
        say(Self.names[letter] ?? letter)
    }

    /// Speaks free text in the app's friendly voice (stops anything already playing).
    func say(_ text: String) {
        stop()
        // Another screen may have switched the session to recording; take it back for playback.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = 0.4
        utterance.pitchMultiplier = 1.15
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        currentUtterance = ObjectIdentifier(utterance)
        synthesizer.speak(utterance)
    }

    /// Says `text` and returns when the voice has finished (or was stopped).
    func speak(_ text: String) async {
        say(text)
        await withCheckedContinuation { finished = $0 }
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        player?.stop()
        resumeWaiter()
    }

    private func resumeWaiter() {
        finished?.resume()
        finished = nil
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in if self.currentUtterance == id { self.resumeWaiter() } }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in if self.currentUtterance == id { self.resumeWaiter() } }
    }
}

// MARK: - Palette

private enum Palette {
    static let skyTop = Color(hex: 0xE8E1FD)
    static let skyBottom = Color(hex: 0xF1EAF4)
    static let hillFar = Color(hex: 0xE4DAF7)
    static let hillNear = Color(hex: 0xDACDF3)
    static let groundTop = Color(hex: 0xFBE4B2)
    static let groundBottom = Color(hex: 0xFDF1DC)
    static let bush = Color(hex: 0xAC8BDA)
    static let lilac = Color(hex: 0xC5AEEF)
    static let lilacLine = Color(hex: 0xD8CBF4)
    static let purple = Color(hex: 0x7B55C7)
    static let ink = Color(hex: 0x3F2A66)
    static let letter = Color(hex: 0x4A2D7A)
    static let cloudLine = Color(hex: 0xC9B4EE)
    static let cloudCream = Color(hex: 0xF7E7C4)
    static let cloudWhite = Color(hex: 0xFFFDF8)
    static let wrong = Color(hex: 0xE5577C)
    static let leaf = Color(hex: 0x8EC78A)
    static let catYellow = Color(hex: 0xF2B83E)
    static let catShade = Color(hex: 0xE3A02C)
    static let catPink = Color(hex: 0xE5577C)
    static let catInk = Color(hex: 0x161616)
}

private extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

/// Wraps a fixed path drawn in its view's own coordinates.
private struct Drawn: Shape {
    let path: Path
    func path(in rect: CGRect) -> Path { path }
}

private func shape(_ build: (inout Path) -> Void) -> Drawn {
    var p = Path()
    build(&p)
    return Drawn(path: p)
}

// MARK: - Scenery

private struct Scenery: View {
    let width: CGFloat
    let dx: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Palette.skyTop, Palette.skyBottom], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.62))

            bunting

            Hills(base: 452, amplitude: 38, period: 330, phase: 40 + dx).fill(Palette.hillFar)
            Hills(base: 528, amplitude: 42, period: 430, phase: 160 + dx).fill(Palette.hillNear)

            shape { p in
                p.move(to: CGPoint(x: 0, y: 552))
                p.addQuadCurve(to: CGPoint(x: width, y: 540), control: CGPoint(x: width / 2, y: 528))
                p.addLine(to: CGPoint(x: width, y: 682))
                p.addLine(to: CGPoint(x: 0, y: 682))
                p.closeSubpath()
            }
            .fill(LinearGradient(colors: [Palette.groundTop, Palette.groundBottom], startPoint: .top, endPoint: .bottom))

            // Bushes: left one hugs the left edge, right one sits behind the cat.
            bush([CGPoint(x: 36, y: 618), CGPoint(x: 100, y: 646)], radii: [58, 44])
            bush([CGPoint(x: 815 + 2 * dx, y: 628), CGPoint(x: 880 + 2 * dx, y: 610)], radii: [50, 54])

            Sprout().position(x: 194 + dx, y: 606)
            Sprout().position(x: 692 + dx, y: 611)
        }
        .frame(width: width, height: 682)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var bunting: some View {
        ZStack(alignment: .topLeading) {
            shape { p in
                p.move(to: CGPoint(x: 0, y: 20))
                p.addQuadCurve(to: CGPoint(x: 325 + dx, y: 12), control: CGPoint(x: 160 + dx, y: 66))
                p.move(to: CGPoint(x: 548 + dx, y: 8))
                p.addQuadCurve(to: CGPoint(x: width, y: 40), control: CGPoint(x: 720 + dx, y: 78))
            }
            .stroke(Palette.lilac, lineWidth: 2)

            Pennant().position(x: 108 + dx, y: 66)
            Pennant().position(x: 790 + dx, y: 82)
            Sparkle(size: 14).position(x: 157 + dx, y: 44)
            Sparkle(size: 14).position(x: 721 + dx, y: 57)
            Sparkle(size: 13).position(x: 841 + dx, y: 112)
        }
    }

    private func bush(_ centers: [CGPoint], radii: [CGFloat]) -> some View {
        shape { p in
            for (c, r) in zip(centers, radii) {
                p.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            }
        }
        .fill(Palette.bush)
    }
}

private struct Hills: Shape {
    let base: CGFloat
    let amplitude: CGFloat
    let period: CGFloat
    let phase: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: rect.maxY))
        var x: CGFloat = 0
        while x <= rect.maxX + 8 {
            // Rounded tops, wider valleys: squash the sine's lower half.
            let s = sin((x + phase) / period * 2 * .pi)
            let y = base - amplitude * (s > 0 ? s : s * 0.35)
            p.addLine(to: CGPoint(x: x, y: y))
            x += 8
        }
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

private struct Pennant: View {
    var body: some View {
        shape { p in
            p.move(to: CGPoint(x: 0, y: 0))
            p.addLine(to: CGPoint(x: 20, y: 0))
            p.addLine(to: CGPoint(x: 10, y: 20))
            p.closeSubpath()
        }
        .fill(Palette.lilac)
        .frame(width: 20, height: 20)
    }
}

private struct Sparkle: View {
    let size: CGFloat
    @State private var twinkle = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        shape { p in
            let c = size / 2, t = size * 0.12
            p.move(to: CGPoint(x: c, y: 0))
            p.addQuadCurve(to: CGPoint(x: size, y: c), control: CGPoint(x: c + t, y: c - t))
            p.addQuadCurve(to: CGPoint(x: c, y: size), control: CGPoint(x: c + t, y: c + t))
            p.addQuadCurve(to: CGPoint(x: 0, y: c), control: CGPoint(x: c - t, y: c + t))
            p.addQuadCurve(to: CGPoint(x: c, y: 0), control: CGPoint(x: c - t, y: c - t))
        }
        .fill(Palette.lilac)
        .frame(width: size, height: size)
        .scaleEffect(twinkle ? 0.7 : 1)
        .opacity(twinkle ? 0.6 : 1)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true).delay(Double(size) * 0.1)) {
                twinkle = true
            }
        }
    }
}

private struct Sprout: View {
    var body: some View {
        ZStack {
            Ellipse().frame(width: 9, height: 17).rotationEffect(.degrees(-28)).offset(x: -5)
            Ellipse().frame(width: 9, height: 17).rotationEffect(.degrees(28)).offset(x: 5)
        }
        .foregroundStyle(Palette.leaf)
        .frame(width: 22, height: 20)
    }
}

// MARK: - Cloud

private struct CloudShape: Shape {
    func path(in rect: CGRect) -> Path {
        // Lobes laid out in a 156 x 96 box, scaled to rect.
        let sx = rect.width / 156, sy = rect.height / 96
        var p = Path()
        let lobes: [(CGFloat, CGFloat, CGFloat)] = [(36, 54, 22), (66, 38, 27), (94, 32, 29), (124, 50, 24)]
        for (x, y, r) in lobes {
            p.addEllipse(in: CGRect(x: (x - r) * sx, y: (y - r) * sy, width: 2 * r * sx, height: 2 * r * sy))
        }
        p.addRoundedRect(in: CGRect(x: 12 * sx, y: 46 * sy, width: 132 * sx, height: 42 * sy),
                         cornerSize: CGSize(width: 21 * sx, height: 21 * sy))
        return p
    }
}

private struct CloudBubble: View {
    let letter: String
    let wrong: Bool
    let floating: Bool
    let phase: Int
    let shake: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let line = wrong ? Palette.wrong : Palette.cloudLine
        ZStack {
            CloudShape().offset(y: 5).stroke(line, lineWidth: 5)
            CloudShape().stroke(line, lineWidth: 5)
            CloudShape().offset(y: 5).fill(Palette.cloudCream)
            CloudShape().fill(Palette.cloudWhite)
            Text(letter)
                .font(.system(size: 46, weight: .bold))
                .foregroundStyle(wrong ? Palette.wrong : Palette.letter)
                .offset(y: 6)
        }
        .frame(width: 156, height: 96)
        .contentShape(CloudShape())
        .phaseAnimator(floating && !reduceMotion ? [0.0, -7.0] : [0.0]) { view, y in
            view.offset(y: y)
        } animation: { _ in .easeInOut(duration: 1.5 + Double(phase) * 0.18) }
        .keyframeAnimator(initialValue: CGFloat(0), trigger: shake) { view, x in
            view.offset(x: x)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(-14, duration: 0.07)
                LinearKeyframe(12, duration: 0.09)
                LinearKeyframe(-9, duration: 0.08)
                LinearKeyframe(6, duration: 0.08)
                SpringKeyframe(0, duration: 0.2)
            }
        }
    }
}

// MARK: - Truck (drawn in a 420 x 200 box, cab facing left)

private struct Truck: View {
    let cargo: String?
    let bump: Int
    let driving: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let outline = Color(hex: 0xE6A23A)

    var body: some View {
        ZStack(alignment: .topLeading) {
            Ellipse()
                .fill(Color(hex: 0xE6D2B2).opacity(0.75))
                .frame(width: 440, height: 22)
                .offset(x: -10, y: 176)

            if driving && !reduceMotion {
                speedLines
                // Fake motion blur: fading copies trailing behind (truck drives left, so trails go right).
                truckArt.opacity(0.14).offset(x: 46).blur(radius: 3)
                truckArt.opacity(0.28).offset(x: 22).blur(radius: 1.5)
            }

            truckArt
                .blur(radius: driving && !reduceMotion ? 0.8 : 0)

            ExhaustSmoke(driving: driving)
                .offset(x: 412, y: 40)
        }
        .frame(width: 420, height: 200, alignment: .topLeading)
        // Whole truck moves as one rigid piece: engine idle shake and the bounce when a letter lands.
        .phaseAnimator(reduceMotion ? [0.0] : [0.0, driving ? -2.5 : -1.2]) { view, y in
            view.offset(y: y)
        } animation: { _ in .easeInOut(duration: driving ? 0.09 : 0.22) }
        .keyframeAnimator(initialValue: CGFloat(0), trigger: bump) { view, y in
            view.offset(y: y)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(-12, duration: 0.14)
                CubicKeyframe(3, duration: 0.14)
                SpringKeyframe(0, duration: 0.35)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(cargo.map { "Truck carrying the letter \($0)" } ?? "Truck")
    }

    private var truckArt: some View {
        ZStack(alignment: .topLeading) {
            // Chassis first, tucked under the body so cab, box and wheels read as one vehicle.
            shape { p in p.addRoundedRect(in: CGRect(x: 6, y: 136, width: 410, height: 26), cornerSize: CGSize(width: 9, height: 9)) }
                .fill(Color(hex: 0x5D3E8E))
            shape { p in p.addRoundedRect(in: CGRect(x: 414, y: 140, width: 14, height: 7), cornerSize: CGSize(width: 3, height: 3)) }
                .fill(Color(hex: 0x8C8496))   // exhaust pipe
            cargoBox
            cab
            Wheel(driving: driving).position(x: 82, y: 160)
            Wheel(driving: driving).position(x: 339, y: 160)
        }
        .frame(width: 420, height: 200, alignment: .topLeading)
    }

    private var speedLines: some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<4, id: \.self) { i in
                Capsule()
                    .fill(.white.opacity(0.7))
                    .frame(width: 70 + CGFloat(i % 2) * 40, height: 4)
                    .offset(x: 440 + CGFloat(i) * 14, y: 40 + CGFloat(i) * 30)
            }
        }
        .allowsHitTesting(false)
    }

    private var cargoBox: some View {
        ZStack(alignment: .topLeading) {
            shape { p in
                p.move(to: CGPoint(x: 160, y: 22))
                p.addLine(to: CGPoint(x: 410, y: 22))
                p.addLine(to: CGPoint(x: 404, y: 142))
                p.addQuadCurve(to: CGPoint(x: 394, y: 152), control: CGPoint(x: 403, y: 152))
                p.addLine(to: CGPoint(x: 160, y: 152))
                p.closeSubpath()
            }
            .fill(LinearGradient(colors: [Color(hex: 0xB383E3), Color(hex: 0x8E4FC7)], startPoint: .top, endPoint: .bottom))

            // Letter riding in the bed, half hidden by the lid.
            if let cargo {
                Text(cargo)
                    .font(.system(size: 44, weight: .heavy))
                    .foregroundStyle(Palette.letter)
                    .shadow(color: .white.opacity(0.6), radius: 0, y: -1)
                    .position(x: 288, y: 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            shape { p in
                p.move(to: CGPoint(x: 172, y: 28))
                p.addLine(to: CGPoint(x: 402, y: 28))
                p.addLine(to: CGPoint(x: 394, y: 42))
                p.addLine(to: CGPoint(x: 180, y: 42))
                p.closeSubpath()
            }
            .fill(Color(hex: 0x4B2672))

            shape { p in p.addRoundedRect(in: CGRect(x: 158, y: 10, width: 258, height: 18), cornerSize: CGSize(width: 9, height: 9)) }
                .fill(Color(hex: 0xC8A2EF))
            shape { p in p.addRoundedRect(in: CGRect(x: 158, y: 10, width: 258, height: 18), cornerSize: CGSize(width: 9, height: 9)) }
                .stroke(Color(hex: 0xA574DB), lineWidth: 2)

            shape { p in p.addRoundedRect(in: CGRect(x: 176, y: 56, width: 190, height: 6), cornerSize: CGSize(width: 3, height: 3)) }
                .fill(.white.opacity(0.25))
        }
    }

    private var cab: some View {
        ZStack(alignment: .topLeading) {
            let body = shape { p in
                p.move(to: CGPoint(x: 52, y: 8))
                p.addLine(to: CGPoint(x: 152, y: 8))
                p.addQuadCurve(to: CGPoint(x: 162, y: 18), control: CGPoint(x: 162, y: 8))
                p.addLine(to: CGPoint(x: 162, y: 150))
                p.addLine(to: CGPoint(x: 14, y: 150))
                p.addQuadCurve(to: CGPoint(x: 4, y: 140), control: CGPoint(x: 4, y: 150))
                p.addLine(to: CGPoint(x: 4, y: 82))
                p.addLine(to: CGPoint(x: 40, y: 16))
                p.addQuadCurve(to: CGPoint(x: 52, y: 8), control: CGPoint(x: 44, y: 8))
                p.closeSubpath()
            }
            body.fill(LinearGradient(colors: [Color(hex: 0xF9D672), Color(hex: 0xF2B640)], startPoint: .top, endPoint: .bottom))
            body.stroke(outline, style: StrokeStyle(lineWidth: 4, lineJoin: .round))

            let window = shape { p in
                p.move(to: CGPoint(x: 60, y: 27))
                p.addLine(to: CGPoint(x: 143, y: 27))
                p.addLine(to: CGPoint(x: 143, y: 96))
                p.addLine(to: CGPoint(x: 31, y: 96))
                p.addLine(to: CGPoint(x: 31, y: 78))
                p.closeSubpath()
            }
            window.fill(LinearGradient(colors: [Color(hex: 0xC4EAFB), Color(hex: 0x86CAF0)], startPoint: .topLeading, endPoint: .bottomTrailing))
            window.stroke(outline, style: StrokeStyle(lineWidth: 4, lineJoin: .round))
            shape { p in
                p.move(to: CGPoint(x: 78, y: 30)); p.addLine(to: CGPoint(x: 96, y: 30))
                p.addLine(to: CGPoint(x: 58, y: 93)); p.addLine(to: CGPoint(x: 40, y: 93)); p.closeSubpath()
                p.move(to: CGPoint(x: 104, y: 30)); p.addLine(to: CGPoint(x: 112, y: 30))
                p.addLine(to: CGPoint(x: 74, y: 93)); p.addLine(to: CGPoint(x: 66, y: 93)); p.closeSubpath()
            }
            .fill(.white.opacity(0.45))

            Ellipse()
                .fill(Color(hex: 0xF0B246))
                .overlay(Ellipse().stroke(Color(hex: 0xDE9A30), lineWidth: 2))
                .frame(width: 18, height: 26)
                .position(x: 23, y: 93)
            Capsule()
                .fill(Color(hex: 0x9C68D6))
                .frame(width: 22, height: 6)
                .position(x: 131, y: 107)
        }
    }
}

private struct Wheel: View {
    let driving: Bool

    var body: some View {
        // Bolts make the spin visible; driving left means counter-clockwise.
        TimelineView(.animation(paused: !driving)) { context in
            let angle = driving ? -context.date.timeIntervalSinceReferenceDate * 900 : 0
            ZStack {
                Circle().fill(Color(hex: 0x3D2850)).frame(width: 74, height: 74)
                Circle().fill(Color(hex: 0xFFF8EE)).frame(width: 42, height: 42)
                Circle().fill(Color(hex: 0xB6A3D8)).frame(width: 22, height: 22)
                ForEach(0..<4, id: \.self) { i in
                    Circle().fill(Color(hex: 0x7E6AA6)).frame(width: 5, height: 5)
                        .offset(y: -15)
                        .rotationEffect(.degrees(Double(i) * 90))
                }
                Capsule().fill(Color(hex: 0x5A4472)).frame(width: 6, height: 14).offset(y: -29)
            }
            .rotationEffect(.degrees(angle.truncatingRemainder(dividingBy: 360)))
        }
        .frame(width: 74, height: 74)
    }
}

/// Puffs drifting back from the exhaust: a lazy trickle at idle, a thick stream while driving.
private struct ExhaustSmoke: View {
    let driving: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            Canvas { ctx, _ in
                let t = context.date.timeIntervalSinceReferenceDate
                let count = driving ? 12 : 4
                let life = driving ? 0.7 : 1.8
                let drift: CGFloat = driving ? 190 : 50
                for k in 0..<count {
                    let age = CGFloat((t / life + Double(k) / Double(count)).truncatingRemainder(dividingBy: 1))
                    let wobble = sin((t + Double(k)) * 3) * 4
                    let r = 5 + age * (driving ? 20 : 14)
                    let x = 12 + age * drift
                    let y = 104 - age * (driving ? 26 : 44) + CGFloat(wobble) * age
                    let alpha = (1 - age) * (driving ? 0.75 : 0.55)
                    ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                             with: .color(Color(hex: 0xD9D2E6).opacity(alpha)))
                }
            }
        }
        .frame(width: 240, height: 130)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Cat mascot (drawn in a 146 x 272 box)

private struct CatJump {
    var y: CGFloat = 0
    var squash: CGFloat = 1
    var lean: Double = 0
}

/// Shared with SoundSafariView.
struct CatMascot: View {
    let happy: Int
    let sad: Int

    init(happy: Int, sad: Int) {
        self.happy = happy
        self.sad = sad
    }
    @State private var blink = false
    @State private var twitch = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    nonisolated private static let box = CGSize(width: 146, height: 272)
    nonisolated private static func anchor(_ x: CGFloat, _ y: CGFloat) -> UnitPoint { UnitPoint(x: x / box.width, y: y / box.height) }

    var body: some View {
        ZStack {
            tail
            legsAndBody
            hipArm
            wavingArm
            head
        }
        .frame(width: Self.box.width, height: Self.box.height)
        .keyframeAnimator(initialValue: CatJump(), trigger: happy) { view, v in
            view
                .scaleEffect(x: 2 - v.squash, y: v.squash, anchor: .bottom)
                .rotationEffect(.degrees(v.lean), anchor: .bottom)
                .offset(y: v.y)
        } keyframes: { _ in
            KeyframeTrack(\.squash) {
                CubicKeyframe(0.9, duration: 0.12)
                CubicKeyframe(1.06, duration: 0.14)
                CubicKeyframe(1, duration: 0.2)
                CubicKeyframe(0.94, duration: 0.1)
                SpringKeyframe(1, duration: 0.3)
            }
            KeyframeTrack(\.y) {
                LinearKeyframe(0, duration: 0.12)
                CubicKeyframe(-38, duration: 0.2)
                CubicKeyframe(0, duration: 0.2)
                CubicKeyframe(-16, duration: 0.16)
                CubicKeyframe(0, duration: 0.16)
            }
            KeyframeTrack(\.lean) {
                LinearKeyframe(0, duration: 0.12)
                CubicKeyframe(-5, duration: 0.2)
                CubicKeyframe(4, duration: 0.3)
                SpringKeyframe(0, duration: 0.3)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Your cat friend")
        .task {
            guard !reduceMotion else { return }
            var tick = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2.8))
                withAnimation(.easeInOut(duration: 0.07)) { blink = true }
                try? await Task.sleep(for: .seconds(0.12))
                withAnimation(.easeInOut(duration: 0.09)) { blink = false }
                tick += 1
                if tick.isMultiple(of: 2) {
                    withAnimation(.spring(response: 0.18, dampingFraction: 0.35)) { twitch = true }
                    try? await Task.sleep(for: .seconds(0.2))
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { twitch = false }
                }
            }
        }
    }

    // Body parts

    private var tail: some View {
        shape { p in
            p.move(to: CGPoint(x: 98, y: 226))
            p.addQuadCurve(to: CGPoint(x: 150, y: 206), control: CGPoint(x: 130, y: 250))
        }
        .stroke(Palette.catYellow, style: StrokeStyle(lineWidth: 10, lineCap: .round))
        .phaseAnimator(reduceMotion ? [0.0] : [0.0, 8.0]) { view, angle in
            view.rotationEffect(.degrees(angle), anchor: Self.anchor(98, 226))
        } animation: { _ in .easeInOut(duration: 1.3) }
    }

    private var legsAndBody: some View {
        shape { p in
            p.addRoundedRect(in: CGRect(x: 72, y: 100, width: 30, height: 128), cornerSize: CGSize(width: 14, height: 14))
            p.addRoundedRect(in: CGRect(x: 73, y: 200, width: 14, height: 60), cornerSize: CGSize(width: 7, height: 7))
            p.addRoundedRect(in: CGRect(x: 88, y: 200, width: 14, height: 60), cornerSize: CGSize(width: 7, height: 7))
            p.addRoundedRect(in: CGRect(x: 52, y: 252, width: 36, height: 13), cornerSize: CGSize(width: 6.5, height: 6.5))
            p.addRoundedRect(in: CGRect(x: 88, y: 252, width: 36, height: 13), cornerSize: CGSize(width: 6.5, height: 6.5))
        }
        .fill(Palette.catYellow)
        .phaseAnimator(reduceMotion ? [1.0] : [1.0, 1.015]) { view, s in
            view.scaleEffect(x: 1, y: s, anchor: .bottom)   // breathing
        } animation: { _ in .easeInOut(duration: 1.6) }
    }

    private var hipArm: some View {
        ZStack {
            shape { p in
                p.move(to: CGPoint(x: 98, y: 128))
                p.addQuadCurve(to: CGPoint(x: 126, y: 158), control: CGPoint(x: 124, y: 130))
                p.addQuadCurve(to: CGPoint(x: 103, y: 190), control: CGPoint(x: 128, y: 182))
            }
            .stroke(Palette.catYellow, style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
            shape { p in
                p.addEllipse(in: CGRect(x: 94, y: 184, width: 13, height: 13))
                p.addEllipse(in: CGRect(x: 92, y: 182, width: 7, height: 7))
                p.addEllipse(in: CGRect(x: 91, y: 188, width: 7, height: 7))
            }
            .fill(Palette.catYellow)
            shape { p in
                p.addArc(center: CGPoint(x: 95.5, y: 185.5), radius: 3.5, startAngle: .degrees(120), endAngle: .degrees(330), clockwise: false)
                p.move(to: CGPoint(x: 92, y: 192))
                p.addArc(center: CGPoint(x: 94.5, y: 191.5), radius: 3.5, startAngle: .degrees(120), endAngle: .degrees(330), clockwise: false)
            }
            .stroke(Palette.catInk, lineWidth: 0.9)
        }
    }

    private var wavingArm: some View {
        ZStack {
            shape { p in
                p.move(to: CGPoint(x: 80, y: 128))
                p.addQuadCurve(to: CGPoint(x: 48, y: 158), control: CGPoint(x: 60, y: 154))
                p.addQuadCurve(to: CGPoint(x: 29, y: 120), control: CGPoint(x: 33, y: 152))
            }
            .stroke(Palette.catYellow, style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
            shape { p in
                p.addEllipse(in: CGRect(x: 20, y: 106, width: 18, height: 17))
                p.addEllipse(in: CGRect(x: 17, y: 103, width: 8, height: 8))
                p.addEllipse(in: CGRect(x: 24, y: 99, width: 8, height: 8))
                p.addEllipse(in: CGRect(x: 31, y: 102, width: 8, height: 8))
            }
            .fill(Palette.catYellow)
        }
        .phaseAnimator(reduceMotion ? [0.0] : [-6.0, 16.0]) { view, angle in
            view.rotationEffect(.degrees(angle), anchor: Self.anchor(80, 128))
        } animation: { _ in .easeInOut(duration: 0.42) }
    }

    private var head: some View {
        ZStack {
            ear(outer: [CGPoint(x: 54, y: 64), CGPoint(x: 60, y: 13), CGPoint(x: 86, y: 58)],
                inner: [CGPoint(x: 61, y: 58), CGPoint(x: 63, y: 24), CGPoint(x: 80, y: 56)])
                .rotationEffect(.degrees(twitch ? -8 : 0), anchor: Self.anchor(70, 60))
            ear(outer: [CGPoint(x: 100, y: 58), CGPoint(x: 136, y: 17), CGPoint(x: 124, y: 66)],
                inner: [CGPoint(x: 106, y: 57), CGPoint(x: 131, y: 26), CGPoint(x: 120, y: 61)])
                .rotationEffect(.degrees(twitch ? 12 : 0), anchor: Self.anchor(112, 62))

            shape { p in
                p.move(to: CGPoint(x: 24, y: 78))
                p.addQuadCurve(to: CGPoint(x: 62, y: 56), control: CGPoint(x: 40, y: 60))
                p.addQuadCurve(to: CGPoint(x: 110, y: 55), control: CGPoint(x: 86, y: 50))
                p.addQuadCurve(to: CGPoint(x: 146, y: 74), control: CGPoint(x: 136, y: 57))
                p.addQuadCurve(to: CGPoint(x: 88, y: 110), control: CGPoint(x: 140, y: 110))
                p.addQuadCurve(to: CGPoint(x: 24, y: 78), control: CGPoint(x: 40, y: 108))
                p.closeSubpath()
            }
            .fill(Palette.catYellow)
            shape { p in
                p.move(to: CGPoint(x: 84, y: 53))
                p.addLine(to: CGPoint(x: 97, y: 53))
                p.addLine(to: CGPoint(x: 90, y: 65))
                p.closeSubpath()
            }
            .fill(Palette.catShade)

            // Eyes (blink squashes them toward their centre line).
            ZStack {
                ForEach([CGPoint(x: 82, y: 71), CGPoint(x: 102, y: 72)], id: \.x) { c in
                    Circle().fill(.white).frame(width: 11, height: 11)
                        .overlay(Circle().stroke(Palette.catInk, lineWidth: 1.2))
                        .overlay(Circle().fill(Palette.catInk).frame(width: 5.5, height: 5.5).offset(x: 0.6, y: 0.4))
                        .position(c)
                }
            }
            .frame(width: Self.box.width, height: Self.box.height)
            .scaleEffect(x: 1, y: blink ? 0.1 : 1, anchor: Self.anchor(92, 71.5))

            shape { p in
                p.move(to: CGPoint(x: 77, y: 84))
                p.addLine(to: CGPoint(x: 103, y: 84))
                p.addLine(to: CGPoint(x: 90, y: 97))
                p.closeSubpath()
            }
            .fill(Palette.catInk)
            shape { p in
                p.move(to: CGPoint(x: 77, y: 84))
                p.addLine(to: CGPoint(x: 103, y: 84))
                p.addLine(to: CGPoint(x: 90, y: 97))
                p.closeSubpath()
            }
            .stroke(Palette.catInk, style: StrokeStyle(lineWidth: 3, lineJoin: .round))

            shape { p in
                p.move(to: CGPoint(x: 68, y: 79))
                p.addQuadCurve(to: CGPoint(x: 113, y: 82), control: CGPoint(x: 90, y: 112))
                p.move(to: CGPoint(x: 90, y: 97))
                p.addLine(to: CGPoint(x: 90, y: 101))
            }
            .stroke(Palette.catInk, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        }
        .frame(width: Self.box.width, height: Self.box.height)
        .keyframeAnimator(initialValue: 0.0, trigger: sad) { view, angle in
            view.rotationEffect(.degrees(angle), anchor: Self.anchor(88, 108))
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(-10, duration: 0.12)
                CubicKeyframe(9, duration: 0.16)
                CubicKeyframe(-7, duration: 0.15)
                CubicKeyframe(5, duration: 0.14)
                SpringKeyframe(0, duration: 0.3)
            }
        }
        .keyframeAnimator(initialValue: 0.0, trigger: happy) { view, angle in
            view.rotationEffect(.degrees(angle), anchor: Self.anchor(88, 108))
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(0, duration: 0.3)
                CubicKeyframe(8, duration: 0.18)
                CubicKeyframe(-6, duration: 0.2)
                SpringKeyframe(0, duration: 0.3)
            }
        }
    }

    private func ear(outer: [CGPoint], inner: [CGPoint]) -> some View {
        ZStack {
            shape { p in p.addLines(outer); p.closeSubpath() }
                .fill(Palette.catYellow)
            shape { p in p.addLines(outer); p.closeSubpath() }
                .stroke(Palette.catYellow, style: StrokeStyle(lineWidth: 4, lineJoin: .round))
            shape { p in p.addLines(inner); p.closeSubpath() }
                .fill(Palette.catPink)
        }
        .frame(width: Self.box.width, height: Self.box.height)
    }
}

// MARK: - Shared bits

private struct SquishButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.2, dampingFraction: 0.55), value: configuration.isPressed)
    }
}

private struct ConfettiBurst: View {
    @State private var fly = false
    private static let colors: [Color] = [0xF2B83E, 0x7B55C7, 0xE5577C, 0x86CAF0, 0x8EC78A, 0xC8A2EF].map { Color(hex: $0) }

    var body: some View {
        ZStack {
            ForEach(0..<18, id: \.self) { k in
                let angle = Double(k) / 18 * 2 * .pi
                let dx = cos(angle) * (110 + Double(k % 3) * 35)
                let dy = sin(angle) * (70 + Double(k % 4) * 25) - 70
                RoundedRectangle(cornerRadius: 3)
                    .fill(Self.colors[k % Self.colors.count])
                    .frame(width: 10, height: 15)
                    .rotationEffect(.degrees(fly ? 600 : 0))
                    .offset(x: fly ? dx : 0, y: fly ? dy : 0)
                    .opacity(fly ? 0 : 1)
                    .animation(.timingCurve(0.2, 0.7, 0.4, 1, duration: 1.4).delay(Double(k % 4) * 0.04), value: fly)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { fly = true }
    }
}

// MARK: - Preview

#Preview(traits: .landscapeLeft) {
    LetterCatchView()
}

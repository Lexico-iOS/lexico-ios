//
//  LevelMapView.swift
//  Lexico
//
//  Candy-style, horizontally scrolling level map for iPad (landscape).
//  Requires iOS 18+ (ScrollPosition). Add the buddy artwork to Assets as "LexicoAvatar".
//

import SwiftUI

// MARK: - Screen

struct LevelMapView: View {
    @State private var current = 1                 // index of the playable level
    @State private var stars: [Int: Int] = [0: 3]   // level index -> stars earned
    @State private var sheetOpen = false
    @State private var storyOpen = false
    @State private var hop = 0                      // bumps on every completion: drives jump, confetti, haptic
    @State private var justDone: Int?
    @State private var bubble: String?
    @State private var bubbleTask: Task<Void, Never>?
    @State private var scroll = ScrollPosition()

    private let streak = 6
    private let baseStars = 337

    private var lastIndex: Int { Map.levels.count - 1 }
    private var focusIndex: Int { min(current, lastIndex) }

    var body: some View 
    
        ZStack {
            GeometryReader { geo in
                let scale = geo.size.height / Map.size.height
                ScrollView(.horizontal, showsIndicators: false) {
                    mapContent
                        .frame(width: Map.size.width, height: Map.size.height)
                        .scaleEffect(scale, anchor: .topLeading)
                        .frame(width: Map.size.width * scale, height: geo.size.height, alignment: .topLeading)
                }
                .scrollPosition($scroll)
                .scrollBounceBehavior(.basedOnSize)
                .onAppear { centreOnCurrent(in: geo.size) }
                // Rotation / Split View changes the scale, so re-centre on the current level.
                .onChange(of: geo.size) { _, size in centreOnCurrent(in: size) }
                .onChange(of: current) { _, _ in
                    withAnimation(.easeInOut(duration: 1.1)) { centreOnCurrent(in: geo.size) }
                }
            }
            .ignoresSafeArea()

            VStack {
                hud
                Spacer()
            }

            if sheetOpen, current <= lastIndex {
                Color(hex: 0x283223).opacity(0.28)
                    .ignoresSafeArea()
                    .onTapGesture(perform: closeSheet)
                    .accessibilityLabel("Close level card")
                    .accessibilityAddTraits(.isButton)
                    .transition(.opacity)

                LevelCard(level: Map.levels[current], onPlay: play, onClose: closeSheet)
                    .padding(.bottom, 40)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .background(Color(hex: 0xE7F2DC))
        .sensoryFeedback(.success, trigger: hop)
        .sensoryFeedback(.selection, trigger: sheetOpen)
        .fullScreenCover(isPresented: $storyOpen) {
            LetterStoryView(letter: Map.levels[focusIndex].label,
                            onFinish: { mistakes in
                                storyOpen = false
                                completeCurrent(earned: mistakes == 0 ? 3 : mistakes <= 2 ? 2 : 1)
                            },
                            onClose: { storyOpen = false })
        }
    }

    // MARK: Map (drawn in fixed 2900 x 820 map units)

    private var mapContent: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(stops: Palette.zoneStops(
                [0xE5F1D8, 0xE9F4DE, 0xF9E8DE, 0xF8E3D8, 0xEFE7F9, 0xECE2F8]),
                startPoint: .leading, endPoint: .trailing)
            LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0)],
                           startPoint: .top, endPoint: .center)

            ForEach(Array(Map.clouds.enumerated()), id: \.offset) { i, c in
                CloudView(delay: Double(i) * 1.7)
                    .scaleEffect(c.scale)
                    .position(x: c.x + 59, y: c.y + 20)
            }

            Hill(base: 745, amp: 34, step: 520, startsUp: true)
                .fill(LinearGradient(stops: Palette.zoneStops([0xF2F8EC, 0xF2F8EC, 0xFCF2EC, 0xFCF2EC, 0xF5F1FB, 0xF5F1FB]),
                                     startPoint: .leading, endPoint: .trailing))
                .opacity(0.75)

            road

            ForEach(Map.levels) { level in
                LevelNode(level: level,
                          state: state(of: level.id),
                          popStars: justDone == level.id,
                          action: openSheet)
            }

            Buddy(hop: hop, bubble: bubble)
                .position(x: max(16, Map.levels[focusIndex].x - 175) + 50, y: 622 + 99.5)

            // Front hill hides the buddy's cropped legs.
            Hill(base: 792, amp: 16, step: 380, startsUp: false)
                .fill(LinearGradient(stops: Palette.zoneStops([0xF1F7EA, 0xF1F7EA, 0xFDF1EA, 0xFDF1EA, 0xF4EFFB, 0xF4EFFB]),
                                     startPoint: .leading, endPoint: .trailing))
                .allowsHitTesting(false)
        }
    }

    private var road: some View {
        let done = Map.roadFractions[focusIndex]
        let round = { (w: CGFloat) in StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round) }
        return ZStack {
            RoadShape().stroke(Color(hex: 0x466E32).opacity(0.18), style: round(50)).offset(y: 9)
            RoadShape().stroke(Color(hex: 0x9CC488), style: round(46))
            RoadShape().stroke(Color(hex: 0xC8E2B6), style: round(34))
            RoadShape().trim(from: 0, to: done).stroke(Color(hex: 0x5E9E48), style: round(46))
            RoadShape().trim(from: 0, to: done).stroke(Color(hex: 0x8BCB6B), style: round(34))
            RoadShape().trim(from: 0, to: done).stroke(.white.opacity(0.35), style: round(8)).offset(y: -8)
            RoadShape().stroke(.white, style: StrokeStyle(lineWidth: 5, lineCap: .round, dash: [1, 15]))
        }
        .allowsHitTesting(false)
    }

    // MARK: HUD

    private var hud: some View {
        let unitIdx = Map.unitIndex(of: focusIndex)
        let unit = Map.units[unitIdx]
        let unitDone = max(0, min(current, unit.range.upperBound + 1) - unit.range.lowerBound)
        let total = baseStars + stars.values.reduce(0, +)

        return HStack(alignment: .top) {
            UnitCard(number: unitIdx + 1, name: unit.name, done: unitDone, total: unit.range.count)
            Spacer()
            HStack(spacing: 14) {
                StatPill(value: "\(streak)", tint: Color(hex: 0xC2452F)) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(LinearGradient(colors: [Color(hex: 0xFFC15A), Color(hex: 0xF0705A)],
                                                        startPoint: .bottom, endPoint: .top))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(streak) day streak")

                StatPill(value: "\(total)", tint: Color(hex: 0x9A6B00)) {
                    StarIcon(filled: true).frame(width: 24, height: 24)
                }
                .contentTransition(.numericText())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(total) stars")

                Button {} label: {
                    Image(systemName: "person.fill")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(Color(hex: 0x2F3A2A))
                        .frame(width: 52, height: 52)
                }
                .buttonStyle(PuffyButtonStyle(shape: Circle()))
                .accessibilityLabel("Profile")
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
    }

    // MARK: Actions

    /// Puts the current level at 45% of the screen width, clamped to the map's ends.
    private func centreOnCurrent(in size: CGSize) {
        let scale = size.height / Map.size.height
        let maxX = max(0, Map.size.width * scale - size.width)
        let x = Map.levels[focusIndex].x * scale - size.width * 0.45
        scroll.scrollTo(x: min(max(0, x), maxX))
    }

    private func state(of index: Int) -> NodeState {
        if index < current { return .done(stars: stars[index] ?? 0) }
        return index == current ? .current : .locked
    }

    private func openSheet() {
        guard current <= lastIndex else { return }
        let level = Map.levels[current]
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { sheetOpen = true }
        switch level.kind {
        case .letter: say("Let's learn \(level.label)!")
        case .checkpoint: say("Review time!")
        case .trophy: say("Last one!")
        }
    }

    private func closeSheet() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) { sheetOpen = false }
        say(nil)
    }

    private func play() {
        if Map.levels[current].kind == .letter { storyOpen = true } else { completeCurrent() }
    }

    // shortcut: checkpoints and the trophy complete instantly with 3 stars; give them their own lesson when it exists.
    private func completeCurrent(earned: Int = 3) {
        let i = current
        guard i <= lastIndex else { return }
        let level = Map.levels[i]

        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) { sheetOpen = false }
        stars[i] = earned
        justDone = i
        withAnimation(.timingCurve(0.45, 0.05, 0.3, 1, duration: 1.1)) { current = i + 1 }
        hop += 1

        switch level.kind {
        case .trophy: say("You did it, champion!", for: 3.2)
        case .checkpoint: say("Unit complete! Super!", for: 2.9)
        case .letter: say(earned == 3 ? "Wow! Three stars!" : "Nice work!", for: 2.9)
        }
    }

    private func say(_ text: String?, for seconds: Double? = nil) {
        bubbleTask?.cancel()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { bubble = text }
        guard let seconds, text != nil else { return }
        bubbleTask = Task {
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) { bubble = nil }
        }
    }
}

// MARK: - Map data

private enum LevelKind { case letter, checkpoint, trophy }

private enum NodeState: Equatable {
    case done(stars: Int), current, locked
}

private struct Level: Identifiable {
    let id: Int
    let x: CGFloat
    let y: CGFloat
    let label: String
    let kind: LevelKind
}

private struct Unit {
    let range: ClosedRange<Int>
    let name: String
}

private enum Map {
    static let size = CGSize(width: 2900, height: 820)

    static let levels: [Level] = {
        let raw: [(CGFloat, CGFloat, String)] = [
            (110, 470, "B"), (245, 560, "D"), (378, 520, "E"), (498, 395, "F"), (640, 282, "CP"),
            (805, 275, "G"), (935, 372, "I"), (1065, 500, "K"), (1205, 590, "M"), (1350, 555, "N"),
            (1475, 450, "P"), (1605, 330, "CP"), (1765, 300, "Q"), (1895, 392, "R"), (2015, 510, "S"),
            (2150, 585, "T"), (2295, 525, "U"), (2420, 415, "W"), (2550, 335, "Y"), (2720, 320, "TR"),
        ]
        return raw.enumerated().map { i, r in
            Level(id: i, x: r.0, y: r.1, label: r.2,
                  kind: r.2 == "CP" ? .checkpoint : r.2 == "TR" ? .trophy : .letter)
        }
    }()

    static let units: [Unit] = [
        Unit(range: 0...4, name: "UNIT 1 · ALPHABET"),
        Unit(range: 5...11, name: "UNIT 2 · ALPHABET II"),
        Unit(range: 12...19, name: "UNIT 3 · ALPHABET III"),
    ]

    static func unitIndex(of level: Int) -> Int {
        units.firstIndex { $0.range.contains(level) } ?? units.count - 1
    }

    static let clouds: [(x: CGFloat, y: CGFloat, scale: CGFloat)] = [
        (30, 150, 1), (440, 105, 0.9), (860, 150, 1.05), (1150, 95, 0.8), (1420, 160, 1),
        (1720, 110, 0.9), (2000, 150, 1.1), (2300, 100, 0.85), (2600, 165, 1), (2800, 95, 0.8),
    ]

    /// Road runs off both edges of the map and through every level.
    static let roadPoints: [CGPoint] =
        [CGPoint(x: -60, y: 505)] + levels.map { CGPoint(x: $0.x, y: $0.y) } + [CGPoint(x: 2960, y: 300)]

    /// Catmull-Rom spline as cubic segments: (start, control1, control2, end).
    static let roadSegments: [(CGPoint, CGPoint, CGPoint, CGPoint)] = {
        let p = roadPoints
        return (0..<(p.count - 1)).map { i in
            let p0 = p[max(i - 1, 0)], p1 = p[i], p2 = p[i + 1], p3 = p[min(i + 2, p.count - 1)]
            let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
            let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
            return (p1, c1, c2, p2)
        }
    }()

    static let roadPath: Path = {
        var path = Path()
        path.move(to: roadPoints[0])
        for s in roadSegments { path.addCurve(to: s.3, control1: s.1, control2: s.2) }
        return path
    }()

    /// Share of total road length from the start up to each level, for `trim(to:)`.
    static let roadFractions: [CGFloat] = {
        func point(_ s: (CGPoint, CGPoint, CGPoint, CGPoint), _ t: CGFloat) -> CGPoint {
            let u = 1 - t
            let a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
            return CGPoint(x: a * s.0.x + b * s.1.x + c * s.2.x + d * s.3.x,
                           y: a * s.0.y + b * s.1.y + c * s.2.y + d * s.3.y)
        }
        var cumulative: [CGFloat] = [0]
        for s in roadSegments {
            var length: CGFloat = 0
            var prev = s.0
            for step in 1...32 {
                let next = point(s, CGFloat(step) / 32)
                length += hypot(next.x - prev.x, next.y - prev.y)
                prev = next
            }
            cumulative.append(cumulative.last! + length)
        }
        let total = cumulative.last!
        // Level i sits at road point i + 1.
        return levels.indices.map { cumulative[$0 + 1] / total }
    }()
}

// MARK: - Palette

private struct Candy {
    let light: Color, base: Color, dark: Color, deep: Color

    init(_ l: UInt32, _ b: UInt32, _ d: UInt32, _ dp: UInt32) {
        light = Color(hex: l); base = Color(hex: b); dark = Color(hex: d); deep = Color(hex: dp)
    }

    static let letters = [
        Candy(0xFF9A8F, 0xEF5B4F, 0xC93A32, 0xA52A24), // red
        Candy(0xFFC27A, 0xFF9B2F, 0xE0761A, 0xB85C10), // orange
        Candy(0xC9A6FF, 0x9B6BF0, 0x7647CC, 0x5B34A6), // purple
        Candy(0xFFA6D2, 0xF2629F, 0xCF3F7E, 0xA82E63), // pink
        Candy(0x8EE8D8, 0x2EC4A8, 0x1C9C85, 0x147A68), // teal
        Candy(0xFFE58A, 0xFFC93C, 0xE9A517, 0xC2850A), // yellow
    ]
    static let blue = Candy(0xA6D6FF, 0x4A9BEF, 0x2C74C9, 0x1F5AA3)
    static let gold = Candy(0xFFE69A, 0xFFC233, 0xE59A12, 0xB87708)
    static let stone = Candy(0xF4EFE6, 0xE6DED0, 0xD3C8B6, 0xC2B6A1)
    static let green = Candy(0xB6E59A, 0x6DBB4C, 0x4E9A33, 0x3E7F28)
}

private enum Palette {
    static let ink = Color(hex: 0x2F3A2A)
    static let muted = Color(hex: 0x5C6655)
    static let card = Color(hex: 0xFFFDF8)
    static let cardEdge = Color(hex: 0xE3DCCB)
    static let lockedInk = Color(hex: 0xA89C86)

    /// Six colours for the three zones (green, peach, lilac) with soft seams at x = 650-770 and 1620-1740.
    static func zoneStops(_ c: [UInt32]) -> [Gradient.Stop] {
        let w = Map.size.width
        return zip(c, [0, 650, 770, 1620, 1740, w]).map { Gradient.Stop(color: Color(hex: $0), location: $1 / w) }
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

// MARK: - Level node

private struct LevelNode: View {
    let level: Level
    let state: NodeState
    let popStars: Bool
    let action: () -> Void

    private var isCurrent: Bool { state == .current }
    private var isLocked: Bool { state == .locked }
    private var isSquare: Bool { level.kind == .checkpoint }

    private var size: CGFloat {
        switch level.kind {
        case .checkpoint: 112
        case .trophy: 124
        case .letter: isCurrent ? 106 : 92
        }
    }

    private var candy: Candy {
        if isLocked { return .stone }
        if level.kind == .letter { return isCurrent ? .blue : Candy.letters[level.id % Candy.letters.count] }
        return .gold
    }

    var body: some View {
        ZStack {
            if isCurrent {
                PulseRing(size: size, square: isSquare,
                          color: level.kind == .letter ? Color(hex: 0x4A9BEF) : Color(hex: 0xE59A12))
            }
            Button(action: action) { icon }
                .buttonStyle(CandyButtonStyle(candy: candy, size: size, square: isSquare, locked: isLocked))
                .disabled(!isCurrent)
                .modifier(Breathing(active: isCurrent))
                .accessibilityLabel(accessibilityText)
        }
        .frame(width: size, height: size)
        .overlay(alignment: .bottom) {
            below
                .fixedSize()
                .alignmentGuide(.bottom) { d in d[.top] - 14 }
        }
        .position(x: level.x, y: level.y)
    }

    @ViewBuilder private var icon: some View {
        let ink: Color = isLocked ? Palette.lockedInk : .white
        let shadow: Color = isLocked ? .white.opacity(0.8) : .black.opacity(0.2)
        Group {
            switch level.kind {
            case .letter:
                Text(level.label)
                    .font(.system(size: isCurrent ? 52 : 46, weight: .heavy, design: .rounded))
            case .checkpoint:
                Image(systemName: isLocked ? "lock.fill" : isCurrent ? "gift.fill" : "checkmark")
                    .font(.system(size: isLocked ? 36 : 44, weight: .heavy))
            case .trophy:
                Image(systemName: "trophy.fill")
                    .font(.system(size: 50, weight: .bold))
            }
        }
        .foregroundStyle(ink)
        .shadow(color: shadow, radius: 0, y: isLocked ? 2 : 3)
    }

    @ViewBuilder private var below: some View {
        switch state {
        case .done(let count) where level.kind != .checkpoint:
            StarsRow(count: count, pop: popStars)
        case .current:
            PlayTag()
        default:
            if level.kind != .letter {
                Text(level.kind == .checkpoint ? "CHECKPOINT" : "TROPHY")
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .tracking(1)
                    .foregroundStyle(Color(hex: 0x5F5A50))
            }
        }
    }

    private var accessibilityText: String {
        let name = switch level.kind {
        case .letter: "Letter \(level.label)"
        case .checkpoint: "Checkpoint"
        case .trophy: "Final trophy"
        }
        switch state {
        case .done(let n): return "\(name), complete, \(n) of 3 stars"
        case .current: return "\(name), play now"
        case .locked: return "\(name), locked"
        }
    }
}

/// The glossy 3D candy: a dark base peeking out below, a radial-gradient body, a top shine.
private struct CandyBody: View {
    let candy: Candy
    let size: CGFloat
    let square: Bool
    let locked: Bool
    var pressed = false

    var body: some View {
        let shape = square ? AnyShape(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)) : AnyShape(Circle())
        let depth: CGFloat = locked ? 7 : 9

        ZStack {
            shape.fill(candy.deep).offset(y: depth)
            shape
                .fill(RadialGradient(colors: [candy.light, candy.base, candy.dark],
                                     center: UnitPoint(x: 0.5, y: 0.38), startRadius: 0, endRadius: size * 0.62))
                .overlay {
                    shape.stroke(LinearGradient(colors: [.white.opacity(0.55), .clear, .black.opacity(locked ? 0.06 : 0.14)],
                                                startPoint: .top, endPoint: .bottom), lineWidth: 8)
                        .clipShape(shape)
                }
                .overlay(alignment: .top) {
                    Capsule()
                        .fill(LinearGradient(colors: [.white.opacity(0.95), .white.opacity(0.15)], startPoint: .top, endPoint: .bottom))
                        .frame(width: size * 0.46, height: size * 0.15)
                        .padding(.top, size * 0.09)
                }
                .overlay {
                    Circle().fill(.white.opacity(locked ? 0.4 : 0.7))
                        .frame(width: size * 0.09)
                        .offset(x: -size * 0.2, y: -size * 0.2)
                        .blur(radius: 1)
                }
                .offset(y: pressed ? depth - 4 : 0)
        }
        .frame(width: size, height: size)
        .shadow(color: Color(hex: 0x3C321E).opacity(locked ? 0.12 : 0.22), radius: pressed ? 6 : 11, y: pressed ? 8 : 14)
    }
}

private struct CandyButtonStyle: ButtonStyle {
    let candy: Candy
    let size: CGFloat
    let square: Bool
    let locked: Bool

    func makeBody(configuration: Configuration) -> some View {
        let depth: CGFloat = locked ? 7 : 9
        CandyBody(candy: candy, size: size, square: square, locked: locked, pressed: configuration.isPressed)
            .overlay { configuration.label.offset(y: configuration.isPressed ? depth - 4 : 0) }
            .contentShape(square ? AnyShape(RoundedRectangle(cornerRadius: size * 0.3)) : AnyShape(Circle()))
            .animation(.spring(response: 0.18, dampingFraction: 0.55), value: configuration.isPressed)
    }
}

private struct PulseRing: View {
    let size: CGFloat
    let square: Bool
    let color: Color
    @State private var expand = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let shape = square ? AnyShape(RoundedRectangle(cornerRadius: (size + 24) * 0.3, style: .continuous)) : AnyShape(Circle())
        shape
            .stroke(color.opacity(0.45), lineWidth: 5)
            .frame(width: size + 24, height: size + 24)
            .scaleEffect(expand ? 1.28 : 0.92)
            .opacity(expand ? 0 : 1)
            .allowsHitTesting(false)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeOut(duration: 1.6).repeatForever(autoreverses: false)) { expand = true }
            }
    }
}

private struct Breathing: ViewModifier {
    let active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if active && !reduceMotion {
            content.phaseAnimator([1.0, 1.05]) { view, scale in
                view.scaleEffect(scale)
            } animation: { _ in .easeInOut(duration: 1.1) }
        } else {
            content
        }
    }
}

private struct PlayTag: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text("PLAY")
            .font(.system(size: 14, weight: .heavy, design: .rounded))
            .tracking(1.2)
            .foregroundStyle(.white)
            .padding(.horizontal, 15)
            .padding(.vertical, 8)
            .background {
                Capsule()
                    .fill(LinearGradient(colors: [Color(hex: 0x5AA8F5), Color(hex: 0x2C74C9)], startPoint: .top, endPoint: .bottom))
                    .shadow(color: Color(hex: 0x1F5AA3), radius: 0, y: 4)
                    .shadow(color: Color(hex: 0x1F5AA3).opacity(0.25), radius: 6, y: 8)
            }
            .phaseAnimator(reduceMotion ? [0.0] : [0.0, -5.0]) { view, y in
                view.offset(y: y)
            } animation: { _ in .easeInOut(duration: 0.6) }
            .accessibilityHidden(true)
    }
}

private struct StarsRow: View {
    let count: Int
    let pop: Bool
    @State private var shown: [Bool]

    init(count: Int, pop: Bool) {
        self.count = count
        self.pop = pop
        _shown = State(initialValue: Array(repeating: !pop, count: 3))
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(0..<3, id: \.self) { i in
                StarIcon(filled: i < count)
                    .frame(width: 26, height: 26)
                    .offset(y: i == 1 ? -6 : 0)
                    .scaleEffect(shown[i] ? 1 : 0.01)
                    .rotationEffect(.degrees(shown[i] ? 0 : -90))
            }
        }
        .accessibilityHidden(true)
        .onAppear {
            guard pop else { return }
            for i in 0..<3 {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.5).delay(0.4 + Double(i) * 0.12)) {
                    shown[i] = true
                }
            }
        }
    }
}

private struct StarIcon: View {
    let filled: Bool

    var body: some View {
        StarShape()
            .fill(filled ? Color(hex: 0xFFC83D) : Color(hex: 0xE9E1D3))
            .overlay {
                StarShape().stroke(filled ? Color(hex: 0xE0A21A) : Color(hex: 0xD8CDB9),
                                   style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))
            }
    }
}

private struct StarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY + rect.height * 0.04)
        let outer = min(rect.width, rect.height) * 0.47
        let inner = outer * 0.48
        var path = Path()
        for k in 0..<10 {
            let r = k.isMultiple(of: 2) ? outer : inner
            let a = -CGFloat.pi / 2 + CGFloat(k) * .pi / 5
            let p = CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r)
            k == 0 ? path.move(to: p) : path.addLine(to: p)
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Buddy (the avatar)

private struct HopValues {
    var y: CGFloat = 0
    var rotation: Double = 0
    var squash: CGFloat = 1
}

private struct Buddy: View {
    let hop: Int
    let bubble: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Image("LexicoAvatar")
            .resizable()
            .scaledToFit()
            .frame(width: 100, height: 199)
            .phaseAnimator(reduceMotion ? [0.0] : [0.0, 1.0]) { view, t in
                view
                    .rotationEffect(.degrees(-1.5 * t), anchor: .bottom)
                    .scaleEffect(x: 1, y: 1 + 0.015 * t, anchor: .bottom)
            } animation: { _ in .easeInOut(duration: 1.6) }
            .keyframeAnimator(initialValue: HopValues(), trigger: hop) { view, v in
                view
                    .scaleEffect(x: 2 - v.squash, y: v.squash, anchor: .bottom)
                    .rotationEffect(.degrees(v.rotation), anchor: .bottom)
                    .offset(y: v.y)
            } keyframes: { _ in
                KeyframeTrack(\.y) {
                    CubicKeyframe(-52, duration: 0.2)
                    CubicKeyframe(0, duration: 0.2)
                    CubicKeyframe(-30, duration: 0.22)
                    CubicKeyframe(0, duration: 0.22)
                    CubicKeyframe(0, duration: 0.26)
                }
                KeyframeTrack(\.rotation) {
                    LinearKeyframe(-6, duration: 0.2)
                    LinearKeyframe(0, duration: 0.2)
                    LinearKeyframe(5, duration: 0.22)
                    LinearKeyframe(0, duration: 0.22)
                }
                KeyframeTrack(\.squash) {
                    LinearKeyframe(1, duration: 0.36)
                    SpringKeyframe(0.94, duration: 0.08)
                    SpringKeyframe(1, duration: 0.2)
                    LinearKeyframe(1, duration: 0.1)
                    SpringKeyframe(0.96, duration: 0.08)
                    SpringKeyframe(1, duration: 0.2)
                }
            }
            .overlay {
                if hop > 0 && !reduceMotion {
                    ConfettiBurst().id(hop).offset(y: -60)
                }
            }
            .overlay(alignment: .topLeading) {
                if let bubble {
                    SpeechBubble(text: bubble)
                        .id(bubble)
                        // Beside the body: below every level button, so it never hides the next level.
                        .offset(x: 96, y: 96)
                        .transition(.scale(scale: 0.2, anchor: .leading).combined(with: .opacity))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Your reading buddy")
            .accessibilityValue(bubble ?? "")
            .allowsHitTesting(false)
    }
}

private struct SpeechBubble: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 17, weight: .bold, design: .rounded))
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 18)
            .padding(.vertical, 13)
            .background {
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(.white)
                        .frame(width: 18, height: 18)
                        .rotationEffect(.degrees(45))
                        .offset(x: -7)
                    RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white)
                }
                .shadow(color: Color(hex: 0xE4DDCF), radius: 0, y: 5)
                .shadow(color: Color(hex: 0x3C321E).opacity(0.15), radius: 10, y: 12)
            }
            .fixedSize()
    }
}

private struct ConfettiBurst: View {
    @State private var fly = false
    private static let colors: [Color] = [0xEF5B4F, 0xFFC233, 0x4A9BEF, 0x2EC4A8, 0x9B6BF0, 0xF2629F].map { Color(hex: $0) }

    var body: some View {
        ZStack {
            ForEach(0..<14, id: \.self) { k in
                let angle = Double(k) / 14 * 2 * .pi
                let dx = cos(angle) * (90 + Double(k % 3) * 30)
                let dy = sin(angle) * (80 + Double(k % 4) * 22) - 40
                RoundedRectangle(cornerRadius: 3)
                    .fill(Self.colors[k % Self.colors.count])
                    .frame(width: 10, height: 14)
                    .rotationEffect(.degrees(fly ? 540 : 0))
                    .offset(x: fly ? dx : 0, y: fly ? dy : 0)
                    .opacity(fly ? 0 : 1)
                    .animation(.timingCurve(0.2, 0.7, 0.4, 1, duration: 1.3).delay(Double(k % 4) * 0.04), value: fly)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { fly = true }
    }
}

// MARK: - Scenery

private struct CloudView: View {
    let delay: Double
    @State private var drift = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            Circle().frame(width: 56, height: 56).offset(x: 14, y: -28)
            Circle().frame(width: 70, height: 70).offset(x: 40, y: -40)
            Capsule()
                .frame(width: 118, height: 40)
                .overlay {
                    Capsule().fill(LinearGradient(colors: [.clear, Color(hex: 0xC8D7E6).opacity(0.35)],
                                                  startPoint: .center, endPoint: .bottom))
                }
        }
        .foregroundStyle(.white)
        .frame(width: 118, height: 40, alignment: .topLeading)
        .shadow(color: Color(hex: 0x788C6E).opacity(0.1), radius: 9, y: 10)
        .offset(x: drift ? 18 : -18)
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 14).repeatForever(autoreverses: true).delay(delay)) { drift = true }
        }
    }
}

private struct Hill: Shape {
    let base: CGFloat
    let amp: CGFloat
    let step: CGFloat
    let startsUp: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.maxY))
        path.addLine(to: CGPoint(x: 0, y: base))
        var up = startsUp
        var x: CGFloat = 0
        while x < rect.maxX {
            path.addQuadCurve(to: CGPoint(x: x + step, y: base),
                              control: CGPoint(x: x + step / 2, y: base + (up ? -amp : amp)))
            up.toggle()
            x += step
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct RoadShape: Shape {
    func path(in rect: CGRect) -> Path { Map.roadPath }
}

// MARK: - HUD pieces

private struct UnitCard: View {
    let number: Int
    let name: String
    let done: Int
    let total: Int

    var body: some View {
        HStack(spacing: 16) {
            Text("\(number)")
                .font(.system(size: 24, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.18), radius: 0, y: 2)
                .frame(width: 54, height: 54)
                .background {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(RadialGradient(colors: [Candy.green.light, Candy.green.base, Candy.green.dark],
                                             center: UnitPoint(x: 0.35, y: 0.25), startRadius: 0, endRadius: 50))
                        .shadow(color: Candy.green.deep, radius: 0, y: 4)
                }
                .contentTransition(.numericText())

            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .firstTextBaseline) {
                    Text(name)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .tracking(1)
                        .foregroundStyle(Palette.muted)
                        .contentTransition(.opacity)
                    Spacer(minLength: 8)
                    Text("\(done) / \(total)")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: 0x4E7F3A))
                        .contentTransition(.numericText())
                }
                Capsule()
                    .fill(Color(hex: 0xEDE6D8))
                    .frame(height: 14)
                    .overlay(alignment: .leading) {
                        GeometryReader { geo in
                            Capsule()
                                .fill(LinearGradient(colors: [Color(hex: 0x9ADB78), Color(hex: 0x5FAE41)], startPoint: .top, endPoint: .bottom))
                                .overlay(alignment: .top) {
                                    Capsule().fill(.white.opacity(0.35)).frame(height: 3).padding(.horizontal, 6).padding(.top, 2)
                                }
                                .frame(width: max(14, geo.size.width * CGFloat(done) / CGFloat(max(total, 1))))
                                .opacity(done == 0 ? 0 : 1)
                        }
                    }
            }
        }
        .padding(.vertical, 12)
        .padding(.leading, 12)
        .padding(.trailing, 22)
        .frame(width: 420)
        .background {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Palette.card.opacity(0.94))
                .shadow(color: Palette.cardEdge, radius: 0, y: 6)
                .shadow(color: Color(hex: 0x3C321E).opacity(0.12), radius: 13, y: 14)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name.capitalized), \(done) of \(total) levels complete")
    }
}

private struct StatPill<Icon: View>: View {
    let value: String
    let tint: Color
    @ViewBuilder let icon: Icon

    var body: some View {
        HStack(spacing: 8) {
            icon
            Text(value)
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundStyle(tint)
        }
        .padding(.horizontal, 18)
        .frame(height: 46)
        .background {
            Capsule()
                .fill(Palette.card)
                .shadow(color: Color(hex: 0xE6DECF), radius: 0, y: 5)
                .shadow(color: Color(hex: 0x3C321E).opacity(0.1), radius: 9, y: 10)
        }
    }
}

/// White button that sinks into its bottom edge when pressed.
private struct PuffyButtonStyle<S: Shape>: ButtonStyle {
    let shape: S

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .background {
                shape.fill(Palette.card)
                    .shadow(color: Color(hex: 0xE6DECF), radius: 0, y: pressed ? 2 : 5)
                    .shadow(color: Color(hex: 0x3C321E).opacity(0.1), radius: 9, y: 10)
            }
            .offset(y: pressed ? 3 : 0)
            .animation(.spring(response: 0.18, dampingFraction: 0.6), value: pressed)
    }
}

private struct GreenButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(.system(size: 24, weight: .heavy, design: .rounded))
            .tracking(1)
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.15), radius: 0, y: 2)
            .frame(maxWidth: .infinity)
            .frame(height: 66)
            .background {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: 0x7AD653), Color(hex: 0x4FAE33)], startPoint: .top, endPoint: .bottom))
                    .overlay(alignment: .top) {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(.white.opacity(0.35), lineWidth: 3)
                            .mask(LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .center))
                    }
                    .shadow(color: Color(hex: 0x3A8A22), radius: 0, y: pressed ? 2 : 7)
                    .shadow(color: Color(hex: 0x3A8A22).opacity(0.3), radius: 11, y: 14)
            }
            .offset(y: pressed ? 5 : 0)
            .animation(.spring(response: 0.18, dampingFraction: 0.6), value: pressed)
    }
}

// MARK: - Level card

private struct LevelCard: View {
    let level: Level
    let onPlay: () -> Void
    let onClose: () -> Void

    private var candy: Candy { level.kind == .letter ? .blue : .gold }
    private var title: String {
        switch level.kind {
        case .letter: "Letter \(level.label)"
        case .checkpoint: "Checkpoint"
        case .trophy: "Final trophy"
        }
    }

    var body: some View {
        VStack(spacing: 16) {
            CandyBody(candy: candy, size: 100, square: false, locked: false)
                .overlay {
                    Group {
                        switch level.kind {
                        case .letter:
                            Text(level.label).font(.system(size: 50, weight: .heavy, design: .rounded))
                        case .checkpoint:
                            Image(systemName: "gift.fill").font(.system(size: 42, weight: .heavy))
                        case .trophy:
                            Image(systemName: "trophy.fill").font(.system(size: 44, weight: .bold))
                        }
                    }
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.2), radius: 0, y: 3)
                }
                .padding(.bottom, 10)
                .accessibilityHidden(true)

            VStack(spacing: 6) {
                Text("LEVEL \(level.id + 1)")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .tracking(1.3)
                    .foregroundStyle(Palette.muted)
                Text(title)
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(Palette.ink)
            }
            .accessibilityElement(children: .combine)

            HStack(alignment: .bottom, spacing: 6) {
                StarIcon(filled: false).frame(width: 34, height: 34)
                StarIcon(filled: false).frame(width: 42, height: 42).offset(y: -6)
                StarIcon(filled: false).frame(width: 34, height: 34)
            }
            .accessibilityHidden(true)

            Button(action: onPlay) {
                HStack(spacing: 12) {
                    Image(systemName: "play.fill").font(.system(size: 22, weight: .heavy))
                    Text("PLAY")
                }
            }
            .buttonStyle(GreenButtonStyle())
            .accessibilityLabel("Play \(title)")
        }
        .padding(.horizontal, 28)
        .padding(.top, 28)
        .padding(.bottom, 30)
        .frame(width: 440)
        .background {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(Palette.card)
                .shadow(color: Palette.cardEdge, radius: 0, y: 8)
                .shadow(color: Color(hex: 0x283223).opacity(0.25), radius: 24, y: 24)
        }
        .overlay(alignment: .topTrailing) {
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundStyle(Palette.muted)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(PuffyButtonStyle(shape: Circle()))
            .accessibilityLabel("Close")
            .padding(18)
        }
        .accessibilityAddTraits(.isModal)
    }
}

// MARK: - Preview

#Preview(traits: .landscapeLeft) {
    LevelMapView()
}

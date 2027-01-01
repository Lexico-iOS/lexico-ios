import SwiftUI

/// 13 · Bubble Pop (lesson, Play). Pop every bubble with the letter you hear among look-alikes (the letters of
/// BubblePopGame: four d's with b, p, q and o). The letter is only said, not written; found letters fill the
/// counter at the top right with ticks.
/// - The voice says "Pop every bubble with…" and the letter; the speaker asks again.
/// - Right: the bubble bursts into a tick with a pop and the voice says the letter, so the child hears it on every
///   find. After the last one the voice says "All 4 found!"; the green panel with Next task comes once that line has
///   been heard.
/// - Wrong: the bubble shakes and flashes orange with a cross and the voice says "Almost! Listen again." and the
///   letter. After two wrong taps since the last right one, the right bubbles glow as a hint. While the voice is
///   talking, a wrong tap only shakes: it doesn't restart the voice and doesn't count.
/// Every counted answer goes into PracticeLog.
/// Look: the team's Figma (frame 920:2383), see CommonElements.swift. Voices: VoicePack (recorded clips).
struct BubblePopView: View {
    var onFinish: (() -> Void)? = nil

    private struct Bubble: Identifiable {
        let id: Int
        let letter: Character
        let spot: Spot
        let tint: Tint
    }

    /// A bubble's place on the 1366 × 1024 canvas (top-left corner and size) and the size of its letter.
    private struct Spot {
        let x: CGFloat
        let y: CGFloat
        let width: CGFloat
        let height: CGFloat
        let letterSize: CGFloat
    }

    /// A bubble's colour: white in its light spot, `middle` half-way out, `edge` at the rim.
    private struct Tint {
        let middle: Color
        let edge: Color
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var calmMotion: Bool { systemReduceMotion || AppSettings.shared.reduceAnimations }

    /// The letters come from BubblePopGame (the data model's game state for this screen).
    private static let content = BubblePopGame()
    private var target: Character { Self.content.target }
    @State private var bubbles: [Bubble] = []
    @State private var popped: Set<Int> = []
    @State private var shaking: [Int: CGFloat] = [:]
    /// Bubbles flashing orange after a wrong tap.
    @State private var flashing: Set<Int> = []
    /// The last tap was wrong: the heading says "Almost! Listen again." while the voice says it.
    @State private var missed = false
    /// Wrong taps since the last right one.
    @State private var misses = 0
    @State private var floating = false
    @State private var talking = false     // true while the voice plays
    @State private var canGoOn = false     // true once "All 4 found!" has been heard: Next task shows
    @State private var showIntro = true
    @State private var talkTimer: Task<Void, Never>?
    @State private var lineReset: Task<Void, Never>?
    @State private var showNext: Task<Void, Never>?

    private var targetCount: Int { bubbles.filter { $0.letter == target }.count }
    private var found: Int { popped.count }
    private var done: Bool { targetCount > 0 && found >= targetCount }

    // The Figma look (frame 920:2383) on its 1366 × 1024 canvas.
    var body: some View {
        ZStack {
            CreamBackground()
            DesignCanvas {
                CreamLessonTopBar { dismiss() }

                // The boy at the top left. There is no speech bubble: the heading holds the line.
                Image(missed ? "BoyWorried" : "BoyMascot")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 200, height: 262)
                    .place(28, 196)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 12) {
                    Text("BUBBLE POP").font(Figma.text(16)).foregroundStyle(Color(hex: 0x929891))
                    Text(heading).font(Figma.text(33)).foregroundStyle(Color(hex: 0x353B35))
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(width: 370, alignment: .leading)
                .place(230, 186)

                // Tap to hear, under the boy: the question again (or "All 4 found!" at the end).
                Button(action: hear) { SpeakerGlyph(size: 50) }
                    .buttonStyle(FigmaKeyStyle(face: Figma.sky, lip: Figma.skyLip, depth: 8, width: 116, height: 116))
                    .accessibilityLabel("Tap to hear")
                    .introTarget()
                    .place(145 - 58, 468)
                Button(action: hear) {
                    Text("Tap to hear").font(Figma.text(21)).foregroundStyle(Figma.skyLip)
                }
                .buttonStyle(PressScaleStyle())
                .accessibilityHidden(true)
                .frame(width: 200)
                .place(145 - 100, 600)

                foundCounter.place(1016, 208)

                ForEach(bubbles) { bubble in
                    bubbleView(bubble)
                        .modifier(FigmaWobble(animatableData: shaking[bubble.id] ?? 0))
                        .place(bubble.spot.x,
                               bubble.spot.y + (floating && !calmMotion ? (bubble.id.isMultiple(of: 2) ? -10 : 10) : 0))
                }

                if done && canGoOn {
                    CreamSuccessPanel(title: "All \(targetCount) found. Great eyes!",
                                      subtitle: "You spotted every \(String(target)).") {
                        if let onFinish { onFinish() } else { dismiss() }
                    }
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: canGoOn)
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.success, trigger: found)
        .onAppear {
            if bubbles.isEmpty { makeBubbles() }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) { floating = true }
        }
        .activityIntro($showIntro,
                       message: "Pop every bubble with the letter you hear!",
                       voice: "Listen to the letter. Then pop every bubble that has it!",
                       icon: "bubbles.and.sparkles.fill") {
            askQuestion()
        }
        .onDisappear {
            talkTimer?.cancel()
            lineReset?.cancel()
            showNext?.cancel()
            VoicePack.shared.stop()
        }
    }

    /// What the voice says, shown as the heading. It never shows the letter.
    private var heading: String {
        done ? "All \(targetCount) found!" : missed ? "Almost! Listen again." : "Pop every bubble with the letter you hear!"
    }

    private func bubbleView(_ bubble: Bubble) -> some View {
        let w = bubble.spot.width
        let h = bubble.spot.height
        return Button { tap(bubble) } label: {
            ZStack {
                if popped.contains(bubble.id) {
                    if !calmMotion { PopBurst(color: bubble.tint.edge, size: w) }
                    Image(systemName: "checkmark.seal.fill").font(.system(size: 60)).foregroundStyle(Figma.okGreen)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                } else {
                    Ellipse().fill(Color(hex: 0xD8D0C2).opacity(0.3)).blur(radius: 10).offset(x: 20, y: 22)
                    Ellipse()
                        .fill(RadialGradient(stops: [.init(color: .white, location: 0),
                                                     .init(color: bubble.tint.middle, location: 0.48),
                                                     .init(color: bubble.tint.edge, location: 1)],
                                             center: UnitPoint(x: 0.32, y: 0.26), startRadius: 0, endRadius: w * 0.78))
                        .overlay(Ellipse().strokeBorder(.white, lineWidth: 3.5))
                    Ellipse().fill(.white.opacity(0.55))
                        .frame(width: w * 0.32, height: h * 0.15)
                        .rotationEffect(.degrees(-29.4))
                        .offset(x: -w * 0.18, y: -h * 0.295)
                    Text(String(bubble.letter))
                        .font(Figma.letter(bubble.spot.letterSize))
                        .foregroundStyle(Color(hex: 0x303A34))
                    if misses >= 2 && bubble.letter == target {
                        // The hint: the right bubbles glow, like a hint tile.
                        Ellipse().stroke(Figma.hint, lineWidth: 6).frame(width: w + 8, height: h + 8)
                            .shadow(color: Figma.hint.opacity(0.8), radius: 14)
                    }
                    if flashing.contains(bubble.id) {
                        Ellipse().fill(Figma.oops.opacity(0.45))
                        Image(systemName: "xmark").font(.system(size: 54, weight: .heavy)).foregroundStyle(.white)
                            .shadow(color: Figma.oops, radius: 4)
                    }
                }
            }
            .frame(width: w, height: h)
            .contentShape(Ellipse())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(!popped.contains(bubble.id) && !done)
        .accessibilityLabel(popped.contains(bubble.id) ? "Popped" : "Bubble \(String(bubble.letter))")
    }

    /// Round slots at the top right that fill with ticks (a tick, not the letter: the child finds the letter from
    /// its sound).
    private var foundCounter: some View {
        HStack(spacing: 13) {
            ForEach(0..<targetCount, id: \.self) { i in
                Ellipse()
                    .fill(i < found ? Figma.okGreen : Figma.creamSlot)
                    .overlay(Ellipse().strokeBorder(i < found ? Figma.okGreenLip : Figma.creamSlotLine, lineWidth: 3.5))
                    .overlay {
                        if i < found {
                            Image(systemName: "checkmark").font(.system(size: 20, weight: .heavy)).foregroundStyle(.white)
                        }
                    }
                    .frame(width: 47, height: 50)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Found \(found) of \(targetCount)")
    }

    /// Figma's nine bubble spots: top-left corner, size and letter size.
    private static let spots: [Spot] = [
        Spot(x: 253, y: 360, width: 139.5, height: 148, letterSize: 80),
        Spot(x: 482, y: 327, width: 154.5, height: 164, letterSize: 88),
        Spot(x: 733, y: 377, width: 167.6, height: 178, letterSize: 88),
        Spot(x: 982.6, y: 337, width: 139.5, height: 148, letterSize: 80),
        Spot(x: 393, y: 583, width: 152.6, height: 162, letterSize: 82),
        Spot(x: 187, y: 611, width: 169.7, height: 180, letterSize: 92),
        Spot(x: 613, y: 554, width: 169.5, height: 180, letterSize: 92),
        Spot(x: 885.6, y: 585, width: 137.6, height: 146, letterSize: 78),
        Spot(x: 1079.5, y: 543, width: 154.5, height: 164, letterSize: 86),
    ]

    /// Figma's pastel bubbles, in the order of the spots.
    private static let tints: [Tint] = {
        let blue = Tint(middle: Color(hex: 0xEDF7FF), edge: Color(hex: 0xC8E1F1))
        let pink = Tint(middle: Color(hex: 0xFFF0ED), edge: Color(hex: 0xF2D0CB))
        let yellow = Tint(middle: Color(hex: 0xFFF9DF), edge: Color(hex: 0xF6E4A9))
        let lilac = Tint(middle: Color(hex: 0xFAF5FF), edge: Color(hex: 0xDFD0F1))
        let green = Tint(middle: Color(hex: 0xF0F9E9), edge: Color(hex: 0xCCE4C1))
        return [blue, pink, yellow, lilac, green, lilac, blue, pink, yellow]
    }()

    /// BubblePopGame's letters, shuffled onto Figma's spots.
    private func makeBubbles() {
        let letters = Self.content.bubbles.map(\.letter).shuffled()
        bubbles = letters.prefix(Self.spots.count).enumerated().map { i, letter in
            Bubble(id: i, letter: letter, spot: Self.spots[i], tint: Self.tints[i % Self.tints.count])
        }
    }

    /// Plays clips in order and marks the voice as talking until they finish. Returns how long that takes.
    @discardableResult
    private func say(_ clips: [String]) -> Double {
        let seconds = VoicePack.shared.say(clips)
        talking = true
        talkTimer?.cancel()
        talkTimer = Task {
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            talking = false
        }
        return seconds
    }

    private var letterName: String { "name_\(target.lowercased())" }

    /// "Pop every bubble with…" and the letter. The letter is never written, so this always plays.
    private func askQuestion() {
        say(["vo_pop_every", letterName])
    }

    /// "All 4 found!". Next task shows once it has been heard to the end.
    private func sayClosingLine(_ clips: [String]) {
        let seconds = say(clips)
        guard !canGoOn else { return }
        showNext?.cancel()
        showNext = Task {
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            withAnimation { canGoOn = true }
        }
    }

    private func hear() {
        guard !showIntro else { return }
        if done { sayClosingLine(["vo_all_found"]) } else { askQuestion() }
    }

    private func tap(_ bubble: Bubble) {
        // Once the last right bubble is popped the game is finishing, so extra taps are ignored.
        guard !done, !showIntro else { return }
        if bubble.letter == target {
            PracticeLog.shared.record(correct: true, letter: target)
            lineReset?.cancel()
            withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) { _ = popped.insert(bubble.id) }
            missed = false
            misses = 0
            if done {
                sayClosingLine(["sfx_pop", "vo_all_found"])
            } else {
                // The pop, then the letter's name, so the child hears the letter on every find.
                say(["sfx_pop", letterName])
            }
        } else {
            withAnimation(.linear(duration: 0.4)) { shaking[bubble.id, default: 0] += 1 }
            withAnimation(.easeOut(duration: 0.15)) { _ = flashing.insert(bubble.id) }
            Task {
                try? await Task.sleep(for: .milliseconds(800))
                withAnimation(.easeIn(duration: 0.25)) { _ = flashing.remove(bubble.id) }
            }
            // While the voice is talking, a wrong tap only shakes: it doesn't restart the voice or count as a miss.
            guard !talking else { return }
            PracticeLog.shared.record(correct: false, letter: target)
            misses += 1
            missed = true
            let seconds = say(["sfx_wrong", "vo_almost_listen", letterName])
            lineReset?.cancel()
            lineReset = Task {
                try? await Task.sleep(for: .seconds(seconds))
                guard !Task.isCancelled else { return }
                missed = false
            }
        }
    }
}

/// A ring and eight drops flying out where a right bubble popped.
private struct PopBurst: View {
    let color: Color
    var size: CGFloat = 110
    @State private var out = false

    var body: some View {
        let reach = size * 0.77
        ZStack {
            Circle()
                .stroke(color, lineWidth: out ? 2 : 10)
                .frame(width: size, height: size)
                .scaleEffect(out ? 1.6 : 0.9)
            ForEach(0..<8, id: \.self) { i in
                let angle = Double(i) / 8 * 2 * .pi
                Circle()
                    .fill(i.isMultiple(of: 2) ? color : Figma.hint)
                    .frame(width: 14, height: 14)
                    .offset(x: out ? cos(angle) * reach : cos(angle) * 30, y: out ? sin(angle) * reach : sin(angle) * 30)
                    .scaleEffect(out ? 0.4 : 1)
            }
        }
        .opacity(out ? 0 : 1)
        .allowsHitTesting(false)
        .onAppear { withAnimation(.easeOut(duration: 0.5)) { out = true } }
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { BubblePopView() }
}

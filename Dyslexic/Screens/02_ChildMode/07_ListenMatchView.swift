import SwiftUI

/// 07 · Listen & Match (lesson, Play). Hear a letter's name and pick that letter, three rounds.
/// - The voice asks "Listen. Which letter is it?" and says the letter; the speakers ask again.
/// - Right: the tile turns green and the voice says "Yes! That's …"; the green panel with Next task comes once that
///   line has been heard.
/// - Wrong: the tile wobbles orange and the voice says "Almost! Listen again." and the letter; no lives are lost.
///   After two wrong answers the right tile glows as a hint. While the voice is talking, a wrong tap only wobbles:
///   it doesn't restart the voice and doesn't count.
/// Every counted answer goes into PracticeLog.
/// Look: the team's Figma (frame 920:2368), see CommonElements.swift. Voices: VoicePack (recorded clips).
struct ListenMatchView: View {
    enum Feedback: Equatable { case right, wrong }

    /// Opens on a right or wrong answer (screens 08 and 09).
    var startWith: Feedback? = nil
    var onFinish: (() -> Void)? = nil

    private enum Answer { case none, correct, wrong }

    @Environment(\.dismiss) private var dismiss
    @State private var round = 0
    @State private var answer: Answer = .none
    @State private var picked: String?
    @State private var misses = 0
    @State private var shake: CGFloat = 0
    @State private var talking = false     // true while the voice plays
    @State private var canGoOn = false     // true once "Yes! That's …" has been heard: Next task shows
    @State private var goNext = false
    @State private var showIntro = true
    @State private var talkTimer: Task<Void, Never>?
    @State private var nextStep: Task<Void, Never>?

    private struct Round { let target: String; let options: [String] }
    private static let rounds = [
        Round(target: "d", options: ["d", "e", "c", "o"]),
        Round(target: "a", options: ["a", "e", "c", "o"]),
        Round(target: "d", options: ["b", "d", "p", "q"]),
    ]

    private var current: Round { Self.rounds[round] }
    private var target: String { current.target }

    // The Figma look (frame 920:2368) on its 1366 × 1024 canvas.
    var body: some View {
        ZStack {
            CreamBackground()
            DesignCanvas {
                CreamLessonTopBar { dismiss() }

                // The boy at the top left. There is no speech bubble: the heading holds the line.
                Image(answer == .wrong ? "BoyWorried" : "BoyMascot")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 230, height: 250)
                    .place(32, 186)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 6) {
                    Text("LISTEN & MATCH").font(Figma.text(18)).foregroundStyle(Figma.creamInk2)
                    Text(heading).font(Figma.text(36)).foregroundStyle(Figma.creamInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(width: 610, alignment: .leading)
                .place(283, 204)

                // The small speaker plays the line again.
                Button(action: hear) {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(Figma.skyLip)
                        .frame(width: 58, height: 58)
                        .background(Circle().fill(Figma.skySoft))
                }
                .buttonStyle(PressScaleStyle())
                .accessibilityLabel("Hear it again")
                .place(916, 206)

                Button(action: hear) {
                    VStack(spacing: 14) {
                        SpeakerGlyph(size: 84)
                        Text(answer == .wrong ? "Listen again" : "Tap to hear").font(Figma.text(22))
                    }
                    .foregroundStyle(.white)
                    .padding(.top, 20)
                }
                .buttonStyle(FigmaKeyStyle(face: Figma.sky, lip: Figma.skyLip, depth: 14, width: 266, height: 266))
                .accessibilityLabel("Tap to hear the letter")
                .introTarget()
                .place(253, 451)

                tiles.frame(width: 450).id(round).place(711, 399)

                if answer == .wrong {
                    NoLivesLostNote().frame(width: 450).place(711, 770)
                }

                if answer == .correct && canGoOn {
                    CreamSuccessPanel(title: "Great listening!", subtitle: "That’s \(target).", action: nextTask)
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: answer)
        .animation(.easeInOut(duration: 0.25), value: canGoOn)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(isPresented: $goNext) { PicturePuzzleView() }
        .sensoryFeedback(.success, trigger: answer) { _, new in new == .correct }
        .onAppear(perform: openOnAnswer)
        .activityIntro($showIntro,
                       message: "Tap to hear, then pick the letter!",
                       voice: "Tap the big button to hear a letter. Then tap that letter.") {
            askQuestion()
        }
        .onDisappear {
            talkTimer?.cancel()
            nextStep?.cancel()
            VoicePack.shared.stop()
        }
    }

    /// The choices, two to a row.
    private var tiles: some View {
        let options = current.options
        return VStack(spacing: 16) {
            ForEach(Array(stride(from: 0, to: options.count, by: 2)), id: \.self) { start in
                HStack(spacing: 28) {
                    ForEach(options[start..<min(start + 2, options.count)], id: \.self) { choice in
                        Button { tap(choice) } label: {
                            CreamTile(letter: choice, state: state(for: choice))
                        }
                        .buttonStyle(PressScaleStyle())
                        .modifier(FigmaWobble(animatableData: choice == picked ? shake : 0))
                        .allowsHitTesting(answer != .correct)
                    }
                }
            }
        }
        .transition(.scale(scale: 0.9).combined(with: .opacity))
    }

    /// What the voice says, shown as the heading. Before the answer it never shows the letter.
    private var heading: String {
        switch answer {
        case .none: "Listen. Which letter is it?"
        case .correct: "Yes! That’s \(target)!"
        case .wrong: "Almost! Listen again."
        }
    }

    private func state(for choice: String) -> CreamTile.TileState {
        switch answer {
        case .correct: return choice == target ? .correct : .faded
        case .wrong where choice == picked: return .wrong
        default: return misses >= 2 && choice == target ? .hint : .normal
        }
    }

    /// Screens 08 and 09 open on a right or a wrong answer, without the intro.
    private func openOnAnswer() {
        guard let startWith else { return }
        showIntro = false
        if startWith == .right {
            answer = .correct
            canGoOn = true
        } else {
            answer = .wrong
            picked = current.options.first { $0 != target }
            misses = 1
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

    /// "Listen. Which letter is it?" and the letter. The letter is never written before the answer.
    private func askQuestion() {
        say(["vo_which_letter", "name_\(target)"])
    }

    /// "Yes! That's …". Next task comes only when it has been heard to the end.
    private func praise() {
        let seconds = say(["vo_yes_thats", "name_\(target)"])
        guard !canGoOn else { return }
        nextStep?.cancel()
        nextStep = Task {
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            withAnimation { canGoOn = true }
        }
    }

    private func hear() {
        guard !showIntro else { return }
        if answer == .correct { praise() } else { askQuestion() }
    }

    private func tap(_ choice: String) {
        guard answer != .correct, !showIntro else { return }
        if choice == target {
            PracticeLog.shared.record(correct: true, letter: target.first)
            answer = .correct
            praise()
        } else {
            picked = choice
            withAnimation(.linear(duration: 0.4)) { shake += 1 }
            // While the voice is talking, a wrong tap only wobbles: it doesn't restart the voice or count as a miss.
            guard !talking else { return }
            PracticeLog.shared.record(correct: false, letter: target.first)
            misses += 1
            answer = .wrong
            say(["sfx_wrong", "vo_almost_listen", "name_\(target)"])
        }
    }

    private func nextTask() {
        guard round < Self.rounds.count - 1 else {
            VoicePack.shared.stop()
            if let onFinish { onFinish() } else { goNext = true }
            return
        }
        answer = .none
        picked = nil
        misses = 0
        canGoOn = false
        withAnimation(.spring(duration: 0.5, bounce: 0.3)) { round += 1 }
        talkTimer?.cancel()
        talkTimer = Task {
            try? await Task.sleep(for: .seconds(0.5))
            guard !Task.isCancelled else { return }
            askQuestion()
        }
    }
}

/// A letter tile in the Figma look: cream on a beige lip; green when right, orange when wrong, glowing as a hint.
private struct CreamTile: View {
    enum TileState { case normal, correct, wrong, hint, faded }

    let letter: String
    let state: TileState

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 37, style: .continuous)
        Text(letter)
            .font(Figma.letter(96))
            .foregroundStyle(textColor)
            .frame(width: 211, height: 157)
            .background(shape.fill(faceColor))
            .overlay(shape.strokeBorder(borderColor, lineWidth: state == .hint ? 5 : 4))
            .background(shape.fill(lipColor).offset(y: state == .faded ? 0 : 9))
            .padding(.bottom, 9)
            .shadow(color: state == .hint ? Figma.hint.opacity(0.8) : .clear, radius: 16)
            .opacity(state == .faded ? 0.5 : 1)
            .contentShape(shape)
            .accessibilityLabel("Letter \(letter)")
    }

    private var faceColor: Color {
        switch state {
        case .correct: Figma.okTileFace
        case .wrong: Figma.oopsSoft
        default: Figma.creamFace
        }
    }

    private var borderColor: Color {
        switch state {
        case .correct: Figma.okTileLine
        case .wrong: Figma.oops
        case .hint: Figma.hint
        default: Figma.creamLine
        }
    }

    private var lipColor: Color {
        switch state {
        case .correct: Figma.okTileLip
        case .wrong: Figma.oops
        default: Figma.creamLine
        }
    }

    private var textColor: Color {
        switch state {
        case .correct: Figma.okTileLetter
        case .wrong: Figma.oops
        default: Figma.creamInk
        }
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { ListenMatchView() }
}

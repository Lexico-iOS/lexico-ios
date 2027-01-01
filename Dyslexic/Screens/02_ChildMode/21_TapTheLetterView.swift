import SwiftUI

/// 21 · Tap the Letter (warm-up game 1). The fox says a letter's name and the child touches that letter.
/// It is a check, not a lesson, so the screen never says right or wrong:
/// - The first question is "Touch the letter you hear!" and the letter. After any tap the fox just says the next
///   letter's name: no green tile, no shake, no praise, no hint.
/// - Each letter gets one answer, recorded in PracticeLog (right, or a miss against the letter that was asked).
/// - Replay says only the letter's name; the speaker in the pill says the whole question.
/// - Taps before the first question has been heard, and while the voice plays, are ignored, so every answer comes
///   after the child heard the letter.
/// Look: the team's Figma (frame 927:4325), see CommonElements.swift. Voices: VoicePack (recorded clips).
struct TapTheLetterView: View {
    /// How many letters to ask (nil: all 13).
    var rounds: Int? = nil
    var onFinish: (() -> Void)? = nil

    @State private var answered = 0
    @State private var finished = false
    @State private var talking = true          // true while the voice plays; before the first question too
    @State private var heardFirst = false      // the first question has been said to the end
    @State private var showIntro = true
    @State private var talkTimer: Task<Void, Never>?
    @State private var taps = 0

    /// The 13 letters on the board, in rows of 4, 5 and 4.
    private static let tiles: [Character] = Array("GBMDAFJKECHLI")
    /// The order the letters are asked in.
    private static let askOrder: [Character] = Array("DAMGKBECFJLHI")

    private var questions: [Character] {
        Array(Self.askOrder.prefix(max(1, min(rounds ?? Self.askOrder.count, Self.askOrder.count))))
    }
    private var target: Character { questions[min(answered, questions.count - 1)] }

    private var rows: [[Character]] {
        [Array(Self.tiles[0..<4]), Array(Self.tiles[4..<9]), Array(Self.tiles[9...])]
    }

    // The Figma look (frame 927:4325) on its 1366 × 1024 canvas: the grid is centred between the pill and the ground.
    private let tileWidth: CGFloat = 160
    private let tileHeight: CGFloat = 146
    private let gridCentre: CGFloat = 590
    private let gridTop: CGFloat = 338

    var body: some View {
        ZStack {
            LilacBackground()
            DesignCanvas {
                // The fox on its stage. There is no speech bubble: the pill at the top holds the line.
                Ellipse().fill(Figma.stage).frame(width: 411, height: 135).place(942, 890)
                Image("FoxMascot")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 411, height: 458, alignment: .bottom)
                    .place(942, 492)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)

                instructionPill.introTarget().place(293, 102)

                // Replay: says only the letter's name.
                Button(action: hearLetter) {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.clockwise").font(.system(size: 24, weight: .heavy))
                        Text("Replay")
                    }
                }
                .buttonStyle(LilacPillStyle(height: 68, padding: 28))
                .accessibilityLabel("Hear the letter again")
                .place(1142, 31)

                ForEach(Array(rows.enumerated()), id: \.offset) { rowIndex, row in
                    ForEach(Array(row.enumerated()), id: \.element) { column, letter in
                        Button { tap(letter) } label: {
                            LilacTile(letter: letter, width: tileWidth, height: tileHeight)
                        }
                        .buttonStyle(PressScaleStyle())
                        .allowsHitTesting(!finished)
                        .place(tileX(column, in: row.count), gridTop + CGFloat(rowIndex) * (tileHeight + 28))
                    }
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
        .activityIntro($showIntro,
                       message: "Listen, then tap the letter you hear!",
                       voice: "Listen to the letter. Then tap it on the board!") {
            askQuestion()
        }
        .onDisappear {
            talkTimer?.cancel()
            VoicePack.shared.stop()
        }
    }

    /// The left edge of a tile: each row is centred on the grid's centre line, 26 points between tiles.
    private func tileX(_ column: Int, in count: Int) -> CGFloat {
        let rowWidth = CGFloat(count) * tileWidth + CGFloat(count - 1) * 26
        return gridCentre - rowWidth / 2 + CGFloat(column) * (tileWidth + 26)
    }

    /// The white pill with the question. Its speaker says the whole question.
    private var instructionPill: some View {
        HStack(spacing: 30) {
            Button(action: askQuestion) {
                SpeakerGlyph(size: 44)
                    .frame(width: 112, height: 112)
                    .background(Circle().fill(Figma.speaker))
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityLabel("Hear it again")
            VStack(alignment: .leading, spacing: 0) {
                Text("Touch the letter").font(Figma.text(29, .regular))
                Text("you hear!").font(Figma.text(32, .bold))
            }
            .foregroundStyle(Figma.lilacInk)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
        }
        .padding(.leading, 28)
        .frame(width: 703, height: 135)
        .background(RoundedRectangle(cornerRadius: 66, style: .continuous).fill(.white.opacity(0.88)))
    }

    /// Plays clips in order and marks the voice as talking until they finish.
    private func say(_ clips: [String]) {
        let seconds = VoicePack.shared.say(clips)
        talking = true
        talkTimer?.cancel()
        talkTimer = Task {
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            talking = false
            heardFirst = true
        }
    }

    /// "Touch the letter you hear!" and the letter: the first question, and the speaker in the pill.
    private func askQuestion() {
        guard !finished else { return }
        say(["vo_touch_letter", name(target)])
    }

    /// Replay: only the letter's name. Before the first question it asks the whole question.
    private func hearLetter() {
        guard !finished, !showIntro else { return }
        if heardFirst {
            say([name(target)])
        } else {
            askQuestion()
        }
    }

    private func tap(_ letter: Character) {
        guard heardFirst, !talking, !finished else { return }
        taps += 1
        PracticeLog.shared.record(correct: letter == target, letter: target)
        answered += 1
        if answered == questions.count {
            finished = true
            Task {
                try? await Task.sleep(for: .seconds(0.4))
                onFinish?()
            }
        } else {
            say([name(target)])
        }
    }

    private func name(_ letter: Character) -> String { "name_\(letter.lowercased())" }
}

/// A letter tile in the Figma look: cream with a lilac border and a purple capital.
private struct LilacTile: View {
    let letter: Character
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 36, style: .continuous)
        Text(String(letter))
            .font(Figma.letter(96))
            .foregroundStyle(Figma.tileLetter)
            .frame(width: width, height: height)
            .background(shape.fill(Figma.tileFace))
            .overlay(shape.strokeBorder(Figma.tileBorder, lineWidth: 3))
            .contentShape(shape)
            .accessibilityLabel("Letter \(String(letter))")
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { TapTheLetterView() }
}

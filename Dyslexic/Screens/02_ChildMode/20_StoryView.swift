// 20 · Story – Danny and the Dog
// Figma: Frame 14 (page "version 2")
//
// A short read-along story for the letter D.
// • "Read to me" reads the whole story aloud. As the voice moves, the word it is saying gets a
//   soft highlight that glides from word to word (visible, but calm).
// • Tapping any word says just that word.
// • Words starting with the letter of the day (D) are gold and underlined, as in Figma.
// • "Next" goes on to the "You learned D!" screen.
//
// ANIMATION: the dog in the "MEET DANNY" card is a Lottie animation slot.
// Drop `danny_dog.json` into `Dyslexic/Resources/Animations/` and add the Lottie package
// (see `LottieSlot.swift`). Until then a friendly stand-in is shown.

import SwiftUI

struct StoryView: View {
    /// Called by "Next" (used by the learning journey). Without it, Next opens Letter Intro.
    var onFinish: (() -> Void)? = nil

    @State private var speech = SpeechService.shared
    @State private var showIntro = true
    @Namespace private var highlight
    @Environment(\.dismiss) private var dismiss

    private let story = StoryPage(
        label: "STORY TIME · LETTER D",
        title: "Danny and the Dog",
        letter: "d",
        animationName: "danny_dog",
        text: "Danny is a dog. Danny is a daring dog. Danny likes to dig."
    )

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width / 1366, geo.size.height / 1024) * 1.05
            ZStack {
                StoryBackground(scale: s)

                VStack(alignment: .leading, spacing: 26 * s) {
                    header(s)
                    HStack(spacing: 40 * s) {
                        meetCard(s)
                        readAlongCard(s)
                    }
                    .frame(maxHeight: .infinity)
                }
                .padding(.horizontal, 46 * s)
                .padding(.top, 24 * s)
                .padding(.bottom, 52 * s)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task { speech.prefetch(story.words) }
        .activityIntro($showIntro,
                       message: "Tap here to hear the story!",
                       voice: "Let's read a story about Danny the dog. Tap Read to me to listen, or tap any word.",
                       icon: "book.fill") {}
        .onDisappear { speech.stop() }
    }

    // MARK: - Header

    private func header(_ s: CGFloat) -> some View {
        HStack(spacing: 18 * s) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: TextSize.scaled(22 * s), weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 58 * s, height: 58 * s)
                    .background(RoundedRectangle(cornerRadius: 18 * s, style: .continuous).fill(.white))
                    .overlay(RoundedRectangle(cornerRadius: 18 * s, style: .continuous).strokeBorder(Palette.border, lineWidth: 1.5 * s))
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Back")

            VStack(alignment: .leading, spacing: 4 * s) {
                Text(story.label)
                    .font(.system(size: TextSize.scaled(13 * s), weight: .heavy, design: .rounded))
                    .tracking(1 * s)
                    .foregroundStyle(Palette.label)
                Text(story.title)
                    .font(.system(size: TextSize.scaled(30 * s), weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.ink)
            }
        }
    }

    // MARK: - "Meet Danny" card (Lottie slot)

    private func meetCard(_ s: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("MEET DANNY")
                .font(.system(size: TextSize.scaled(13 * s), weight: .heavy, design: .rounded))
                .tracking(1 * s)
                .foregroundStyle(Palette.meetLabel)
                .padding(24 * s)

            Spacer(minLength: 0)

            // ⬇︎ LOTTIE ANIMATION GOES HERE (danny_dog.json) ⬇︎
            LottieSlot(name: story.animationName) {
                Text("🐕")
                    .font(.system(size: TextSize.scaled(190 * s)))
                    .accessibilityHidden(true)
            }
            .frame(width: 330 * s, height: 330 * s)
            .padding(36 * s)
            .background(Circle().fill(.white.opacity(0.9)))
            .shadow(color: Palette.meetShadow.opacity(0.25), radius: 20 * s, y: 8 * s)
            .frame(maxWidth: .infinity)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 34 * s, style: .continuous)
                .fill(LinearGradient(colors: [Palette.meetTop, Palette.meetBottom], startPoint: .top, endPoint: .bottom))
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Meet Danny the dog")
    }

    // MARK: - Read-along card

    private func readAlongCard(_ s: CGFloat) -> some View {
        let words = story.words
        return VStack(alignment: .leading, spacing: 0) {
            Text("READ ALONG")
                .font(.system(size: TextSize.scaled(12 * s), weight: .heavy, design: .rounded))
                .tracking(1 * s)
                .foregroundStyle(Palette.tagText)
                .padding(.horizontal, 14 * s)
                .padding(.vertical, 7 * s)
                .background(Capsule().fill(Palette.tagBackground))
                .padding(.bottom, 30 * s)

            FlowLayout(spacing: 16 * s, lineSpacing: 22 * s) {
                ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                    StoryWord(
                        text: word,
                        isLetterWord: story.startsWithLetter(word),
                        isSpoken: speech.currentWordIndex == index,
                        highlight: highlight,
                        scale: s
                    ) {
                        withAnimation(.spring(duration: 0.3, bounce: 0.2)) {
                            speech.say(word: index, in: words)
                        }
                    }
                }
            }
            .animation(.spring(duration: 0.32, bounce: 0.15), value: speech.currentWordIndex)

            HStack(spacing: 8 * s) {
                Image(systemName: "hand.tap.fill")
                    .font(.system(size: TextSize.scaled(18 * s)))
                Text("Tap any word to hear it")
                    .font(.system(size: TextSize.scaled(17 * s), weight: .medium, design: .rounded))
            }
            .foregroundStyle(Palette.hint)
            .padding(.top, 26 * s)

            Spacer(minLength: 20 * s)

            HStack(spacing: 18 * s) {
                Button(action: toggleReading) {
                    Label(speech.isReading ? "Stop" : "Read to me",
                          systemImage: speech.isReading ? "stop.fill" : "speaker.wave.2.fill")
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(ChunkyButton(top: Palette.readTop, bottom: Palette.readBottom, edge: Palette.readEdge, scale: s))
                .introTarget()
                .accessibilityHint("Reads the story out loud")

                Group {
                    if let onFinish {
                        Button {
                            speech.stop()
                            onFinish()
                        } label: {
                            HStack(spacing: 14 * s) {
                                Text("Next")
                                Image(systemName: "chevron.right")
                            }
                        }
                    } else {
                        NavigationLink {
                            LetterIntroView()
                        } label: {
                            HStack(spacing: 14 * s) {
                                Text("Next")
                                Image(systemName: "chevron.right")
                            }
                        }
                        .simultaneousGesture(TapGesture().onEnded { speech.stop() })
                    }
                }
                .buttonStyle(ChunkyButton(top: Palette.nextTop, bottom: Palette.nextBottom, edge: Palette.nextEdge, scale: s))
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(34 * s)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 34 * s, style: .continuous)
                .fill(Palette.card)
                .overlay(RoundedRectangle(cornerRadius: 34 * s, style: .continuous).strokeBorder(Palette.border, lineWidth: 1.5 * s))
                .shadow(color: .black.opacity(0.04), radius: 16 * s, y: 6 * s)
        )
    }

    private func toggleReading() {
        if speech.isReading {
            speech.stop()
        } else {
            speech.read(story.words)
        }
    }
}

// MARK: - Story data

private struct StoryPage {
    let label: String
    let title: String
    /// The letter of the day; words starting with it are gold and underlined.
    let letter: Character
    let animationName: String
    let text: String

    var words: [String] { text.split(separator: " ").map(String.init) }

    func startsWithLetter(_ word: String) -> Bool {
        word.lowercased().first == letter
    }
}

// MARK: - A word in the story

/// One tappable word. The word the voice is saying gets a soft blue pill behind it that glides
/// from word to word, and the word lifts very slightly. Clear, but not loud.
private struct StoryWord: View {
    let text: String
    let isLetterWord: Bool
    let isSpoken: Bool
    let highlight: Namespace.ID
    let scale: CGFloat
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(text)
                .font(.system(size: TextSize.scaled(44 * scale), weight: .bold, design: .rounded))
                .tracking(0.6 * scale)
                .foregroundStyle(isLetterWord ? Palette.letterWord : Palette.ink)
                .underline(isLetterWord, color: Palette.letterWord.opacity(0.7))
                .padding(.horizontal, 10 * scale)
                .padding(.vertical, 4 * scale)
                .background {
                    if isSpoken {
                        RoundedRectangle(cornerRadius: 14 * scale, style: .continuous)
                            .fill(Palette.spoken)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14 * scale, style: .continuous)
                                    .strokeBorder(Palette.spokenRim, lineWidth: 2 * scale)
                            )
                            .matchedGeometryEffect(id: "spokenWord", in: highlight)
                    }
                }
                .scaleEffect(isSpoken ? 1.05 : 1)
                .fixedSize()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(text.trimmingCharacters(in: .punctuationCharacters))
        .accessibilityHint("Tap to hear this word")
    }
}

/// Lays words out left to right, wrapping onto new lines like a paragraph.
private struct FlowLayout: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.reduce(0) { $0 + $1.height } + lineSpacing * CGFloat(max(rows.count - 1, 0))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: .unspecified)
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = rows[rows.count - 1].indices.isEmpty ? size.width : rows[rows.count - 1].width + spacing + size.width
            if needed > width && !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            var row = rows[rows.count - 1]
            row.width = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
            rows[rows.count - 1] = row
        }
        return rows
    }
}

// MARK: - Buttons

/// The chunky, slightly 3D buttons from Figma: a coloured top and a darker edge underneath
/// that the button "presses into".
private struct ChunkyButton: ButtonStyle {
    let top: Color
    let bottom: Color
    let edge: Color
    let scale: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .font(.system(size: TextSize.scaled(22 * scale), weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: 250 * scale, height: 78 * scale)
            .background(
                RoundedRectangle(cornerRadius: 24 * scale, style: .continuous)
                    .fill(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom))
            )
            .offset(y: pressed ? 5 * scale : 0)
            .background(
                RoundedRectangle(cornerRadius: 24 * scale, style: .continuous)
                    .fill(edge)
                    .offset(y: 6 * scale)
            )
            .animation(.spring(duration: 0.18, bounce: 0.3), value: pressed)
    }
}

private struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(duration: 0.22, bounce: 0.45), value: configuration.isPressed)
    }
}

// MARK: - Background

private struct StoryBackground: View {
    let scale: CGFloat

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Palette.background
                Circle()
                    .fill(Palette.glowWarm)
                    .frame(width: 360 * scale)
                    .position(x: geo.size.width * 0.93, y: geo.size.height * 0.08)
                Circle()
                    .fill(Palette.glowGreen)
                    .frame(width: 300 * scale)
                    .position(x: geo.size.width * 0.07, y: geo.size.height * 0.95)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

// MARK: - Styling

private enum Palette {
    static let background = Color(hex: 0xFBF7EB)
    static let glowWarm = Color(hex: 0xF5EEDA)
    static let glowGreen = Color(hex: 0xE6F1DE)
    static let ink = Color(hex: 0x2F2B25)
    static let label = Color(hex: 0x8B8577)
    static let border = Color(hex: 0xECE5D5)
    static let card = Color(hex: 0xFFFDF6)
    static let hint = Color(hex: 0x6F6A60)

    static let meetTop = Color(hex: 0xFCF1C9)
    static let meetBottom = Color(hex: 0xF8E3A2)
    static let meetLabel = Color(hex: 0x9C8A55)
    static let meetShadow = Color(hex: 0xC9A84E)

    static let tagBackground = Color(hex: 0xE3F2E4)
    static let tagText = Color(hex: 0x4E9A62)

    /// Words starting with the letter of the day.
    static let letterWord = Color(hex: 0xD49A1E)
    /// Soft highlight behind the word the voice is saying.
    static let spoken = Color(hex: 0xDDEBFB)
    static let spokenRim = Color(hex: 0xA9C9EF)

    static let readTop = Color(hex: 0x76AEEA)
    static let readBottom = Color(hex: 0x5596DC)
    static let readEdge = Color(hex: 0x3F78B8)
    static let nextTop = Color(hex: 0x8CC56E)
    static let nextBottom = Color(hex: 0x6FAF55)
    static let nextEdge = Color(hex: 0x558E40)
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { StoryView() }
}

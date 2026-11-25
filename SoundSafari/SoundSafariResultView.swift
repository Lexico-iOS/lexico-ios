import SwiftUI

struct SoundSafariResultView: View {
    let totalLetters: Int
    let correctCount: Int
    let incorrectCount: Int
    let mistakes: [SoundSafariAttempt]
    let onContinue: () -> Void
    let onRestart: () -> Void

    private var encouragingMessage: String {
        guard totalLetters > 0 else { return "Great exploring!" }
        let ratio = Double(correctCount) / Double(totalLetters)
        switch ratio {
        case 1: return "Perfect safari! You know every letter sound!"
        case 0.8...: return "Amazing job, explorer! You're a letter-sound champion!"
        case 0.5...: return "Great effort! Every safari makes you stronger!"
        default: return "Well done for finishing! Let's keep practising together!"
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                Circle()
                    .fill(SafariTheme.foxYellow)
                    .frame(width: 96, height: 96)
                    .overlay(Image(systemName: "star.fill")
                        .font(.system(size: 44, weight: .bold))
                        .foregroundColor(.white))
                    .shadow(color: SafariTheme.foxYellow.opacity(0.5), radius: 12, y: 6)

                Text("Safari Complete!")
                    .font(.system(size: 40, weight: .heavy, design: .rounded))
                    .foregroundColor(SafariTheme.titlePurple)

                Text(encouragingMessage)
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                    .foregroundColor(SafariTheme.bodyPurple)
                    .multilineTextAlignment(.center)

                HStack(spacing: 18) {
                    statTile(title: "Total letters", value: totalLetters, color: SafariTheme.micPurpleDark)
                    statTile(title: "Correct", value: correctCount, color: SafariTheme.correctGreen)
                    statTile(title: "Incorrect", value: incorrectCount, color: SafariTheme.incorrectOrange)
                }

                mistakesCard

                HStack(spacing: 18) {
                    Button(action: onRestart) {
                        Label("Restart Assessment", systemImage: "arrow.counterclockwise")
                            .font(.system(size: 19, weight: .bold, design: .rounded))
                            .foregroundColor(SafariTheme.micPurpleDark)
                            .frame(maxWidth: .infinity, minHeight: 58)
                            .background(RoundedRectangle(cornerRadius: 20).fill(Color.white))
                            .overlay(RoundedRectangle(cornerRadius: 20).stroke(SafariTheme.micPurple, lineWidth: 2.5))
                    }
                    .buttonStyle(.plain)

                    Button(action: onContinue) {
                        Label("Continue", systemImage: "arrow.right")
                            .font(.system(size: 19, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity, minHeight: 58)
                            .background(RoundedRectangle(cornerRadius: 20).fill(SafariTheme.micPurple))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(36)
            .frame(maxWidth: 820)
            .frame(maxWidth: .infinity)
        }
    }

    private func statTile(title: String, value: Int, color: Color) -> some View {
        VStack(spacing: 6) {
            Text("\(value)")
                .font(.system(size: 44, weight: .heavy, design: .rounded))
                .foregroundColor(color)
                .monospacedDigit()
            Text(title)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(SafariTheme.bodyPurple)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background(RoundedRectangle(cornerRadius: 24).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(SafariTheme.cardBorder, lineWidth: 2))
    }

    private var mistakesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Mistake details")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundColor(SafariTheme.titlePurple)

            if mistakes.isEmpty {
                Text("No mistakes. Every letter was spot on! 🎉")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .foregroundColor(SafariTheme.correctGreen)
            } else {
                HStack {
                    headerCell("Word")
                    headerCell("Expected Letter")
                    headerCell("Detected Letter")
                    headerCell("Heard")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 12).fill(SafariTheme.lavender))

                ForEach(mistakes) { attempt in
                    HStack {
                        rowCell(attempt.word, weight: .bold)
                        rowCell(attempt.expectedLetter, color: SafariTheme.correctGreen, weight: .heavy)
                        rowCell(attempt.detectedLetter, color: SafariTheme.incorrectOrange, weight: .heavy)
                        rowCell("“\(attempt.recognizedText)”", weight: .medium)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    Divider()
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 26).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 26).stroke(SafariTheme.cardBorder, lineWidth: 2))
    }

    private func headerCell(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 15, weight: .bold, design: .rounded))
            .foregroundColor(SafariTheme.titlePurple)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func rowCell(_ text: String, color: Color = SafariTheme.bodyPurple, weight: Font.Weight) -> some View {
        Text(text)
            .font(.system(size: 17, weight: weight, design: .rounded))
            .foregroundColor(color)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

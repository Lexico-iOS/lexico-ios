import SwiftUI
import UIKit

struct SoundSafariView: View {
    @StateObject private var viewModel = SoundSafariViewModel()
    private let onContinue: () -> Void

    init(onContinue: @escaping () -> Void = {}) {
        self.onContinue = onContinue
    }

    var body: some View {
        ZStack {
            SafariBackground()
            if viewModel.isCompleted {
                SoundSafariResultView(totalLetters: viewModel.totalLetters,
                                      correctCount: viewModel.correctCount,
                                      incorrectCount: viewModel.incorrectCount,
                                      mistakes: viewModel.incorrectAttempts,
                                      onContinue: { onContinue() },
                                      onRestart: { viewModel.restart() })
                    .transition(.opacity)
            } else {
                assessmentContent.transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: viewModel.isCompleted)
        .onAppear { viewModel.onAppear() }
        .onDisappear { viewModel.onDisappear() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            viewModel.handleAppBackgrounded()
        }
    }

    // MARK: - Layout
    private var assessmentContent: some View {
        VStack(spacing: 18) {
            header
            instructionBanner.frame(maxWidth: 760)
            sentenceCard.frame(maxWidth: 920)
            micCard.frame(maxWidth: 600)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 32)
        .padding(.top, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .bottomTrailing) {
            SafariMascotView()
                .frame(width: 160, height: 270)
                .padding(.trailing, 16)
                .allowsHitTesting(false)
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            Text("Sound Safari")
                .font(.system(size: 40, weight: .heavy, design: .rounded))
                .foregroundColor(SafariTheme.titlePurple)
            Text("Say the sound of each letter in the highlighted word")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundColor(SafariTheme.bodyPurple)
        }
    }

    private var instructionBanner: some View {
        HStack(spacing: 16) {
            Circle()
                .fill(SafariTheme.lavender)
                .frame(width: 52, height: 52)
                .overlay(Image(systemName: "music.note")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(SafariTheme.micPurpleDark))

            VStack(spacing: 6) {
                Text(viewModel.instructionTitle)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundColor(SafariTheme.titlePurple)
                letterSequence
            }
            .frame(maxWidth: .infinity)

            Color.clear.frame(width: 52, height: 52)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 26).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 26).stroke(SafariTheme.bannerBlue, lineWidth: 3))
    }

    private var letterSequence: some View {
        HStack(spacing: 6) {
            Text("Say each letter sound:")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundColor(SafariTheme.bodyPurple)
            if let word = viewModel.currentWord, let target = viewModel.currentTarget {
                ForEach(Array(word.letters.enumerated()), id: \.offset) { index, letter in
                    let isActive = index == target.letterIndex
                    Text(letter)
                        .font(.system(size: isActive ? 21 : 17, weight: isActive ? .heavy : .semibold, design: .rounded))
                        .foregroundColor(isActive ? .white : (index < target.letterIndex ? SafariTheme.upcomingGray : SafariTheme.bodyPurple))
                        .padding(.horizontal, isActive ? 8 : 2)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(isActive ? SafariTheme.micPurple : Color.clear))
                    if index < word.letters.count - 1 {
                        Text("→")
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundColor(SafariTheme.softPurple)
                    }
                }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: viewModel.currentTargetIndex)
    }

    private var sentenceCard: some View {
        VStack(spacing: 18) {
            Text("READ THE SENTENCE")
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .tracking(1)
                .foregroundColor(SafariTheme.softPurple)

            FlowLayout(horizontalSpacing: 34, verticalSpacing: 30) {
                ForEach(viewModel.words) { word in
                    SentenceWordView(word: word,
                                     state: viewModel.wordState(for: word),
                                     activeLetterIndex: viewModel.currentTarget?.letterIndex,
                                     totalWords: viewModel.words.count)
                }
            }
            .padding(.bottom, 6)

            progressIndicator
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 22)
        .background(RoundedRectangle(cornerRadius: 30).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 30).stroke(SafariTheme.cardBorder, lineWidth: 2))
    }

    private var progressIndicator: some View {
        HStack(spacing: 14) {
            if let target = viewModel.currentTarget, let word = viewModel.currentWord {
                Text("LETTER \(target.letter) · \(target.letterIndex + 1) OF \(word.letters.count)")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(SafariTheme.titlePurple)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(SafariTheme.lavender))
            }
            ProgressView(value: viewModel.progress)
                .tint(SafariTheme.micPurple)
                .frame(maxWidth: 320)
            Text("\(min(viewModel.attempts.count + 1, viewModel.totalLetters))/\(viewModel.totalLetters)")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(SafariTheme.softPurple)
                .monospacedDigit()
        }
    }

    private var micCard: some View {
        HStack(spacing: 26) {
            VStack(spacing: 6) {
                Text("Your turn!")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundColor(SafariTheme.titlePurple)
                Text(viewModel.micPrompt)
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundColor(SafariTheme.bodyPurple)
                    .multilineTextAlignment(.center)

                if let error = viewModel.permissionError {
                    Text(error)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundColor(SafariTheme.incorrectOrange)
                        .multilineTextAlignment(.center)
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(SafariTheme.micPurpleDark)
                } else if !viewModel.helperMessage.isEmpty {
                    Text(viewModel.helperMessage)
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundColor(SafariTheme.softPurple)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)

            MicButton(state: viewModel.micState) { viewModel.micTapped() }
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 30).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 30).stroke(SafariTheme.cardBorder, lineWidth: 2))
    }
}

// MARK: - Word view (generated per word)
struct SentenceWordView: View {
    let word: SentenceWord
    let state: WordState
    let activeLetterIndex: Int?
    let totalWords: Int

    var body: some View {
        Group {
            if state == .active {
                activeWord
            } else {
                Text(word.displayText)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundColor(state == .completed ? SafariTheme.softPurple : SafariTheme.upcomingGray)
            }
        }
        .frame(minHeight: 84)
        .overlay(alignment: .bottom) {
            if state == .active {
                Text("CURRENT WORD \(word.id + 1)/\(totalWords)")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(SafariTheme.titlePurple)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(SafariTheme.lavender))
                    .fixedSize()
                    .offset(y: 26)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.75), value: state)
    }

    private var activeWord: some View {
        HStack(spacing: 4) {
            ForEach(Array(word.letters.enumerated()), id: \.offset) { index, letter in
                let isActive = index == activeLetterIndex
                let isDone = (activeLetterIndex ?? 0) > index
                Text(letter)
                    .font(.system(size: 48, weight: .heavy, design: .rounded))
                    .foregroundColor(isActive ? .white : (isDone ? SafariTheme.titlePurple.opacity(0.4) : SafariTheme.titlePurple))
                    .frame(minWidth: 44)
                    .padding(.horizontal, 6)
                    .background(RoundedRectangle(cornerRadius: 14).fill(isActive ? SafariTheme.micPurple : Color.clear))
                    .scaleEffect(isActive ? 1.08 : 1)
                    .animation(.spring(response: 0.35, dampingFraction: 0.6), value: isActive)
            }
            if !word.trailingPunctuation.isEmpty {
                Text(word.trailingPunctuation)
                    .font(.system(size: 40, weight: .heavy, design: .rounded))
                    .foregroundColor(SafariTheme.titlePurple.opacity(0.5))
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 22)
                .fill(LinearGradient(colors: [SafariTheme.yellowTop, SafariTheme.yellowBottom],
                                     startPoint: .top, endPoint: .bottom))
        )
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(SafariTheme.yellowBorder, lineWidth: 3))
        .background(
            RoundedRectangle(cornerRadius: 22)
                .fill(SafariTheme.lavender)
                .offset(y: 7)
        )
        .shadow(color: SafariTheme.yellowBorder.opacity(0.35), radius: 10, y: 4)
    }
}

import SwiftUI

/// The whole child journey, in the order from Figma:
///
/// Warm-up
///   1. Tap the Letter (Frame 117) — three letters
///   2. Truck letter game — collect all eight letters
///   3. Sound Safari (Frames 120 → 121)
///   4. Listen & Write (Group 169)
/// Then the Learning Path (Frame 126). Tapping D starts the D lesson:
///   5. Short letter-D video (Danny the dog, big D and little d), then the story
///      "Danny and the Dog" (Frame 14)
///   6. Letter Intro (Frame 104)
///   7. Listen & Match (Frame 18, right 63 / wrong 19)
///   8. Picture Puzzle (Frame 20, right 29 / wrong 65)
///   9. Bubble Pop
///  10. Writing pad for D
///  11. You learned D! (Frame 125) → back to the map, where D is now done.
///
/// Every activity opens with a short spoken explanation and a spotlight on what to look at.
///
/// Back buttons: the first game and the map go back out of the journey (`onExit`, e.g. to
/// "Who's using?"); the other warm-up games go back one game. The lesson screens have their own.
struct LearningJourneyView: View {
    /// Leaves the journey (from the first game or the map). Nil = no back button there.
    var onExit: (() -> Void)? = nil

    enum Phase { case warmUp, map }
    enum WarmUpStep: Hashable { case truck, soundSafari, listenWrite }
    enum LessonStep: Hashable {
        case story(run: Int), letterIntro, listenMatch, picturePuzzle, bubblePop, writing, complete
    }

    @State private var phase: Phase = .warmUp
    @State private var warmUpPath: [WarmUpStep] = []
    @State private var lessonPath: [LessonStep] = []
    @State private var run = 0
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        journey
            // Count real learning time (Dashboard "Learning today", streak): only while this
            // journey is open and the app is in front.
            .onAppear { LearningTime.shared.start() }
            .onDisappear { LearningTime.shared.stop() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { LearningTime.shared.start() } else { LearningTime.shared.stop() }
            }
    }

    private var journey: some View {
        ZStack {
            switch phase {
            case .warmUp:
                NavigationStack(path: $warmUpPath) {
                    TapTheLetterView(rounds: 3) { warmUpPath.append(.truck) }
                        .cornerBackButton(onExit)
                        .navigationDestination(for: WarmUpStep.self) { step in
                            Group {
                                switch step {
                                case .truck:
                                    TruckGameView { warmUpPath.append(.soundSafari) }
                                case .soundSafari:
                                    SoundSafariStartView(onFinish: { warmUpPath.append(.listenWrite) })
                                case .listenWrite:
                                    ListenWriteView {
                                        withAnimation(.easeInOut(duration: 0.5)) { phase = .map }
                                    }
                                }
                            }
                            .toolbar(.hidden, for: .navigationBar)
                            .cornerBackButton { if !warmUpPath.isEmpty { warmUpPath.removeLast() } }
                        }
                }
                .transition(.opacity)

            case .map:
                NavigationStack(path: $lessonPath) {
                    LearningPathView(onStartLetter: { _ in
                        run += 1
                        lessonPath = [.story(run: run)]
                    }, onBack: onExit)
                    .navigationDestination(for: LessonStep.self) { step in
                        lessonScreen(step)
                    }
                }
                .transition(.opacity)
            }
        }
    }

    @ViewBuilder
    private func lessonScreen(_ step: LessonStep) -> some View {
        switch step {
        case .story:
            PlayVideoFirst(video: "letter-d") {
                StoryView { lessonPath.append(.letterIntro) }
            }
        case .letterIntro:
            LetterIntroView { lessonPath.append(.listenMatch) }
        case .listenMatch:
            ListenMatchView(onFinish: { lessonPath.append(.picturePuzzle) })
        case .picturePuzzle:
            PicturePuzzleView(onFinish: { lessonPath.append(.bubblePop) })
        case .bubblePop:
            BubblePopView { lessonPath.append(.writing) }
        case .writing:
            WritingPadView(guideLetter: "D") { lessonPath.append(.complete) }
        case .complete:
            LetterCompleteView(
                onTryAgain: {
                    run += 1
                    lessonPath = [.story(run: run)]
                },
                onContinue: { lessonPath = [] }
            )
        }
    }
}

#Preview(traits: .landscapeLeft) {
    LearningJourneyView()
}

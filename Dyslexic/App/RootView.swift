import SwiftUI

/// Screen index so every screen can be opened while building. The app itself now starts at
/// AppFlow (Sign In → Who's using? → child or parent); put RootView() in DyslexicApp to use this.
struct RootView: View {
    @State private var showJourney = false
    /// Changing this rebuilds the list, closing every screen opened from it.
    @State private var stackID = UUID()

    var body: some View {
        NavigationStack {
            List {
                Section("Journey") {
                    Button("▶︎ Full learning journey (117 → Truck → Sound Safari → Listen & Write → Map → D lesson)") {
                        showJourney = true
                    }
                }
                Section("Auth") {
                    NavigationLink("01 · Sign In") { SignInView(model: LXAuthModel(), onSignedIn: {}) }
                    NavigationLink("02 · Create Account") { CreateAccountView(model: LXAuthModel(), onCreated: {}, onSignIn: {}) }
                    NavigationLink("03 · Who's Using?") { WhoIsUsingView(model: LXAuthModel(), onParent: {}, onChild: {}, onSignOut: {}) }
                }
                Section("ChildMode") {
                    NavigationLink("04 · Learning Path") { LearningPathView() }
                    NavigationLink("05 · Learning Path – Progress") { LearningPathProgressView() }
                    NavigationLink("06 · Letter Intro") { LetterIntroView() }
                    NavigationLink("07 · Listen & Match") { ListenMatchView() }
                    NavigationLink("08 · Listen & Match – Correct") { ListenMatchCorrectView() }
                    NavigationLink("09 · Listen & Match – Wrong") { ListenMatchWrongView() }
                    NavigationLink("10 · Picture Puzzle") { PicturePuzzleView() }
                    NavigationLink("11 · Picture Puzzle – Correct") { PicturePuzzleCorrectView() }
                    NavigationLink("12 · Picture Puzzle – Wrong") { PicturePuzzleWrongView() }
                    NavigationLink("13 · Bubble Pop") { BubblePopView() }
                    NavigationLink("14 · Writing Pad") { WritingPadView() }
                    NavigationLink("15 · Tracing – Single Dotted") { TracingSingleDottedView() }
                    NavigationLink("16 · Tracing – Single Done") { TracingSingleDoneView() }
                    NavigationLink("17 · Tracing – Row Dotted") { TracingRowDottedView() }
                    NavigationLink("18 · Tracing – Row Done") { TracingRowDoneView() }
                    NavigationLink("19 · Letter Complete") { LetterCompleteView() }
                    NavigationLink("20 · Story – Danny and the Dog") { StoryView() }
                    NavigationLink("21 · Tap the Letter") { TapTheLetterView() }
                    NavigationLink("22 · Truck Letter Game") { TruckGameView() }
                    NavigationLink("23 · Listen & Write") { ListenWriteView() }
                    NavigationLink("24 · Sound Safari – Start") { SoundSafariStartView() }
                    NavigationLink("25 · Sound Safari – End") { SoundSafariEndView() }
                    NavigationLink("26 · Child Profile") { ChildProfileView() }
                }
                Section("ParentMode") {
                    NavigationLink("27 · Parent Access") { ParentAccessView() }
                    NavigationLink("28 · Parent Sidebar") { ParentSidebarView() }
                    NavigationLink("29 · Dashboard") { DashboardView() }
                    NavigationLink("30 · Units") { UnitsView() }
                    NavigationLink("31 · Activities for Parents") { ActivitiesView() }
                    NavigationLink("32 · Activity Detail") { ActivityDetailView() }
                    NavigationLink("33 · Feedback Thanks") { FeedbackThanksView() }
                    NavigationLink("34 · Settings") { SettingsView() }
                    NavigationLink("35 · Settings – Font Dropdown") { SettingsFontDropdownView() }
                }
            }
            .navigationTitle("Dyslexic – Screens")
            .fullScreenCover(isPresented: $showJourney) {
                LearningJourneyView(onExit: { showJourney = false })
                    // Small button to come back to this list (for building and testing).
                    .overlay(alignment: .bottomLeading) {
                        Button { showJourney = false } label: {
                            Label("Screens", systemImage: "list.bullet")
                                .font(.system(size: TextSize.scaled(13), weight: .semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                        .padding(12)
                    }
            }
        }
        .id(stackID)
        // "View Screens" (e.g. on Parent Access) comes back to this list from anywhere.
        .environment(\.showScreens) {
            showJourney = false
            stackID = UUID()
        }
    }
}

extension EnvironmentValues {
    /// Goes back to the screen list (set by `RootView`).
    @Entry var showScreens: (() -> Void)? = nil
}

#Preview {
    RootView()
}

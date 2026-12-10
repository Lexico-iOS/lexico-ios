import SwiftUI

/// Where the app starts:
///
///   01 Sign In (test account, see TestAccount in 01_SignInView.swift)
///     → 03 Who's using?
///         • I'm a Child  → LearningJourneyView: the assessment games first, then the map and lessons
///         • I'm a Parent → 27 Parent Access (parent login, see AuthService) → 28 parent area
///                          (Dashboard, Units, Activities, Settings)
///
/// Every step has a way back: Sign out on "Who's using?", Back on Parent Access, a back button on
/// the child's first game and on the map, and in the parent area "Switch to Child Mode" and
/// Settings → "Lock Parent Mode" (both go to the child's side).
/// Sign-up (02 Create Account) is switched off for now.
///
/// Each step is its own screen (not pushed on one navigation stack), because the child journey
/// has navigation stacks of its own.
struct AppFlow: View {
    private enum Stage: Equatable { case signIn, whoIsUsing, child, parentAccess }

    @State private var stage: Stage = .signIn
    @State private var auth = LXAuthModel()

    var body: some View {
        ZStack {
            switch stage {
            case .signIn:
                SignInView(model: auth, onSignedIn: { go(.whoIsUsing) })
                    .transition(.opacity)
            case .whoIsUsing:
                WhoIsUsingView(model: auth,
                               onParent: { go(.parentAccess) },
                               onChild: { go(.child) },
                               onSignOut: signOut)
                    .transition(.opacity)
            case .child:
                LearningJourneyView(onExit: { go(.whoIsUsing) })
                    .transition(.opacity)
            case .parentAccess:
                // The login opens the parent area itself once the password is right.
                ParentAccessView(onExit: { go(.child) }, onBack: { go(.whoIsUsing) })
                    .transition(.opacity)
            }
        }
        .tint(LX.green)
        .preferredColorScheme(.light)
        .statusBarHidden(true)   // no clock, date or battery over the app
    }

    private func signOut() {
        auth.signOut()
        go(.signIn)
    }

    private func go(_ next: Stage) {
        SpeechService.shared.stop()
        withAnimation(.easeInOut(duration: 0.35)) { stage = next }
    }
}

#Preview(traits: .landscapeLeft) {
    AppFlow()
}

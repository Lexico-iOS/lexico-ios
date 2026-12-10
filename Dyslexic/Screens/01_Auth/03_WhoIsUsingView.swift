// 03 · Who's Using?
// Figma: Frame 71 (page "version 2")
//
// Title "Who's using?" and two big cards:
// • I'm a Parent -> Parent Access (27: parent password, Figma Frame 110) -> parent area
// • I'm a Child  -> the child journey, starting with the assessment games
// "‹ Sign out" (top left) goes back to Sign In. The speaker reads the screen aloud.

import SwiftUI

struct WhoIsUsingView: View {
    let model: LXAuthModel
    var onParent: () -> Void
    var onChild: () -> Void
    var onSignOut: () -> Void

    private let spoken = "Who's using Lexico? If you are the child, tap I'm a Child to play letter games and stories."

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width > 760
            ScrollView {
                VStack(alignment: .leading, spacing: wide ? 44 : 32) {
                    LXBackLink(title: "Sign out", action: onSignOut)

                    HStack(alignment: .top, spacing: 16) {
                        VStack(alignment: .leading, spacing: 10) {
                            if !model.parentName.isEmpty {
                                Text("Hi, \(model.parentName)!")
                                    .font(LX.font(22, .semibold))
                                    .foregroundStyle(LX.green)
                                    .tracking(0.4)
                            }
                            LXTitle(title: "Who's using?", subtitle: "You can switch any time from the Me tab.",
                                    titleSize: 45, subtitleSize: 23)
                        }
                        Spacer(minLength: 12)
                        LXSpeakerButton(text: spoken)
                    }

                    let layout = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: 32))
                                      : AnyLayout(VStackLayout(spacing: 24))
                    layout {
                        LXRoleCard(title: "I'm a Parent",
                                   subtitle: "Track progress, set goals and reading comfort.",
                                   badge: "Grown-ups",
                                   action: onParent) {
                            LXParentArt()
                        }
                        LXRoleCard(title: "I'm a Child",
                                   subtitle: "Play letter games and stories",
                                   badge: "Kids",
                                   action: {
                                       LXSpeaker.say("Let's play!")
                                       onChild()
                                   }) {
                            LXChildArt()
                        }
                    }
                }
                .padding(.horizontal, wide ? 80 : 32)
                .padding(.vertical, 40)
                .frame(maxWidth: 1240)
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Color(hex: 0xF9F6EE).ignoresSafeArea())
        .task {
            try? await Task.sleep(for: .milliseconds(500))
            LXSpeaker.say(spoken)
        }
    }
}

#Preview(traits: .landscapeLeft) {
    WhoIsUsingView(model: LXAuthModel(), onParent: {}, onChild: {}, onSignOut: {})
}

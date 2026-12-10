import SwiftUI

/// A short, friendly introduction at the start of an activity.
///
/// The screen dims (the same grey spotlight as the other tutorials) except for the one thing the
/// child should look at first, a one-line message appears, and the voice explains the activity in
/// one or two sentences. "Let's go!" (or tapping the bright spot) starts the activity.
///
/// Usage:
///     someView
///         .introTarget()                       // the element to light up
///     screen
///         .activityIntro($showIntro, message: "Tap the letter you hear",
///                        voice: "Listen to the letter. Then tap it!") { startGame() }
extension View {
    /// Marks this view as the spot the activity intro lights up.
    func introTarget() -> some View {
        anchorPreference(key: IntroTargetKey.self, value: .bounds) { $0 }
    }

    func activityIntro(_ isShown: Binding<Bool>, message: String, voice: String,
                       icon: String = "hand.point.up.left.fill",
                       onDone: @escaping () -> Void) -> some View {
        modifier(ActivityIntro(isShown: isShown, message: message, voice: voice, icon: icon, onDone: onDone))
    }
}

struct IntroTargetKey: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

private struct ActivityIntro: ViewModifier {
    @Binding var isShown: Bool
    let message: String
    let voice: String
    let icon: String
    let onDone: () -> Void

    func body(content: Content) -> some View {
        content
            .overlayPreferenceValue(IntroTargetKey.self) { anchor in
                GeometryReader { proxy in
                    if isShown, let anchor {
                        let s = min(max(proxy.size.width, proxy.size.height) / 1366,
                                    min(proxy.size.width, proxy.size.height) / 1024)
                        SpotlightOverlay(
                            hole: proxy[anchor].insetBy(dx: -16 * s, dy: -16 * s),
                            space: "activityIntro",
                            message: message,
                            icon: icon,
                            scale: s,
                            actionTitle: "Let's go!",
                            onAction: finish,
                            onTargetTap: finish
                        )
                        .transition(.opacity)
                    }
                }
                .coordinateSpace(.named("activityIntro"))
                .animation(.easeInOut(duration: 0.3), value: isShown)
            }
            .task(id: isShown) {
                guard isShown else { return }
                try? await Task.sleep(for: .seconds(0.5))
                guard isShown, !Task.isCancelled else { return }
                SpeechService.shared.say(voice)
            }
    }

    private func finish() {
        guard isShown else { return }
        isShown = false
        onDone()
    }
}

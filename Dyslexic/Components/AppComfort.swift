import SwiftUI

/// Applies the "Reading comfort" and "Screen colour" choices from Parent Settings to the
/// whole app (child and parent screens):
/// • Screen colour: a soft colour laid over every screen, like a coloured reading sheet.
/// • Reduce animations: stops animated changes app-wide (the moving backgrounds and
///   pulsing hints also check AppSettings.reduceAnimations themselves).
/// Text size is applied through TextSize.scaled, used by every font in the app.
struct AppComfort: ViewModifier {
    @State private var settings = AppSettings.shared

    func body(content: Content) -> some View {
        content
            .overlay {
                if settings.pageTint != .white {
                    settings.pageTint.swatch
                        .blendMode(.multiply)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .animation(.easeInOut(duration: 0.35), value: settings.pageTint)
            .transaction { t in
                if settings.reduceAnimations {
                    t.animation = nil
                    t.disablesAnimations = true
                }
            }
    }
}

/// Text size from Parent Settings. Every `.system(size:)` font in the app goes through this.
/// Normal-sized text grows; very big display letters (44 pt and up) stay as they are so they
/// don't spill out of their tiles.
enum TextSize {
    static func scaled(_ size: CGFloat) -> CGFloat {
        let scale = CGFloat(AppSettings.shared.textScale)
        return size < 44 ? size * scale : size
    }
}

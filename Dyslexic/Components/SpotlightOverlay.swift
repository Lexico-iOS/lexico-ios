import SwiftUI

/// A guided "spotlight" (coach mark): dims the whole screen except one element, points at it
/// with a tapping hand and a short message, and only lets that element be tapped.
///
/// `hole` is the element's frame in the coordinate space called `space`.
/// Same look as the Sound Safari tutorial.
///
/// Optional extras (used by the letter-writing tutorial): hide the tapping hand, show a big
/// button under the message (e.g. "Let's Try!"), and draw a demo inside the bright window.
struct SpotlightOverlay: View {
    let hole: CGRect
    let space: String
    var isCircle = false
    let message: String
    let icon: String
    let scale: CGFloat
    var showsTapHand = true
    var actionTitle: String? = nil
    var onAction: () -> Void = {}
    /// Drawn on top of the bright window, in the overlay's own coordinates (given the window).
    var demo: ((CGRect) -> AnyView)? = nil
    let onTargetTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    /// iOS Reduce Motion, or "Reduce animations" in Parent Settings.
    private var reduceMotion: Bool { systemReduceMotion || AppSettings.shared.reduceAnimations }

    var body: some View {
        GeometryReader { proxy in
            let origin = proxy.frame(in: .named(space)).origin
            let local = hole.offsetBy(dx: -origin.x, dy: -origin.y)
            let corner = isCircle ? local.width / 2 : 30 * scale
            let messageAbove = local.midY > proxy.size.height * 0.55

            ZStack(alignment: .topLeading) {
                SpotlightCutout(hole: local, cornerRadius: corner)
                    .fill(Color.black.opacity(0.55), style: FillStyle(eoFill: true))

                // Soft pulsing ring around the bright window.
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .stroke(.white, lineWidth: 4 * scale)
                    .frame(width: local.width, height: local.height)
                    .phaseAnimator(reduceMotion ? [0.0] : [0.0, 1.0]) { content, pulse in
                        content
                            .scaleEffect(1 + pulse * 0.06)
                            .opacity(1 - pulse * 0.5)
                    } animation: { _ in .easeInOut(duration: 0.9) }
                    .position(x: local.midX, y: local.midY)

                if let demo {
                    demo(local)
                        .allowsHitTesting(false)
                }

                // A little hand tapping on the target.
                if showsTapHand {
                Image(systemName: "hand.point.up.left.fill")
                    .font(.system(size: TextSize.scaled(54 * scale)))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.25), radius: 6 * scale, y: 3 * scale)
                    .phaseAnimator(reduceMotion ? [0.0] : [0.0, 1.0]) { content, tap in
                        content
                            .offset(x: -tap * 8 * scale, y: -tap * 12 * scale)
                            .scaleEffect(1 - tap * 0.08)
                    } animation: { _ in .easeInOut(duration: 0.7) }
                    .position(x: local.maxX - 10 * scale, y: local.maxY + 22 * scale)
                    .allowsHitTesting(false)
                }

                VStack(spacing: 18 * scale) {
                    SpotlightMessage(text: message, icon: icon, scale: scale)
                        .fixedSize()
                    if let actionTitle {
                        SpotlightActionButton(title: actionTitle, scale: scale, action: onAction)
                    }
                }
                .position(
                    x: min(max(local.midX, (actionTitle == nil ? 200 : 260) * scale),
                           proxy.size.width - (actionTitle == nil ? 200 : 260) * scale),
                    // Above or below the bright window; kept on screen when the window is very tall.
                    y: min(max(messageAbove
                                ? local.minY - (actionTitle == nil ? 64 : 120) * scale
                                : local.maxY + (actionTitle == nil ? 96 : 140) * scale,
                               (actionTitle == nil ? 60 : 110) * scale),
                           proxy.size.height - (actionTitle == nil ? 60 : 110) * scale)
                )
            }
            // Only taps inside the bright window count; everything else is blocked.
            .contentShape(Rectangle())
            .gesture(
                SpatialTapGesture().onEnded { tap in
                    if local.insetBy(dx: -10 * scale, dy: -10 * scale).contains(tap.location) {
                        onTargetTap()
                    }
                }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(message)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { onTargetTap() }
        }
        .ignoresSafeArea()
    }
}

/// The dim layer: the whole screen minus a rounded window.
private struct SpotlightCutout: Shape {
    var hole: CGRect
    var cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addRoundedRect(in: hole, cornerSize: CGSize(width: cornerRadius, height: cornerRadius), style: .continuous)
        return path
    }
}

/// The big friendly button under the message (e.g. "Let's Try!"), gently breathing.
private struct SpotlightActionButton: View {
    let title: String
    let scale: CGFloat
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    /// iOS Reduce Motion, or "Reduce animations" in Parent Settings.
    private var reduceMotion: Bool { systemReduceMotion || AppSettings.shared.reduceAnimations }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: TextSize.scaled(30 * scale), weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 44 * scale)
                .frame(height: 72 * scale)
                .background(Capsule().fill(Color(hex: 0x5AA463)))
                .overlay(Capsule().strokeBorder(.white.opacity(0.9), lineWidth: 3 * scale))
                .shadow(color: .black.opacity(0.25), radius: 12 * scale, y: 6 * scale)
        }
        .buttonStyle(.plain)
        .phaseAnimator(reduceMotion ? [0.0] : [0.0, 1.0]) { content, phase in
            content.scaleEffect(1 + 0.05 * phase)
        } animation: { _ in .easeInOut(duration: 1.1) }
    }
}

private struct SpotlightMessage: View {
    let text: String
    let icon: String
    let scale: CGFloat

    var body: some View {
        HStack(spacing: 12 * scale) {
            Image(systemName: icon)
                .font(.system(size: TextSize.scaled(22 * scale), weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 44 * scale, height: 44 * scale)
                .background(Circle().fill(Color(hex: 0x7B5CC9)))
            Text(text)
                .font(.system(size: TextSize.scaled(28 * scale), weight: .heavy, design: .rounded))
                .foregroundStyle(Color(hex: 0x35286A))
        }
        .padding(.leading, 12 * scale)
        .padding(.trailing, 26 * scale)
        .padding(.vertical, 12 * scale)
        .background(Capsule().fill(.white))
        .shadow(color: .black.opacity(0.2), radius: 14 * scale, y: 6 * scale)
    }
}

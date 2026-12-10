import SwiftUI

/// The playful answer sheet that springs up from the bottom (Figma Frames 63 / 19 / 29 / 65).
/// Right: green, a tick, "Correct!" and "Next task". Wrong: soft pink, a smiling face (never a
/// red cross), "Oops! Not this time" and "Try Again". The badge wobbles in after it lands.
/// Show it with `.transition(.move(edge: .bottom))` inside a spring animation.
struct AnswerFeedbackBar: View {
    let isRight: Bool
    var title: String? = nil
    var subtitle: String
    var buttonTitle: String? = nil
    let s: CGFloat
    let action: () -> Void

    @State private var landed = false

    var body: some View {
        let right = isRight
        HStack(spacing: 24 * s) {
            Image(systemName: right ? "checkmark" : "face.smiling.inverse")
                .font(.system(size: TextSize.scaled((right ? 34 : 40) * s), weight: .heavy))
                .foregroundStyle(.white)
                .frame(width: 76 * s, height: 76 * s)
                .background(Circle().fill(right ? SheetPalette.rightBadge : SheetPalette.wrongBadge))
                .keyframeAnimator(initialValue: Wobble(), trigger: landed) { content, w in
                    content.scaleEffect(w.scale).rotationEffect(.degrees(w.angle))
                } keyframes: { _ in
                    KeyframeTrack(\.scale) {
                        CubicKeyframe(1.25, duration: 0.18)
                        CubicKeyframe(0.92, duration: 0.14)
                        CubicKeyframe(1.0, duration: 0.16)
                    }
                    KeyframeTrack(\.angle) {
                        CubicKeyframe(-16, duration: 0.12)
                        CubicKeyframe(13, duration: 0.14)
                        CubicKeyframe(-7, duration: 0.12)
                        CubicKeyframe(3, duration: 0.1)
                        CubicKeyframe(0, duration: 0.1)
                    }
                }

            VStack(alignment: .leading, spacing: 4 * s) {
                Text(title ?? (right ? "Correct!" : "Oops! Not this time"))
                    .font(.system(size: TextSize.scaled(32 * s), weight: .heavy, design: .rounded))
                    .foregroundStyle(right ? SheetPalette.rightText : SheetPalette.wrongText)
                Text(subtitle)
                    .font(.system(size: TextSize.scaled(18 * s), weight: .semibold, design: .rounded))
                    .foregroundStyle((right ? SheetPalette.rightText : SheetPalette.wrongText).opacity(0.8))
            }

            Spacer()

            Button(action: action) {
                Text(buttonTitle ?? (right ? "Next task" : "Try Again"))
                    .font(.system(size: TextSize.scaled(24 * s), weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 340 * s, height: 68 * s)
                    .background(
                        ZStack {
                            RoundedRectangle(cornerRadius: 20 * s, style: .continuous)
                                .fill(right ? SheetPalette.rightButtonShade : SheetPalette.wrongButtonShade)
                                .offset(y: 6 * s)
                            RoundedRectangle(cornerRadius: 20 * s, style: .continuous)
                                .fill(right ? SheetPalette.rightButton : SheetPalette.wrongButton)
                        }
                    )
            }
            .buttonStyle(SheetSquish())
        }
        .padding(.horizontal, 60 * s)
        .padding(.top, 26 * s)
        .padding(.bottom, 34 * s)
        .frame(maxWidth: .infinity)
        .background(background.ignoresSafeArea(edges: .bottom))
        .shadow(color: .black.opacity(0.08), radius: 16 * s, y: -4 * s)
        .onAppear {
            Task {
                try? await Task.sleep(for: .seconds(0.3))
                landed = true
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var background: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 28 * s, topTrailingRadius: 28 * s, style: .continuous)
        let fill: Color = isRight ? SheetPalette.rightSheet : SheetPalette.wrongSheet
        let line: Color = isRight ? SheetPalette.rightBorder : SheetPalette.wrongBorder
        return shape.fill(fill).overlay(shape.stroke(line, lineWidth: 3 * s))
    }
}

private struct Wobble {
    var scale: CGFloat = 0.6
    var angle: Double = 0
}

private struct SheetSquish: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(duration: 0.2, bounce: 0.4), value: configuration.isPressed)
    }
}

enum SheetPalette {
    static let rightSheet = Color(hex: 0xE3EED9)
    static let rightBadge = Color(hex: 0x6BA35A)
    static let rightText = Color(hex: 0x4E7A3E)
    static let rightButton = Color(hex: 0x8DB873)
    static let rightButtonShade = Color(hex: 0x5F8A4C)
    static let rightBorder = Color(hex: 0x8DC27A)
    static let wrongSheet = Color(hex: 0xF8DFD9)
    static let wrongBadge = Color(hex: 0xEB8B7B)
    static let wrongText = Color(hex: 0xC4554A)
    static let wrongButton = Color(hex: 0xEC8E7E)
    static let wrongButtonShade = Color(hex: 0xC9675A)
    static let wrongBorder = Color(hex: 0xE39A8E)
}

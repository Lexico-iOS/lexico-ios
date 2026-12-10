import SwiftUI

/// The back button of the child screens: a white rounded square with a chevron, top left,
/// the same as on Listen & Match, Picture Puzzle, Bubble Pop and Story.
/// Goes back one screen (or closes the journey when the screen is shown there).
struct KidBackButton: View {
    var s: CGFloat
    /// Optional custom action; by default the screen is dismissed.
    var action: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Button { if let action { action() } else { dismiss() } } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: TextSize.scaled(22 * s), weight: .bold))
                .foregroundStyle(Color(hex: 0x2B2B2B))
                .frame(width: 60 * s, height: 60 * s)
                .background(RoundedRectangle(cornerRadius: 16 * s, style: .continuous).fill(.white))
                .shadow(color: .black.opacity(0.06), radius: 6 * s, y: 3 * s)
        }
        .buttonStyle(KidBackPress())
        .accessibilityLabel("Back")
    }
}

private struct KidBackPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.5), value: configuration.isPressed)
    }
}

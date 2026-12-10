import SwiftUI

/// The rounded-square "‹" back button used on child screens (same look as the story's back button).
struct RoundBackButton: View {
    var size: CGFloat = 58
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.system(size: size * 0.38, weight: .semibold))
                .foregroundStyle(Color(hex: 0x2F2B25))
                .frame(width: size, height: size)
                .background(RoundedRectangle(cornerRadius: size * 0.31, style: .continuous).fill(.white))
                .overlay(RoundedRectangle(cornerRadius: size * 0.31, style: .continuous)
                    .strokeBorder(Color(hex: 0xECE5D5), lineWidth: max(1, size * 0.026)))
                .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
                .contentShape(Rectangle())
        }
        .buttonStyle(LXPressStyle())
        .accessibilityLabel("Back")
    }
}

extension View {
    /// Puts a "‹" back button in the top-left corner. Shows nothing when `action` is nil.
    @ViewBuilder
    func cornerBackButton(_ action: (() -> Void)?) -> some View {
        if let action {
            overlay(alignment: .topLeading) {
                RoundBackButton(action: action)
                    .padding(.leading, 24)
                    .padding(.top, 16)
            }
        } else {
            self
        }
    }
}

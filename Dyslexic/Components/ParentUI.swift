import SwiftUI

// Shared building blocks for the parent screens (Dashboard, Activities,
// Feedback Thanks). They follow the look of Settings (34): white cards on the page tint,
// the same sidebar, colours and type sizes, scaled from the 1366 × 1024 iPad design.

// MARK: - Navigation inside the parent area

extension EnvironmentValues {
    /// Opens another parent page (set by `ParentAreaView`).
    @Entry var parentNavigate: ((ParentSidebar.Item) -> Void)? = nil
    /// Leaves the parent area (set by `ParentAreaView`).
    @Entry var parentExit: (() -> Void)? = nil
}

// MARK: - Page layout

/// Sidebar on the left, a title and the page's cards on the right.
struct ParentScreen<Content: View>: View {
    let selected: ParentSidebar.Item
    let title: String
    let subtitle: String
    @ViewBuilder var content: (CGFloat) -> Content

    @Environment(\.dismiss) private var dismiss
    @State private var settings = AppSettings.shared

    var body: some View {
        GeometryReader { geo in
            let s = max(min(geo.size.width / 1366, geo.size.height / 1024), 0.72)
            HStack(spacing: 0) {
                ParentSidebar(selected: selected, s: s) { dismiss() }
                    .frame(width: 273 * s)
                    .background(Color.white.opacity(0.55))

                ScrollView {
                    VStack(alignment: .leading, spacing: 20 * s) {
                        VStack(alignment: .leading, spacing: 6 * s) {
                            Text(title)
                                .font(.system(size: TextSize.scaled(34 * s), weight: .bold))
                                .foregroundStyle(ParentPalette.ink)
                                .accessibilityAddTraits(.isHeader)
                            Text(subtitle)
                                .font(.system(size: TextSize.scaled(15 * s)))
                                .foregroundStyle(ParentPalette.secondary)
                        }
                        .padding(.bottom, 4 * s)

                        content(s)
                    }
                    .padding(.leading, 42 * s)
                    .padding(.trailing, 28 * s)
                    .padding(.top, 36 * s)
                    .padding(.bottom, 24 * s)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.hidden)
            }
            .background(PageTint.white.background.ignoresSafeArea())   // colour tint comes from AppComfort
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

// MARK: - Cards

/// White rounded card with a hairline border, as in Settings.
struct ParentCard: ViewModifier {
    var s: CGFloat
    func body(content: Content) -> some View {
        content
            .padding(24 * s)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 22 * s, style: .continuous).fill(.white))
            .overlay(RoundedRectangle(cornerRadius: 22 * s, style: .continuous).strokeBorder(ParentPalette.cardBorder, lineWidth: 1))
            .shadow(color: .black.opacity(0.035), radius: 10 * s, y: 3 * s)
    }
}

extension View {
    func parentCard(_ s: CGFloat) -> some View { modifier(ParentCard(s: s)) }
}

struct ParentCardTitle: View {
    var title: String
    var subtitle: String? = nil
    var s: CGFloat
    var body: some View {
        VStack(alignment: .leading, spacing: 5 * s) {
            Text(title)
                .font(.system(size: TextSize.scaled(20 * s), weight: .bold))
                .foregroundStyle(ParentPalette.ink)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: TextSize.scaled(14 * s)))
                    .foregroundStyle(ParentPalette.muted)
            }
        }
        .accessibilityAddTraits(.isHeader)
    }
}

/// One number with its label, e.g. "Letters finished · 2 of 7".
struct ParentStat: View {
    var icon: String
    var tint: Color
    var label: String
    var value: String
    var s: CGFloat

    var body: some View {
        HStack(spacing: 14 * s) {
            Image(systemName: icon)
                .font(.system(size: TextSize.scaled(18 * s), weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 44 * s, height: 44 * s)
                .background(Circle().fill(tint.opacity(0.12)))
            VStack(alignment: .leading, spacing: 3 * s) {
                Text(label)
                    .font(.system(size: TextSize.scaled(14 * s)))
                    .foregroundStyle(ParentPalette.secondary)
                Text(value)
                    .font(.system(size: TextSize.scaled(24 * s), weight: .bold))
                    .foregroundStyle(ParentPalette.ink)
                    .contentTransition(.numericText())
            }
            Spacer(minLength: 0)
        }
        .parentCard(s)
        .accessibilityElement(children: .combine)
    }
}

/// Shown where there is no real data yet, instead of example numbers.
struct ParentEmptyState: View {
    var icon: String
    var title: String
    var message: String
    var s: CGFloat

    var body: some View {
        VStack(spacing: 10 * s) {
            Image(systemName: icon)
                .font(.system(size: TextSize.scaled(30 * s), weight: .semibold))
                .foregroundStyle(ParentPalette.muted)
            Text(title)
                .font(.system(size: TextSize.scaled(17 * s), weight: .semibold))
                .foregroundStyle(ParentPalette.ink)
            Text(message)
                .font(.system(size: TextSize.scaled(14 * s)))
                .foregroundStyle(ParentPalette.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420 * s)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28 * s)
    }
}

/// Green filled button used across the parent screens.
struct ParentPrimaryButton: View {
    var title: String
    var icon: String? = nil
    var s: CGFloat
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8 * s) {
                Text(title)
                if let icon { Image(systemName: icon) }
            }
            .font(.system(size: TextSize.scaled(16 * s), weight: .semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 52 * s)
            .background(RoundedRectangle(cornerRadius: 14 * s, style: .continuous).fill(ParentPalette.green))
        }
        .buttonStyle(.plain)
    }
}

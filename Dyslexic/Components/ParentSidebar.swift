import SwiftUI

/// The left menu of the parent area (Figma Frame 129 / 127): Dashboard,
/// Units, Activities, Settings, and "Switch to Child Mode" at the bottom.
/// Inside `ParentAreaView` every row opens its page.
struct ParentSidebar: View {
    enum Item: String, CaseIterable, Identifiable {
        case dashboard = "Dashboard", units = "Units", activities = "Activities", settings = "Settings"
        var id: String { rawValue }
        var icon: String {
            switch self {
            case .dashboard: "chart.bar.fill"
            case .units: "books.vertical.fill"
            case .activities: "tablecells"
            case .settings: "gearshape.fill"
            }
        }
    }

    var selected: Item
    var s: CGFloat
    var onSwitchToChild: () -> Void = {}

    /// Set by `ParentAreaView`: makes the menu rows switch pages and "Switch to Child Mode"
    /// leave the parent area. Without it (a screen opened on its own) the rows only show the
    /// highlight.
    @Environment(\.parentNavigate) private var navigate
    @Environment(\.parentExit) private var exit

    var body: some View {
        VStack(alignment: .leading, spacing: 20 * s) {
            ForEach(Item.allCases) { item in
                let isSelected = item == selected
                Button { navigate?(item) } label: {
                    HStack(spacing: 16 * s) {
                        Image(systemName: item.icon)
                            .font(.system(size: TextSize.scaled(21 * s), weight: .semibold))
                            .frame(width: 28 * s)
                        Text(item.rawValue)
                            .font(.system(size: TextSize.scaled(16 * s), weight: isSelected ? .bold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .foregroundStyle(ParentPalette.ink)
                    .padding(.horizontal, 16 * s)
                    .frame(width: 178 * s, height: 46 * s, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 12 * s, style: .continuous)
                            .fill(isSelected ? ParentPalette.selectedPill : .clear)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(navigate == nil)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }

            Spacer(minLength: 0)

            Button { (exit ?? onSwitchToChild)() } label: {
                Text("Switch to Child Mode")
                    .font(.system(size: TextSize.scaled(14 * s), weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(ParentPalette.blueText)
                    .frame(width: 229 * s, height: 48 * s)
                    .background(RoundedRectangle(cornerRadius: 14 * s, style: .continuous).fill(ParentPalette.blueSoft))
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 130 * s)
        .padding(.bottom, 44 * s)
        .padding(.horizontal, 22 * s)
        .frame(maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .trailing) {
            Rectangle().fill(ParentPalette.hairline).frame(width: 1)
        }
    }
}

/// Colours of the parent screens (from Figma Frame 129).
enum ParentPalette {
    static let ink = Color(hex: 0x1D2939)
    static let secondary = Color(hex: 0x667085)
    static let muted = Color(hex: 0x8A94A6)
    static let hairline = Color(hex: 0xE6E9EF)
    static let cardBorder = Color(hex: 0xE8ECF2)
    static let field = Color(hex: 0xF3F5F8)
    static let fieldBorder = Color(hex: 0xE3E7EE)
    static let blue = Color(hex: 0x4A8FE7)
    static let blueText = Color(hex: 0x3B6FD8)
    static let blueSoft = Color(hex: 0xE1EAFB)
    static let track = Color(hex: 0xE3E8EF)
    static let green = Color(hex: 0x5AA463)
    static let selectedPill = Color(hex: 0xDDEFDB)
    static let avatar = Color(hex: 0xDCEFD8)
    static let red = Color(hex: 0xE0524A)
}

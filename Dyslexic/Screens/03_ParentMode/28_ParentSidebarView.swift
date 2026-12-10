// 28 · Parent Sidebar
// Figma: Group 175 / 176 / 182 (page "version 2")
//
// The parent area: the sidebar on the left switches between Dashboard,
// Units, Activities and Settings. "Switch to Child Mode" leaves the parent area.

import SwiftUI

/// The parent area after Parent Access (27).
struct ParentAreaView: View {
    var start: ParentSidebar.Item = .dashboard
    var onExit: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var page: ParentSidebar.Item?

    var body: some View {
        let current = page ?? start
        Group {
            switch current {
            case .dashboard: DashboardView()
            case .units: UnitsView()
            case .activities: ActivitiesView()
            case .settings: SettingsView()
            }
        }
        .id(current)
        .transition(.opacity)
        .animation(.easeInOut(duration: 0.2), value: current)
        .environment(\.parentNavigate) { page = $0 }
        .environment(\.parentExit) { if let onExit { onExit() } else { dismiss() } }
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// Screen 28 in the screen list: the parent area, starting on the Dashboard.
struct ParentSidebarView: View {
    var body: some View {
        ParentAreaView()
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { ParentSidebarView() }
}

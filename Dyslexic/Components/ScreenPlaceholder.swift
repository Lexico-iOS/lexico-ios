import SwiftUI

/// Temporary stand-in shown until a screen is built.
struct ScreenPlaceholder: View {
    let number: Int
    let title: String
    let figmaFrame: String

    var body: some View {
        VStack(spacing: 12) {
            Text(String(format: "%02d", number))
                .font(.largeTitle.bold())
                .foregroundStyle(.secondary)
            Text(title)
                .font(.title)
            Text("Figma: \(figmaFrame)")
                .font(.callout)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .navigationTitle(title)
    }
}

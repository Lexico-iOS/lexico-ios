// 33 · Feedback Thanks
// Figma: Frame 139 (page "version 2")
//
// Shown after a parent taps "We tried it" on an activity (31). It only says what was
// really saved: that the activity was marked as tried.

import SwiftUI

struct FeedbackThanksView: View {
    /// The activity that was just marked as tried (nil when opened on its own).
    var activityTitle: String? = nil
    var onBack: (() -> Void)? = nil
    var onDashboard: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        GeometryReader { geo in
            let s = max(min(geo.size.width / 1366, geo.size.height / 1024), 0.72)
            HStack(spacing: 0) {
                ParentSidebar(selected: .activities, s: s) { dismiss() }
                    .frame(width: 273 * s)
                    .background(Color.white.opacity(0.55))

                ScrollView {
                    content(s)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 140 * s)
                        .padding(.horizontal, 40 * s)
                }
                .scrollIndicators(.hidden)
            }
            .background(PageTint.white.background.ignoresSafeArea())
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private func content(_ s: CGFloat) -> some View {
        VStack(spacing: 0) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: TextSize.scaled(64 * s)))
                .foregroundStyle(ParentPalette.green)
                .symbolEffect(.bounce, value: activityTitle)
                .padding(.bottom, 22 * s)
                .accessibilityHidden(true)

            Text("Thank you!")
                .font(.system(size: TextSize.scaled(34 * s), weight: .bold))
                .foregroundStyle(ParentPalette.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 8 * s)

            Text(activityTitle.map { "“\($0)” is marked as tried." } ?? "Your activity is marked as tried.")
                .font(.system(size: TextSize.scaled(16 * s)))
                .foregroundStyle(ParentPalette.secondary)
                .multilineTextAlignment(.center)
                .padding(.bottom, 6 * s)
            Text("You can see how often you've tried it on the Activities page.")
                .font(.system(size: TextSize.scaled(14 * s)))
                .foregroundStyle(ParentPalette.muted)
                .multilineTextAlignment(.center)
                .padding(.bottom, 36 * s)

            VStack(spacing: 12 * s) {
                ParentPrimaryButton(title: "Back to Activities", s: s) {
                    if let onBack { onBack() } else { dismiss() }
                }
                if let onDashboard {
                    Button(action: onDashboard) {
                        Text("Go to Dashboard")
                            .font(.system(size: TextSize.scaled(16 * s), weight: .semibold))
                            .foregroundStyle(ParentPalette.green)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52 * s)
                            .overlay(RoundedRectangle(cornerRadius: 14 * s, style: .continuous)
                                .strokeBorder(ParentPalette.green, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(width: 400 * s)
        }
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { FeedbackThanksView(activityTitle: "Sound Hunt") }
}

// 31 · Activities for Parents
// Figma: Frame 137 (page "version 2")
//
// Short games to play at home with everyday things. Each card has easy steps and a
// "We tried it" button, which is saved (ActivityLog) and opens Feedback Thanks (33).
// The "Tried … times" line under a card shows that saved count, so nothing is made up.

import SwiftUI

/// A home activity (guidance text written for parents).
/// (Named HomeActivity in the parent-view source. Renamed here because HomeActivity is the
/// data-model struct in ParentModels.swift.)
struct ParentHomeActivity: Identifiable, Hashable {
    let id: String
    let title: String
    let icon: String
    let tint: Color
    let focus: String
    let minutes: Int
    let steps: [String]

    static let all: [ParentHomeActivity] = [
        ParentHomeActivity(
            id: "ball-letters",
            title: "Ball Passing with Letters",
            icon: "circle.circle",
            tint: Color(hex: 0xE0A21B),
            focus: "Letters that look alike",
            minutes: 5,
            steps: [
                "Sit facing each other and roll or pass a soft ball.",
                "Whoever holds the ball says a look-alike letter, such as b, d, p or q.",
                "Before passing, draw the letter in the air together."
            ]),
        ParentHomeActivity(
            id: "pattern",
            title: "Complete the Pattern",
            icon: "circle.grid.3x3.fill",
            tint: ParentPalette.blue,
            focus: "Visual sequencing",
            minutes: 5,
            steps: [
                "Lay out a short row of coloured objects, like red, green, red, green.",
                "Ask your child what comes next and let them add it.",
                "Make the pattern a little longer each time."
            ]),
        ParentHomeActivity(
            id: "sound-hunt",
            title: "Sound Hunt",
            icon: "magnifyingglass",
            tint: ParentPalette.green,
            focus: "Letter sounds",
            minutes: 10,
            steps: [
                "Pick a letter sound, for example /d/.",
                "Walk around the room and find things that start with it (door, doll).",
                "Say each word slowly together, stretching the first sound."
            ]),
    ]
}

struct ActivitiesView: View {
    @State private var log = ActivityLog.shared
    @State private var thanksFor: ParentHomeActivity?
    @Environment(\.parentNavigate) private var navigate

    var body: some View {
        if let activity = thanksFor {
            FeedbackThanksView(activityTitle: activity.title,
                               onBack: { thanksFor = nil },
                               onDashboard: navigate.map { go in { go(.dashboard) } })
        } else {
            list
        }
    }

    private var list: some View {
        ParentScreen(selected: .activities,
                     title: "Activities for Parents",
                     subtitle: "Short, playful games to play at home. Follow the 3 steps, then tap \"We tried it\".") { s in
            VStack(spacing: 20 * s) {
                ForEach(ParentHomeActivity.all) { activity in
                    card(activity, s: s)
                }
            }
        }
    }

    /// One activity: a big soft-coloured card. Top row says what it is and how long it
    /// takes; below, the three steps sit side by side as numbered tiles.
    private func card(_ activity: ParentHomeActivity, s: CGFloat) -> some View {
        let tried = log.count(for: activity.id)
        let tint = activity.tint
        return VStack(alignment: .leading, spacing: 18 * s) {
            HStack(alignment: .center, spacing: 18 * s) {
                Image(systemName: activity.icon)
                    .font(.system(size: TextSize.scaled(30 * s), weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 72 * s, height: 72 * s)
                    .background(RoundedRectangle(cornerRadius: 20 * s, style: .continuous).fill(tint))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 8 * s) {
                    Text(activity.title)
                        .font(.system(size: TextSize.scaled(24 * s), weight: .heavy, design: .rounded))
                        .foregroundStyle(ParentPalette.ink)
                    HStack(spacing: 8 * s) {
                        chip("clock.fill", "About \(activity.minutes) min", tint: tint, s: s)
                        chip("target", activity.focus, tint: tint, s: s)
                        if tried > 0 {
                            chip("checkmark.circle.fill", "Tried \(tried) \(tried == 1 ? "time" : "times")",
                                 tint: ParentPalette.green, s: s)
                        }
                    }
                }

                Spacer(minLength: 0)

                Button {
                    log.markTried(activity.id)
                    withAnimation(.easeInOut(duration: 0.25)) { thanksFor = activity }
                } label: {
                    Label("We tried it", systemImage: "checkmark")
                        .font(.system(size: TextSize.scaled(17 * s), weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 24 * s)
                        .frame(height: 52 * s)
                        .background(Capsule().fill(ParentPalette.green))
                        .shadow(color: ParentPalette.green.opacity(0.3), radius: 6 * s, y: 3 * s)
                }
                .buttonStyle(.plain)
            }

            HStack(alignment: .top, spacing: 14 * s) {
                ForEach(Array(activity.steps.enumerated()), id: \.offset) { index, step in
                    VStack(alignment: .leading, spacing: 10 * s) {
                        Text("\(index + 1)")
                            .font(.system(size: TextSize.scaled(18 * s), weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(width: 36 * s, height: 36 * s)
                            .background(Circle().fill(tint))
                        Text(step)
                            .font(.system(size: TextSize.scaled(16 * s), weight: .medium))
                            .foregroundStyle(ParentPalette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(16 * s)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(RoundedRectangle(cornerRadius: 18 * s, style: .continuous).fill(.white))
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Step \(index + 1): \(step)")
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(24 * s)
        .background(RoundedRectangle(cornerRadius: 26 * s, style: .continuous)
            .fill(LinearGradient(colors: [tint.opacity(0.10), tint.opacity(0.20)],
                                 startPoint: .top, endPoint: .bottom)))
        .overlay(RoundedRectangle(cornerRadius: 26 * s, style: .continuous)
            .strokeBorder(tint.opacity(0.35), lineWidth: 2 * s))
    }

    private func chip(_ icon: String, _ text: String, tint: Color, s: CGFloat) -> some View {
        Label(text, systemImage: icon)
            .font(.system(size: TextSize.scaled(14 * s), weight: .semibold))
            .foregroundStyle(ParentPalette.ink)
            .padding(.horizontal, 12 * s)
            .padding(.vertical, 6 * s)
            .background(Capsule().fill(.white))
            .overlay(Capsule().strokeBorder(tint.opacity(0.3), lineWidth: 1))
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { ActivitiesView() }
}

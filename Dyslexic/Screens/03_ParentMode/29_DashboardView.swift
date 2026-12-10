// 29 · Dashboard
// Figma: Frame 123 (page "version 2")
//
// A short, plain summary of how the child is doing, for busy parents. Every line comes
// from real data on this device, nothing is made up:
// • Letters: LearningProgress (finished letters, next letter).
// • Practice: LearningTime (days with learning in the last 7 days, minutes today).
// • Answers: PracticeLog (right answers in the letter games, compared with last week, and
//   letters missed more than once this week).
// These are sorted into two big boxes: green "Going well" and orange "Needs more practice".
// Units and the letter-by-letter view have their own page (Units in the sidebar).
// Until the child has played, the lines say so instead of showing numbers.

import SwiftUI

struct DashboardView: View {
    @State private var profile = ChildNameStore.shared
    @State private var progress = LearningProgress.shared
    @State private var time = LearningTime.shared
    @State private var practice = PracticeLog.shared
    @State private var editingName = false
    @State private var draftName = ""

    var body: some View {
        ParentScreen(selected: .dashboard,
                     title: "Dashboard",
                     subtitle: "How your child's learning is going.") { s in
            childCard(s)
            summary(s)
            weekDays(s)
        }
        .alert("Child's name", isPresented: $editingName) {
            TextField("First name", text: $draftName)
                .textInputAutocapitalization(.words)
            Button("Save") { profile.name = draftName.trimmingCharacters(in: .whitespaces) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Shown on your child's profile and in Parent Mode.")
        }
    }

    // MARK: - Child

    private func childCard(_ s: CGFloat) -> some View {
        HStack(spacing: 18 * s) {
            Group {
                if profile.hasName {
                    Text(profile.initial)
                        .font(.system(size: TextSize.scaled(24 * s), weight: .bold))
                        .foregroundStyle(ParentPalette.green)
                } else {
                    Image(systemName: "person.fill")
                        .font(.system(size: TextSize.scaled(24 * s)))
                        .foregroundStyle(ParentPalette.green)
                }
            }
            .frame(width: 60 * s, height: 60 * s)
            .background(Circle().fill(ParentPalette.avatar))
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4 * s) {
                Text(profile.hasName ? profile.name : "Your child")
                    .font(.system(size: TextSize.scaled(22 * s), weight: .bold))
                    .foregroundStyle(ParentPalette.ink)
                Text(profile.hasName ? "Unit 1 · Alphabet" : "Add a name so the app can greet your child.")
                    .font(.system(size: TextSize.scaled(15 * s)))
                    .foregroundStyle(ParentPalette.secondary)
            }

            Spacer()

            Button {
                draftName = profile.name
                editingName = true
            } label: {
                Text(profile.hasName ? "Edit name" : "Add name")
                    .font(.system(size: TextSize.scaled(14 * s), weight: .semibold))
                    .foregroundStyle(ParentPalette.blueText)
                    .padding(.horizontal, 24 * s)
                    .padding(.vertical, 12 * s)
                    .background(Capsule().fill(ParentPalette.blueSoft))
            }
            .buttonStyle(.plain)
        }
        .parentCard(s)
    }

    // MARK: - Summary


    /// One simple overall word for the week, from real numbers only.
    private var status: (text: String, color: Color) {
        let week = practice.week()
        let days = time.daysPractisedThisWeek
        guard days > 0 || week.total > 0 else { return ("Not started this week", ParentPalette.muted) }
        if days >= 4, (week.accuracy ?? 0) >= 0.75 { return ("Doing well", ParentPalette.green) }
        return ("Keep practising", Color(hex: 0xC27A0E))
    }

    /// "How Aarav is doing": a status word, then two big coloured boxes —
    /// green for what is going well, orange for what needs more practice. Each line is
    /// only shown when the real numbers back it up.
    private func summary(_ s: CGFloat) -> some View {
        let week = practice.week()
        let lastWeek = practice.week(weeksAgo: 1)
        let days = time.daysPractisedThisWeek
        let done = progress.completed.count
        let total = LearningProgress.unitLetters.count
        let toPractise = practice.lettersToPractise()
        let change: Int? = {
            guard let now = week.accuracy, let before = lastWeek.accuracy else { return nil }
            return Int(((now - before) * 100).rounded())
        }()

        var good: [String] = []
        var more: [String] = []

        if progress.unitOneFinished {
            good.append("Finished all \(total) letters of Unit 1")
        } else if done > 0 {
            good.append("Finished \(done) of \(total) letters")
        }
        if days > 0 { good.append("Practised \(days) of the last 7 days") }
        if time.todaySeconds > 0 { good.append("Learned today: \(LearningTime.format(time.todaySeconds))") }
        if let accuracy = week.accuracy {
            let percent = Int((accuracy * 100).rounded())
            let line = "Got \(week.right) of \(week.total) answers right (\(percent)%)"
            if accuracy >= 0.7 { good.append(line) } else { more.append(line + ". Play the games slowly and listen again") }
        }
        if let change, change > 0 { good.append("Better than last week") }

        if days == 0 {
            more.append("No practice in the last 7 days")
        } else if days < 4 {
            more.append("Practised only \(days) day\(days == 1 ? "" : "s"). Try for 4 or more days a week")
        }
        if let change, change < 0 { more.append("Answers a little lower than last week") }

        let tip: String = !toPractise.isEmpty
            ? "At home, point to \(toPractise.joined(separator: " and ")) in books or signs and say the sound together."
            : days < 4
            ? "10 minutes a day helps more than one long session."
            : "Praise effort, not just right answers."

        return VStack(alignment: .leading, spacing: 18 * s) {
            HStack(alignment: .firstTextBaseline) {
                Text(profile.hasName ? "How \(profile.name) is doing" : "How your child is doing")
                    .font(.system(size: TextSize.scaled(22 * s), weight: .bold))
                    .foregroundStyle(ParentPalette.ink)
                Spacer()
                Text(status.text)
                    .font(.system(size: TextSize.scaled(14 * s), weight: .semibold))
                    .foregroundStyle(status.color)
                    .padding(.horizontal, 14 * s)
                    .padding(.vertical, 7 * s)
                    .background(Capsule().fill(status.color.opacity(0.12)))
            }

            HStack(alignment: .top, spacing: 18 * s) {
                SummaryBox(title: "Going well",
                           icon: "hand.thumbsup.fill",
                           style: .good,
                           lines: good,
                           empty: "Nothing yet. Good news shows here after your child plays.",
                           s: s)
                SummaryBox(title: "Needs more practice",
                           icon: "pencil.and.outline",
                           style: .practice,
                           lines: more,
                           letters: toPractise,
                           empty: "Nothing to worry about right now.",
                           tip: tip,
                           s: s)
            }
            .fixedSize(horizontal: false, vertical: true)   // both boxes the same height

            Label("Based only on what your child did in this app, on this iPad. Nothing is guessed.",
                  systemImage: "checkmark.shield")
                .font(.system(size: TextSize.scaled(13 * s)))
                .foregroundStyle(ParentPalette.muted)
        }
        .parentCard(s)
    }

    // MARK: - Last 7 days

    /// The last 7 days as simple dots, Today first (left): filled on days the child learned.
    private func weekDays(_ s: CGFloat) -> some View {
        let days = Array(time.lastSevenDays.reversed())   // Today first, then the days before
        let weekday = Date.FormatStyle().weekday(.abbreviated)
        return VStack(alignment: .leading, spacing: 16 * s) {
            ParentCardTitle(title: "Last 7 days", subtitle: "Today first. A green circle means your child learned that day.", s: s)
            HStack(spacing: 0) {
                ForEach(days, id: \.date) { day in
                    let learned = day.seconds > 0
                    VStack(spacing: 8 * s) {
                        Circle()
                            .fill(learned ? ParentPalette.green : ParentPalette.track)
                            .frame(width: 44 * s, height: 44 * s)
                            .overlay {
                                if learned {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: TextSize.scaled(16 * s), weight: .bold))
                                        .foregroundStyle(.white)
                                }
                            }
                        Text(Calendar.current.isDateInToday(day.date) ? "Today" : day.date.formatted(weekday))
                            .font(.system(size: TextSize.scaled(13 * s), weight: .medium))
                            .foregroundStyle(ParentPalette.secondary)
                        Text(learned ? LearningTime.format(day.seconds) : " ")
                            .font(.system(size: TextSize.scaled(12 * s)))
                            .foregroundStyle(ParentPalette.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(day.date.formatted(date: .complete, time: .omitted)): \(learned ? LearningTime.format(day.seconds) : "no learning")")
                }
            }
        }
        .parentCard(s)
    }
}

/// A big coloured box on the Dashboard: green "Going well" or orange "Needs more practice".
private struct SummaryBox: View {
    enum Style {
        case good, practice
        var ink: Color { self == .good ? Color(hex: 0x2E7D3A) : Color(hex: 0xA85F07) }
        var top: Color { self == .good ? Color(hex: 0xEAF7EC) : Color(hex: 0xFFF3E2) }
        var bottom: Color { self == .good ? Color(hex: 0xD5EFD9) : Color(hex: 0xFFE4BF) }
        var border: Color { self == .good ? Color(hex: 0xB5DFBB) : Color(hex: 0xF5CB8E) }
        var bullet: String { self == .good ? "checkmark.circle.fill" : "arrow.right.circle.fill" }
    }

    var title: String
    var icon: String
    var style: Style
    var lines: [String]
    var letters: [String] = []
    var empty: String
    var tip: String? = nil
    var s: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 14 * s) {
            HStack(spacing: 12 * s) {
                Image(systemName: icon)
                    .font(.system(size: TextSize.scaled(20 * s), weight: .semibold))
                    .foregroundStyle(style.ink)
                    .frame(width: 46 * s, height: 46 * s)
                    .background(Circle().fill(.white))
                Text(title)
                    .font(.system(size: TextSize.scaled(22 * s), weight: .heavy, design: .rounded))
                    .foregroundStyle(style.ink)
            }
            .accessibilityAddTraits(.isHeader)

            if !letters.isEmpty {
                VStack(alignment: .leading, spacing: 8 * s) {
                    HStack(spacing: 10 * s) {
                        ForEach(letters, id: \.self) { letter in
                            Text(letter)
                                .font(.system(size: TextSize.scaled(30 * s), weight: .heavy, design: .rounded))
                                .foregroundStyle(style.ink)
                                .frame(width: 62 * s, height: 62 * s)
                                .background(RoundedRectangle(cornerRadius: 16 * s, style: .continuous).fill(.white))
                        }
                    }
                    Text("Mixed up these letters more than once this week")
                        .font(.system(size: TextSize.scaled(15 * s), weight: .medium))
                        .foregroundStyle(ParentPalette.ink)
                }
                .accessibilityElement(children: .combine)
            }

            if lines.isEmpty && letters.isEmpty {
                Text(empty)
                    .font(.system(size: TextSize.scaled(17 * s), weight: .medium))
                    .foregroundStyle(ParentPalette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            ForEach(lines, id: \.self) { line in
                HStack(alignment: .top, spacing: 10 * s) {
                    Image(systemName: style.bullet)
                        .font(.system(size: TextSize.scaled(18 * s)))
                        .foregroundStyle(style.ink)
                        .accessibilityHidden(true)
                    Text(line)
                        .font(.system(size: TextSize.scaled(17 * s), weight: .medium))
                        .foregroundStyle(ParentPalette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 0)

            if let tip {
                HStack(alignment: .top, spacing: 10 * s) {
                    Image(systemName: "lightbulb.fill")
                        .font(.system(size: TextSize.scaled(16 * s)))
                        .foregroundStyle(style.ink)
                        .accessibilityHidden(true)
                    Text("Try at home: ").bold() + Text(tip)
                }
                .font(.system(size: TextSize.scaled(15 * s)))
                .foregroundStyle(ParentPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(14 * s)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 16 * s, style: .continuous).fill(.white.opacity(0.75)))
            }
        }
        .padding(22 * s)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 26 * s, style: .continuous)
            .fill(LinearGradient(colors: [style.top, style.bottom], startPoint: .top, endPoint: .bottom)))
        .overlay(RoundedRectangle(cornerRadius: 26 * s, style: .continuous).strokeBorder(style.border, lineWidth: 2 * s))
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { DashboardView() }
}

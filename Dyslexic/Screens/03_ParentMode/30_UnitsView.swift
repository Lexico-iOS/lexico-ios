// 30 · Units (Parent Mode)
// Its own page in the parent sidebar: the course units and the letters of Unit 1.
// • Unit 1 · Alphabet: a big card with real progress (LearningProgress): progress bar,
//   next letter, and every letter as a tile (Done / Up next / Not started).
// • Units 2 and 3 are locked: each opens when the unit before it is finished.

import SwiftUI

struct UnitsView: View {
    @State private var progress = LearningProgress.shared

    var body: some View {
        ParentScreen(selected: .units,
                     title: "Units",
                     subtitle: "What your child is learning, step by step.") { s in
            unitOne(s)
            lockedUnits(s)
        }
    }

    // MARK: - Unit 1

    private var done: Int { progress.completed.count }
    private var total: Int { LearningProgress.unitLetters.count }

    private func unitOne(_ s: CGFloat) -> some View {
        let finished = progress.unitOneFinished
        let fraction = total == 0 ? 0 : CGFloat(done) / CGFloat(total)
        let ink = Color(hex: 0x2E7D3A)

        return VStack(alignment: .leading, spacing: 22 * s) {
            HStack(alignment: .center, spacing: 16 * s) {
                Text("1")
                    .font(.system(size: TextSize.scaled(30 * s), weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 64 * s, height: 64 * s)
                    .background(RoundedRectangle(cornerRadius: 18 * s, style: .continuous).fill(ParentPalette.green))
                VStack(alignment: .leading, spacing: 4 * s) {
                    Text("Unit 1 · Alphabet")
                        .font(.system(size: TextSize.scaled(26 * s), weight: .heavy, design: .rounded))
                        .foregroundStyle(ParentPalette.ink)
                    Text("Letter sounds and shapes, one letter at a time.")
                        .font(.system(size: TextSize.scaled(15 * s)))
                        .foregroundStyle(ParentPalette.secondary)
                }
                Spacer()
                Text(finished ? "Finished" : done == 0 ? "Not started" : "In progress")
                    .font(.system(size: TextSize.scaled(14 * s), weight: .semibold))
                    .foregroundStyle(finished ? ink : done == 0 ? ParentPalette.muted : ParentPalette.blueText)
                    .padding(.horizontal, 14 * s)
                    .padding(.vertical, 7 * s)
                    .background(Capsule().fill(.white))
            }

            // Progress bar
            VStack(alignment: .leading, spacing: 10 * s) {
                HStack {
                    Text("\(done) of \(total) letters finished")
                        .font(.system(size: TextSize.scaled(17 * s), weight: .semibold))
                        .foregroundStyle(ParentPalette.ink)
                    Spacer()
                    if let next = progress.current {
                        Label("Next letter: \(String(next))", systemImage: "arrow.right.circle.fill")
                            .font(.system(size: TextSize.scaled(15 * s), weight: .semibold))
                            .foregroundStyle(ParentPalette.blueText)
                    }
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white)
                        Capsule()
                            .fill(LinearGradient(colors: [Color(hex: 0x7CC285), ParentPalette.green],
                                                 startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(geo.size.width * fraction, fraction > 0 ? 18 * s : 0))
                    }
                }
                .frame(height: 18 * s)
                .accessibilityHidden(true)
            }

            // Letters
            HStack(spacing: 14 * s) {
                ForEach(LearningProgress.unitLetters, id: \.self) { letter in
                    letterTile(letter, s: s)
                }
            }
        }
        .padding(28 * s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 28 * s, style: .continuous)
            .fill(LinearGradient(colors: [Color(hex: 0xEAF7EC), Color(hex: 0xD5EFD9)],
                                 startPoint: .top, endPoint: .bottom)))
        .overlay(RoundedRectangle(cornerRadius: 28 * s, style: .continuous)
            .strokeBorder(Color(hex: 0xB5DFBB), lineWidth: 2 * s))
    }

    private func letterTile(_ letter: Character, s: CGFloat) -> some View {
        let isDone = progress.completed.contains(letter)
        let isNext = progress.current == letter
        let fill: Color = isDone ? ParentPalette.green : isNext ? ParentPalette.blue : .white

        return VStack(spacing: 10 * s) {
            Text(String(letter))
                .font(.system(size: TextSize.scaled(38 * s), weight: .heavy, design: .rounded))
                .foregroundStyle(isDone || isNext ? .white : ParentPalette.muted)
                .frame(maxWidth: .infinity)
                .frame(height: 86 * s)
                .background(RoundedRectangle(cornerRadius: 20 * s, style: .continuous).fill(fill))
                .overlay(alignment: .topTrailing) {
                    if isDone {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: TextSize.scaled(20 * s)))
                            .foregroundStyle(.white, ParentPalette.green.opacity(0.6))
                            .padding(6 * s)
                    }
                }
                .shadow(color: .black.opacity(isNext ? 0.15 : 0.05), radius: 6 * s, y: 3 * s)
                .scaleEffect(isNext ? 1.05 : 1)

            Text(isDone ? "Done" : isNext ? "Up next" : "Not yet")
                .font(.system(size: TextSize.scaled(13 * s), weight: .semibold))
                .foregroundStyle(isDone ? Color(hex: 0x2E7D3A) : isNext ? ParentPalette.blueText : ParentPalette.muted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Letter \(String(letter)), \(isDone ? "finished" : isNext ? "up next" : "not started")")
    }

    // MARK: - Locked units

    private func lockedUnits(_ s: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 16 * s) {
            ParentCardTitle(title: "Coming next", subtitle: "Each unit opens when the one before it is finished.", s: s)
            HStack(spacing: 18 * s) {
                ForEach(2...LearningProgress.unitCount, id: \.self) { unit in
                    lockedTile(unit, s: s)
                }
            }
        }
        .parentCard(s)
    }

    private func lockedTile(_ unit: Int, s: CGFloat) -> some View {
        HStack(spacing: 16 * s) {
            Image(systemName: "lock.fill")
                .font(.system(size: TextSize.scaled(22 * s), weight: .semibold))
                .foregroundStyle(Color(hex: 0x8B7BC4))
                .frame(width: 60 * s, height: 60 * s)
                .background(RoundedRectangle(cornerRadius: 18 * s, style: .continuous).fill(.white))
            VStack(alignment: .leading, spacing: 4 * s) {
                Text("Unit \(unit)")
                    .font(.system(size: TextSize.scaled(22 * s), weight: .heavy, design: .rounded))
                    .foregroundStyle(Color(hex: 0x5B4A9E))
                Text("Opens after Unit \(unit - 1)")
                    .font(.system(size: TextSize.scaled(15 * s)))
                    .foregroundStyle(ParentPalette.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(20 * s)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 24 * s, style: .continuous)
            .fill(LinearGradient(colors: [Color(hex: 0xF4F1FD), Color(hex: 0xE9E3FA)],
                                 startPoint: .top, endPoint: .bottom)))
        .overlay(RoundedRectangle(cornerRadius: 24 * s, style: .continuous)
            .strokeBorder(Color(hex: 0xD8CDEF), style: StrokeStyle(lineWidth: 2 * s, dash: [7 * s, 5 * s])))
        .accessibilityElement(children: .combine)
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { UnitsView() }
}

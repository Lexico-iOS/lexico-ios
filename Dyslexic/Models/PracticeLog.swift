import Foundation
import Observation

/// Real answers from the letter games (Listen & Match, Picture Puzzle, Bubble Pop,
/// Tap the Letter, Truck Game): how many were right and how many were wrong, per day.
/// The parent Dashboard uses it to show this week's correct answers and the change from
/// last week. Saved on this device only. Nothing is estimated: a day with no games has no entry.
@Observable
final class PracticeLog {
    static let shared = PracticeLog()

    struct Tally: Equatable {
        var right = 0
        var wrong = 0
        var total: Int { right + wrong }
        /// Share of right answers, 0…1 (nil when there were no answers).
        var accuracy: Double? { total == 0 ? nil : Double(right) / Double(total) }
    }

    /// Answers per day, keyed "yyyy-MM-dd" (same keys as `LearningTime`).
    private(set) var byDay: [String: Tally]

    /// Letters the child missed, per day: day key → letter → misses.
    private(set) var missedByDay: [String: [String: Int]]

    private static let missedKey = "practice.missedByDay"
    private static let rightKey = "practice.rightByDay"
    private static let wrongKey = "practice.wrongByDay"
    private let defaults = UserDefaults.standard

    private init() {
        let right = defaults.dictionary(forKey: Self.rightKey) as? [String: Int] ?? [:]
        let wrong = defaults.dictionary(forKey: Self.wrongKey) as? [String: Int] ?? [:]
        var days: [String: Tally] = [:]
        for key in Set(right.keys).union(wrong.keys) {
            days[key] = Tally(right: right[key] ?? 0, wrong: wrong[key] ?? 0)
        }
        byDay = days
        missedByDay = defaults.dictionary(forKey: Self.missedKey) as? [String: [String: Int]] ?? [:]
    }

    /// Call once for every answer the child gives in a letter game.
    /// `letter` is the letter the child was asked for; a miss is counted against it.
    func record(correct: Bool, letter: Character? = nil) {
        let key = LearningTime.dayKey(for: Date())
        if !correct, let letter {
            let l = String(letter).uppercased()
            missedByDay[key, default: [:]][l, default: 0] += 1
            defaults.set(missedByDay, forKey: Self.missedKey)
        }
        var tally = byDay[key] ?? Tally()
        if correct { tally.right += 1 } else { tally.wrong += 1 }
        byDay[key] = tally
        defaults.set(byDay.mapValues(\.right), forKey: Self.rightKey)
        defaults.set(byDay.mapValues(\.wrong), forKey: Self.wrongKey)
    }

    /// Letters missed at least twice in the last 7 days, most missed first (at most `limit`).
    func lettersToPractise(limit: Int = 3) -> [String] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var totals: [String: Int] = [:]
        for offset in 0..<7 {
            guard let day = cal.date(byAdding: .day, value: -offset, to: today),
                  let misses = missedByDay[LearningTime.dayKey(for: day)] else { continue }
            for (letter, count) in misses { totals[letter, default: 0] += count }
        }
        return totals.filter { $0.value >= 2 }
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .prefix(limit).map(\.key)
    }

    /// Answers in the 7 days ending today (weeksAgo = 0) or in an earlier 7-day block.
    func week(weeksAgo: Int = 0) -> Tally {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var sum = Tally()
        for offset in 0..<7 {
            guard let day = cal.date(byAdding: .day, value: -(offset + weeksAgo * 7), to: today),
                  let t = byDay[LearningTime.dayKey(for: day)] else { continue }
            sum.right += t.right
            sum.wrong += t.wrong
        }
        return sum
    }
}

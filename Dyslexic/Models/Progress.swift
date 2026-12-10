import Foundation
import Observation

/// Real learning time, counted only while the child is inside the learning journey and the
/// app is in front. Saved per calendar day on this device. Nothing is estimated or filled in:
/// a day with no play simply has no entry.
@Observable
final class LearningTime {
    static let shared = LearningTime()

    /// Seconds of learning per day, keyed "yyyy-MM-dd".
    private(set) var secondsByDay: [String: Int]

    private var sessionStart: Date?
    private static let key = "learningTime.secondsByDay"
    private let defaults = UserDefaults.standard

    private init() {
        secondsByDay = defaults.dictionary(forKey: Self.key) as? [String: Int] ?? [:]
    }

    // MARK: Recording

    func start() {
        if sessionStart == nil { sessionStart = Date() }
    }

    func stop() {
        guard let start = sessionStart else { return }
        sessionStart = nil
        let seconds = Int(Date().timeIntervalSince(start))
        guard seconds > 0 else { return }
        let day = Self.dayKey(for: start)
        secondsByDay[day, default: 0] += seconds
        defaults.set(secondsByDay, forKey: Self.key)
    }

    // MARK: Reading

    func seconds(on date: Date) -> Int { secondsByDay[Self.dayKey(for: date)] ?? 0 }

    var todaySeconds: Int { seconds(on: Date()) }

    /// The last 7 days, oldest first, ending today.
    var lastSevenDays: [(date: Date, seconds: Int)] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        return (0..<7).reversed().compactMap { offset in
            cal.date(byAdding: .day, value: -offset, to: today).map { ($0, seconds(on: $0)) }
        }
    }

    var weekSeconds: Int { lastSevenDays.reduce(0) { $0 + $1.seconds } }
    var daysPractisedThisWeek: Int { lastSevenDays.filter { $0.seconds > 0 }.count }
    var hasAnyData: Bool { secondsByDay.values.contains { $0 > 0 } }

    /// Days in a row with learning, counting back from today (or from yesterday if the child
    /// hasn't played yet today, so the streak doesn't break in the morning).
    var streakDays: Int {
        let cal = Calendar.current
        var day = cal.startOfDay(for: Date())
        if seconds(on: day) == 0 { day = cal.date(byAdding: .day, value: -1, to: day) ?? day }
        var count = 0
        while seconds(on: day) > 0 {
            count += 1
            guard let previous = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    static func dayKey(for date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// "0 min", "Under 1 min", "12 min", "2 h 5 min".
    static func format(_ seconds: Int) -> String {
        let minutes = seconds / 60
        if seconds > 0, minutes == 0 { return "Under 1 min" }
        if minutes < 60 { return "\(minutes) min" }
        let rest = minutes % 60
        return rest == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(rest) min"
    }
}

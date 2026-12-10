import Foundation
import Observation

/// Home activities a parent has marked as "We tried this" (Activities → Feedback Thanks).
/// Saved on this device as the dates each activity was done.
@Observable
final class ActivityLog {
    static let shared = ActivityLog()

    /// Activity id → times it was marked as tried.
    private(set) var triedCount: [String: Int]

    private static let key = "activityLog.triedCount"
    private let defaults = UserDefaults.standard

    private init() {
        triedCount = defaults.dictionary(forKey: Self.key) as? [String: Int] ?? [:]
    }

    func markTried(_ id: String) {
        triedCount[id, default: 0] += 1
        defaults.set(triedCount, forKey: Self.key)
    }

    func count(for id: String) -> Int { triedCount[id] ?? 0 }
}

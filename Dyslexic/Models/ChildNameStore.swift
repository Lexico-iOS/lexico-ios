import Foundation
import Observation

/// The child's profile, saved on this device.
/// (Named ChildProfile in the parent-view source. Renamed here because ChildProfile is the
/// SwiftData model in ChildModels.swift.)
/// Empty until a parent types a name (Dashboard → "Add name"); screens then show a neutral
/// greeting instead of a made-up name.
@Observable
final class ChildNameStore {
    static let shared = ChildNameStore()

    /// The child's first name, or "" if no one has entered it yet.
    var name: String { didSet { defaults.set(name, forKey: Self.nameKey) } }

    var hasName: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }

    /// First letter of the name, for the avatar circle.
    var initial: String { hasName ? String(name.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased() : "" }

    private static let nameKey = "profile.childName"
    private let defaults = UserDefaults.standard

    private init() {
        name = defaults.string(forKey: Self.nameKey) ?? ""
    }
}

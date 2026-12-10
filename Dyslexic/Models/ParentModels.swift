// ParentModels.swift
//
// The grown-up's side of the data: their account, the home-activity library they choose from,
// and what they notice when they play those activities with their child. Follows the team's
// data model (Data_model.pdf, models 02, 11 and 12). Everything about the child
// themself is in ChildModels.swift, which also explains how the schema's keys map to Swift.
//
// Sections
//   Allowed values      AuthProvider, SupportLevel, ObservedDifficulty
//   Data model          02 ParentAccount, 11 HomeActivity, 12 ParentObservation

import Foundation
import SwiftData

// MARK: - Allowed values (data model §4.2)

/// ParentAccount.authProvider: how the parent signs in.
enum AuthProvider: String, Codable, CaseIterable {
    case emailPassword, apple, google
}

/// ParentObservation.supportLevel: how much help the child needed.
enum SupportLevel: String, Codable, CaseIterable {
    case independent, aLittle, significant
}

/// ParentObservation.difficulties: fixed codes, so they can be counted.
enum ObservedDifficulty: String, Codable, CaseIterable {
    case sayingRightLetter, rememberingWhichLetter, movementAndLetters
}

// MARK: - Data model

// MARK: 02 ParentAccount

/// The grown-up who signs in, owns the child profiles and opens Parent Mode.
/// The sign-in itself is Firebase Authentication; this is the app's copy of the profile.
///
/// The parent PIN (A3) and the Face ID choice are not stored here: they belong in the Keychain.
@Model
final class ParentAccount {
    /// Primary key: the Firebase Authentication UID.
    @Attribute(.unique) var id: String
    var displayName: String
    var email: String
    var authProviderRaw: String
    var createdAt: Date

    /// This parent's children. Deleting the account deletes them, and with them all their data.
    @Relationship(deleteRule: .cascade, inverse: \ChildProfile.parent)
    var children: [ChildProfile] = []

    var authProvider: AuthProvider {
        get { AuthProvider(rawValue: authProviderRaw) ?? .emailPassword }
        set { authProviderRaw = newValue.rawValue }
    }

    init(
        id: String,
        displayName: String,
        email: String,
        authProvider: AuthProvider,
        createdAt: Date = .now
    ) {
        self.id = id
        self.displayName = displayName
        self.email = email
        self.authProviderRaw = authProvider.rawValue
        self.createdAt = createdAt
    }
}

// MARK: 11 HomeActivity

/// A screen-free game a parent can play at home, matched to the letters and skills the child is
/// practising. The same for every family, so it is read from HomeActivities.json shipped inside
/// the app rather than saved per child (§5 fix 7).
struct HomeActivity: Codable, Identifiable, Hashable {
    /// Primary key, e.g. "ha_ball_bd". `ParentObservation.homeActivityID` points here.
    let id: String
    let title: String
    let description: String
    /// Step-by-step instructions for D5 "How to do it".
    let instructions: [String]
    /// Letters covered, lowercase. Empty means any letter.
    let targetLetters: [String]
    let targetSkill: Skill
    let image: String?
    /// Expected minutes.
    let estimatedDuration: Int
    let materialsRequired: [String]
}

// MARK: 12 ParentObservation

/// What the parent noticed during a home activity. It helps choose the next home activities and
/// never changes in-app scores. Saved on D5 and never edited afterwards (the setters are private).
@Model
final class ParentObservation {
    /// Primary key.
    @Attribute(.unique) var id: UUID
    /// The child it is about (the other end of `ChildProfile.observations`).
    var child: ChildProfile?
    /// The HomeActivity played. It is app content, not saved data, so this is its id rather than
    /// a relationship.
    private(set) var homeActivityID: String
    /// Letters the child struggled with, lowercase.
    private(set) var trickyLetters: [String]
    private(set) var difficultiesRaw: [String]
    private(set) var supportLevelRaw: String
    private(set) var comment: String?
    private(set) var submittedAt: Date

    var difficulties: [ObservedDifficulty] { difficultiesRaw.compactMap(ObservedDifficulty.init(rawValue:)) }
    var supportLevel: SupportLevel { SupportLevel(rawValue: supportLevelRaw) ?? .aLittle }

    init(
        id: UUID = UUID(),
        child: ChildProfile? = nil,
        homeActivityID: String,
        trickyLetters: [String] = [],
        difficulties: [ObservedDifficulty] = [],
        supportLevel: SupportLevel,
        comment: String? = nil,
        submittedAt: Date = .now
    ) {
        self.id = id
        self.child = child
        self.homeActivityID = homeActivityID
        self.trickyLetters = trickyLetters.map { $0.lowercased() }
        self.difficultiesRaw = difficulties.map(\.rawValue)
        self.supportLevelRaw = supportLevel.rawValue
        self.comment = comment
        self.submittedAt = submittedAt
    }
}

// ChildModels.swift
//
// Everything about one child: who they are, their settings, their learning path, and every
// answer they give. Follows the team's data model (Data_model.pdf, models 01 and
// 03–10). The parent's own data is in ParentModels.swift.
//
// How the SQL-style schema maps to Swift
//   Table                → one type. Saved data is a SwiftData `@Model` class; fixed app
//                          content (Lesson) is a `Codable` struct read from JSON in the app.
//   Primary key (id)     → `@Attribute(.unique) var id`. SwiftData refuses two rows with the same id.
//   Foreign key          → a relationship property (`child`, `session`). SwiftData keeps both
//                          ends in step, so `child.sessions` and `session.child` always agree.
//   ON DELETE CASCADE    → `@Relationship(deleteRule: .cascade)` on ChildProfile's lists, so
//                          deleting a child deletes every record that belongs to them (§5 fix 5).
//   Fixed list of values → stored as `<field>Raw: String`, read and written through an enum
//                          property `<field>`. Code can't save a typo, and queries (#Predicate)
//                          can still filter on the string.
//   Letters              → always stored in lowercase ("b", not "B") (§5 fix 6).
//
// Sections
//   Allowed values      OnboardingState, Skill, PathNodeType, PathNodeStatus, AssessmentLevel,
//                       SkillLevel, SessionType, SessionStatus, ActivityType, ResponseOutcome,
//                       ReadingFont, BackgroundTheme, Buddy
//   Data model          01 ChildProfile, 10 ChildSettings, 03 LearningPath, 04 Lesson,
//                       05 AssessmentResult, 06 LetterSkillStatus, 07 LearningSession,
//                       08 ResponseRecord, 09 ScreenTime
//   Stand-ins           AppSettings (+ PageTint), LearningProgress: what today's screens use
//                       until "who is playing" (A6) exists
//   Game state          TapTheLetterGame, SoundSafariSession, BubblePopGame

import Foundation
import Observation
import SwiftData
import SwiftUI
import UIKit

// MARK: - Allowed values (data model §4.2)

/// ChildProfile.onboardingState: how far the child is through the first assessment.
enum OnboardingState: String, Codable, CaseIterable {
    case notStarted, inProgress, completed
}

/// The four skills every letter is measured on.
enum Skill: String, Codable, CaseIterable {
    case visualRecognition, soundToLetter, letterToSound, soundToWriting

    /// The name parents see.
    var title: String {
        switch self {
        case .visualRecognition: "Visual recognition"
        case .soundToLetter:     "Sound recognition"
        case .letterToSound:     "Pronunciation"
        case .soundToWriting:    "Writing"
        }
    }
}

/// LearningPath.nodeType
enum PathNodeType: String, Codable, CaseIterable {
    case lesson, checkpoint
}

/// LearningPath.status
enum PathNodeStatus: String, Codable, CaseIterable {
    case locked, available, inProgress, completed
}

/// AssessmentResult.difficultyLevel: the child's starting level, decided once after the assessment.
enum AssessmentLevel: String, Codable, CaseIterable {
    case secure, needsPractice, uncertain
}

/// LetterSkillStatus.currentLevel: the child's level now.
enum SkillLevel: String, Codable, CaseIterable {
    case needsPractice, learning, secure
}

/// LearningSession.sessionType
enum SessionType: String, Codable, CaseIterable {
    case assessment, lesson, checkpoint
}

/// LearningSession.status
enum SessionStatus: String, Codable, CaseIterable {
    case inProgress, completed, abandoned
}

/// Every activity that records answers. A Lesson's steps are a list of these (§5 fix 1).
enum ActivityType: String, Codable, CaseIterable {
    // Assessment games (B2–B5)
    case soundHunt, letterTruck, soundSafari, listenWrite
    // Lesson activities (C4–C9)
    case tracing, listenMatch, picturePuzzle, bubblePop, sayTheSound, writingPad

    /// The skill this activity measures (data model §4.3).
    var skill: Skill {
        switch self {
        case .soundHunt, .letterTruck, .listenMatch, .picturePuzzle: .soundToLetter
        case .soundSafari, .sayTheSound:                              .letterToSound
        case .listenWrite, .tracing, .writingPad:                     .soundToWriting
        case .bubblePop:                                              .visualRecognition
        }
    }
}

/// ResponseRecord.outcome. `unscorable` (speech or handwriting the app couldn't read) never counts as wrong.
enum ResponseOutcome: String, Codable, CaseIterable {
    case correct, incorrect, skipped, unscorable
}

/// ChildSettings.fontStyle
enum ReadingFont: String, Codable, CaseIterable {
    case andika, lexend, system
}

/// ChildSettings.backgroundTheme
enum BackgroundTheme: String, Codable, CaseIterable {
    case white, cream, blue, green
}

/// ChildSettings.buddyID: the animated companion. More will be added later.
enum Buddy: String, Codable, CaseIterable {
    case sprig
}

// MARK: - Data model

// MARK: 01 ChildProfile

/// Who the learner is and how far they are through setup. Every other child record points here.
/// Created on A4 Add Child Profile; updated during the assessment (B1–B6) and on D8.
///
/// There is deliberately no birth year or date of birth: the app does not ask for it.
@Model
final class ChildProfile {
    /// Primary key.
    @Attribute(.unique) var id: UUID
    /// First name or nickname, at most `maxNameLength` characters (checked on A4).
    var name: String
    var avatarID: String
    var onboardingStateRaw: String
    /// Assessment games finished so far (0–4), so B1 can resume where the child stopped.
    var onboardingStage: Int
    var onboardingCompletedAt: Date?
    /// Set on B6. The learning path (C1) is only shown once this is set.
    var pathGeneratedAt: Date?

    /// The parent account this child belongs to (the other end of `ParentAccount.children`).
    var parent: ParentAccount?

    // Everything below belongs to this child. Deleting the child deletes all of it.
    @Relationship(deleteRule: .cascade, inverse: \ChildSettings.child)
    var settings: ChildSettings?
    @Relationship(deleteRule: .cascade, inverse: \LearningPath.child)
    var pathNodes: [LearningPath] = []
    @Relationship(deleteRule: .cascade, inverse: \AssessmentResult.child)
    var assessmentResults: [AssessmentResult] = []
    @Relationship(deleteRule: .cascade, inverse: \LetterSkillStatus.child)
    var skillStatuses: [LetterSkillStatus] = []
    @Relationship(deleteRule: .cascade, inverse: \LearningSession.child)
    var sessions: [LearningSession] = []
    @Relationship(deleteRule: .cascade, inverse: \ScreenTime.child)
    var screenTimes: [ScreenTime] = []
    @Relationship(deleteRule: .cascade, inverse: \ParentObservation.child)
    var observations: [ParentObservation] = []

    static let maxNameLength = 20

    var onboardingState: OnboardingState {
        get { OnboardingState(rawValue: onboardingStateRaw) ?? .notStarted }
        set { onboardingStateRaw = newValue.rawValue }
    }

    init(
        id: UUID = UUID(),
        name: String,
        avatarID: String,
        parent: ParentAccount? = nil,
        onboardingState: OnboardingState = .notStarted,
        onboardingStage: Int = 0
    ) {
        self.id = id
        self.name = name
        self.avatarID = avatarID
        self.parent = parent
        self.onboardingStateRaw = onboardingState.rawValue
        self.onboardingStage = onboardingStage
    }
}

// MARK: 10 ChildSettings

/// The child's comfort, accessibility and time-limit settings. Exactly one per child.
/// Created with defaults on A4; changed by the parent on D8 Settings and D3 Screen Time.
/// Changes apply to Child Mode at once and never reset progress.
@Model
final class ChildSettings {
    /// Primary key.
    @Attribute(.unique) var id: UUID
    var child: ChildProfile?
    /// Daily limit in minutes; nil means no limit.
    var dailyTimeLimit: Int?
    var fontStyleRaw: String
    /// Text size, 1.0 = normal.
    var fontSize: Double
    /// Extra space between letters.
    var letterSpacing: Double
    /// Playback speed of every sound, word and story.
    var voiceSpeed: Double
    var backgroundThemeRaw: String
    var reducedMotion: Bool
    var highContrast: Bool
    var buddyID: String
    /// Tap, star and "correct" sounds. Turning this off never mutes letter sounds or instructions.
    var soundEnabled: Bool
    var musicEnabled: Bool

    var fontStyle: ReadingFont {
        get { ReadingFont(rawValue: fontStyleRaw) ?? .system }
        set { fontStyleRaw = newValue.rawValue }
    }

    var backgroundTheme: BackgroundTheme {
        get { BackgroundTheme(rawValue: backgroundThemeRaw) ?? .white }
        set { backgroundThemeRaw = newValue.rawValue }
    }

    var buddy: Buddy {
        get { Buddy(rawValue: buddyID) ?? .sprig }
        set { buddyID = newValue.rawValue }
    }

    /// Defaults are the example record in the data model. Reduce Motion and High Contrast start
    /// from the iPad's own accessibility settings.
    init(
        id: UUID = UUID(),
        child: ChildProfile? = nil,
        dailyTimeLimit: Int? = 30,
        fontStyle: ReadingFont = .andika,
        fontSize: Double = 1.0,
        letterSpacing: Double = 0.05,
        voiceSpeed: Double = 0.9,
        backgroundTheme: BackgroundTheme = .cream,
        reducedMotion: Bool = UIAccessibility.isReduceMotionEnabled,
        highContrast: Bool = UIAccessibility.isDarkerSystemColorsEnabled,
        buddy: Buddy = .sprig,
        soundEnabled: Bool = true,
        musicEnabled: Bool = false
    ) {
        self.id = id
        self.child = child
        self.dailyTimeLimit = dailyTimeLimit
        self.fontStyleRaw = fontStyle.rawValue
        self.fontSize = fontSize
        self.letterSpacing = letterSpacing
        self.voiceSpeed = voiceSpeed
        self.backgroundThemeRaw = backgroundTheme.rawValue
        self.reducedMotion = reducedMotion
        self.highContrast = highContrast
        self.buddyID = buddy.rawValue
        self.soundEnabled = soundEnabled
        self.musicEnabled = musicEnabled
    }
}

// MARK: 03 LearningPath

/// One node (a letter lesson or a checkpoint) on the child's personalised path.
/// Created on B6 from the assessment; updated on C10 Lesson Complete and C13 Checkpoint Result.
/// Only one node is `available` or `inProgress` at a time.
@Model
final class LearningPath {
    /// Primary key. `LearningSession.pathNodeID` points here.
    @Attribute(.unique) var id: UUID
    var child: ChildProfile?
    /// Position on the path; C1 draws nodes in this order.
    var sequenceOrder: Int
    var nodeTypeRaw: String
    /// The letter taught, lowercase; nil for checkpoints. The matching Lesson has the same `letter`.
    var letter: String?
    /// The letters a checkpoint covers, lowercase; empty for lessons.
    var checkpointLetters: [String]
    var statusRaw: String
    /// Best stars over all attempts. Each attempt's own stars are on LearningSession.
    var starsEarned: Int
    var completedAt: Date?

    var nodeType: PathNodeType {
        get { PathNodeType(rawValue: nodeTypeRaw) ?? .lesson }
        set { nodeTypeRaw = newValue.rawValue }
    }

    var status: PathNodeStatus {
        get { PathNodeStatus(rawValue: statusRaw) ?? .locked }
        set { statusRaw = newValue.rawValue }
    }

    init(
        id: UUID = UUID(),
        child: ChildProfile? = nil,
        sequenceOrder: Int,
        nodeType: PathNodeType,
        letter: String? = nil,
        checkpointLetters: [String] = [],
        status: PathNodeStatus = .locked,
        starsEarned: Int = 0,
        completedAt: Date? = nil
    ) {
        self.id = id
        self.child = child
        self.sequenceOrder = sequenceOrder
        self.nodeTypeRaw = nodeType.rawValue
        self.letter = letter?.lowercased()
        self.checkpointLetters = checkpointLetters.map { $0.lowercased() }
        self.statusRaw = status.rawValue
        self.starsEarned = starsEarned
        self.completedAt = completedAt
    }
}

// MARK: 04 Lesson

/// The fixed teaching content of one letter lesson. The same for every child, so it is not
/// saved per child: it is read from Lessons.json shipped inside the app (§5 fix 7).
/// Found with `lesson.letter == pathNode.letter`.
struct Lesson: Codable, Identifiable, Hashable {
    /// Primary key, e.g. "lesson_b".
    let id: String
    /// Target letter, lowercase.
    let letter: String
    let story: String
    let storyAudio: String
    let image: String
    /// The letter sound as text, e.g. "/b/".
    let sound: String
    let exampleWord: String
    let wordAudio: String
    /// The lesson's steps in order. `LearningSession.currentStep` is an index into this list.
    let activities: [ActivityType]
}

// MARK: 05 AssessmentResult

/// The child's starting point for one letter and skill: a summary of the assessment games.
/// Written once on B6 and never changed (the setters are private), so D2 can show "start vs now".
@Model
final class AssessmentResult {
    /// Primary key.
    @Attribute(.unique) var id: UUID
    var child: ChildProfile?
    private(set) var letter: String
    private(set) var skillRaw: String
    private(set) var totalQuestions: Int
    private(set) var correctAnswers: Int
    private(set) var incorrectAnswers: Int
    /// Skipped plus unscorable answers. Many of these make the level "uncertain", not "needs practice".
    private(set) var skippedQuestions: Int
    private(set) var difficultyLevelRaw: String
    private(set) var assessedAt: Date

    var skill: Skill { Skill(rawValue: skillRaw) ?? .soundToLetter }
    var difficultyLevel: AssessmentLevel { AssessmentLevel(rawValue: difficultyLevelRaw) ?? .uncertain }

    init(
        id: UUID = UUID(),
        child: ChildProfile? = nil,
        letter: String,
        skill: Skill,
        totalQuestions: Int,
        correctAnswers: Int,
        incorrectAnswers: Int,
        skippedQuestions: Int,
        difficultyLevel: AssessmentLevel,
        assessedAt: Date = .now
    ) {
        self.id = id
        self.child = child
        self.letter = letter.lowercased()
        self.skillRaw = skill.rawValue
        self.totalQuestions = totalQuestions
        self.correctAnswers = correctAnswers
        self.incorrectAnswers = incorrectAnswers
        self.skippedQuestions = skippedQuestions
        self.difficultyLevelRaw = difficultyLevel.rawValue
        self.assessedAt = assessedAt
    }
}

// MARK: 06 LetterSkillStatus

/// The child's current level for one letter and skill: the live picture used by the dashboard
/// and practice. Created on B6 from the AssessmentResult; updated after every scored answer.
@Model
final class LetterSkillStatus {
    /// Primary key.
    @Attribute(.unique) var id: UUID
    var child: ChildProfile?
    var letter: String
    var skillRaw: String
    var currentLevelRaw: String
    /// Independent correct answers in a row. Moves the level up.
    var correctStreak: Int
    /// Errors under the current rule. Moves the level down to needsPractice.
    var errorCount: Int
    var lastPractisedAt: Date?
    /// When the skill became secure.
    var masteredAt: Date?

    var skill: Skill {
        get { Skill(rawValue: skillRaw) ?? .soundToLetter }
        set { skillRaw = newValue.rawValue }
    }

    var currentLevel: SkillLevel {
        get { SkillLevel(rawValue: currentLevelRaw) ?? .learning }
        set { currentLevelRaw = newValue.rawValue }
    }

    init(
        id: UUID = UUID(),
        child: ChildProfile? = nil,
        letter: String,
        skill: Skill,
        currentLevel: SkillLevel,
        correctStreak: Int = 0,
        errorCount: Int = 0,
        lastPractisedAt: Date? = nil,
        masteredAt: Date? = nil
    ) {
        self.id = id
        self.child = child
        self.letter = letter.lowercased()
        self.skillRaw = skill.rawValue
        self.currentLevelRaw = currentLevel.rawValue
        self.correctStreak = correctStreak
        self.errorCount = errorCount
        self.lastPractisedAt = lastPractisedAt
        self.masteredAt = masteredAt
    }
}

// MARK: 07 LearningSession

/// One attempt from start to finish (the assessment, a lesson or a checkpoint): keeps history,
/// that attempt's stars, and the step to resume from after an interruption.
/// One per attempt, not per question.
@Model
final class LearningSession {
    /// Primary key. Each ResponseRecord's `session` points here.
    @Attribute(.unique) var id: UUID
    var child: ChildProfile?
    /// The LearningPath node this attempt is for; nil for the assessment.
    var pathNodeID: UUID?
    var sessionTypeRaw: String
    var startedAt: Date
    /// nil while unfinished, so C1 can offer "continue".
    var endedAt: Date?
    /// Active learning time in seconds.
    var duration: Int
    /// The step to resume at (an index into the lesson's activities).
    var currentStep: Int
    var statusRaw: String
    /// Stars from this attempt. The best is copied to LearningPath.starsEarned.
    var starsEarned: Int
    /// Checkpoint passed or not; nil for assessments and lessons.
    var passed: Bool?

    /// Every answer given in this attempt. Deleting the session deletes them too.
    @Relationship(deleteRule: .cascade, inverse: \ResponseRecord.session)
    var responses: [ResponseRecord] = []

    var sessionType: SessionType {
        get { SessionType(rawValue: sessionTypeRaw) ?? .lesson }
        set { sessionTypeRaw = newValue.rawValue }
    }

    var status: SessionStatus {
        get { SessionStatus(rawValue: statusRaw) ?? .inProgress }
        set { statusRaw = newValue.rawValue }
    }

    init(
        id: UUID = UUID(),
        child: ChildProfile? = nil,
        pathNodeID: UUID? = nil,
        sessionType: SessionType,
        startedAt: Date = .now,
        endedAt: Date? = nil,
        duration: Int = 0,
        currentStep: Int = 0,
        status: SessionStatus = .inProgress,
        starsEarned: Int = 0,
        passed: Bool? = nil
    ) {
        self.id = id
        self.child = child
        self.pathNodeID = pathNodeID
        self.sessionTypeRaw = sessionType.rawValue
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.duration = duration
        self.currentStep = currentStep
        self.statusRaw = status.rawValue
        self.starsEarned = starsEarned
        self.passed = passed
    }
}

// MARK: 08 ResponseRecord

/// The raw evidence: one answer, including every retry and skip. Scores, stars, levels and
/// mix-ups are all calculated from these. Append-only: the setters are private.
@Model
final class ResponseRecord {
    /// Primary key.
    @Attribute(.unique) var id: UUID
    /// The attempt this answer belongs to (the child is `session.child`).
    var session: LearningSession?
    /// Shared by retries of the same question, so a retry isn't counted as a new question.
    private(set) var itemID: UUID
    private(set) var activityTypeRaw: String
    private(set) var skillRaw: String
    private(set) var targetLetter: String
    private(set) var expectedAnswer: String
    /// nil when skipped.
    private(set) var givenAnswer: String?
    private(set) var outcomeRaw: String
    /// 1 = first try, 2 or more = retry.
    private(set) var attemptNumber: Int
    /// The answer had been shown before, so a correct answer is not independent.
    private(set) var answerRevealed: Bool
    /// Correct without help. Feeds LetterSkillStatus.correctStreak.
    private(set) var isIndependent: Bool
    /// Speech or handwriting recognition confidence (0–1). Low confidence → unscorable.
    private(set) var recognitionConfidence: Double?
    /// Seconds taken to answer.
    private(set) var responseTime: Double?
    private(set) var createdAt: Date

    var activityType: ActivityType { ActivityType(rawValue: activityTypeRaw) ?? .listenMatch }
    var skill: Skill { Skill(rawValue: skillRaw) ?? activityType.skill }
    var outcome: ResponseOutcome { ResponseOutcome(rawValue: outcomeRaw) ?? .unscorable }

    /// `skill` defaults to the skill the activity measures (data model §4.3).
    init(
        id: UUID = UUID(),
        session: LearningSession? = nil,
        itemID: UUID,
        activityType: ActivityType,
        skill: Skill? = nil,
        targetLetter: String,
        expectedAnswer: String,
        givenAnswer: String?,
        outcome: ResponseOutcome,
        attemptNumber: Int = 1,
        answerRevealed: Bool = false,
        isIndependent: Bool,
        recognitionConfidence: Double? = nil,
        responseTime: Double? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.session = session
        self.itemID = itemID
        self.activityTypeRaw = activityType.rawValue
        self.skillRaw = (skill ?? activityType.skill).rawValue
        self.targetLetter = targetLetter.lowercased()
        self.expectedAnswer = expectedAnswer
        self.givenAnswer = givenAnswer
        self.outcomeRaw = outcome.rawValue
        self.attemptNumber = attemptNumber
        self.answerRevealed = answerRevealed
        self.isIndependent = isIndependent
        self.recognitionConfidence = recognitionConfidence
        self.responseTime = responseTime
        self.createdAt = createdAt
    }
}

// MARK: 09 ScreenTime

/// One period of Child Mode use, so parents can see it (D3) and the daily limit can be enforced (C15).
/// Started when Child Mode opens; closed when the child leaves or the app goes to the background.
@Model
final class ScreenTime {
    /// Primary key.
    @Attribute(.unique) var id: UUID
    var child: ChildProfile?
    var startedAt: Date
    /// nil while still in use.
    var endedAt: Date?
    /// Active seconds, idle time excluded.
    var activeDuration: Int
    /// When the daily limit locked Child Mode (C15), or the parent pressed "Lock now" (D3).
    var lockedAt: Date?

    init(
        id: UUID = UUID(),
        child: ChildProfile? = nil,
        startedAt: Date = .now,
        endedAt: Date? = nil,
        activeDuration: Int = 0,
        lockedAt: Date? = nil
    ) {
        self.id = id
        self.child = child
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.activeDuration = activeDuration
        self.lockedAt = lockedAt
    }
}

// MARK: - Stand-ins used by today's screens
//
// The built screens still read these two. They are replaced by ChildSettings and LearningPath
// once the app knows which child is playing (A6 Choose Learner). Until then there is no
// ChildProfile to hang the new records on. AppSettings also holds the reading voice and pitch,
// which the data model has no fields for yet.

// MARK: AppSettings

/// Settings chosen by the parent on the Settings screen (Frame 129) and saved on the device.
/// The reading voice, page tint, reading comfort (text size, calmer motion) and the daily reminder.
@Observable
final class AppSettings {
    static let shared = AppSettings()

    /// Sarvam voice id (bulbul:v3), e.g. "priya".
    var voice: String { didSet { save() } }
    /// Voice speed multiplier: 0.75 (slow) … 1.0 (normal) … 1.25 (fast).
    var voiceSpeed: Double { didSet { save() } }
    /// Voice pitch: -0.3 (lower) … 0 (normal) … 0.3 (higher).
    var voicePitch: Double { didSet { save() } }
    var pageTint: PageTint { didSet { save() } }

    // Reading comfort (applied to the whole app, see AppComfort).
    /// Text size: 1.0 (normal), 1.15 (large), 1.3 (extra large). See TextSize.scaled.
    var textScale: Double { didSet { save() } }
    /// Calms moving effects: background waves, pulsing hints, wobbles (on top of iOS Reduce Motion).
    var reduceAnimations: Bool { didSet { save() } }

    // Daily reminder (a local notification, see ReminderService).
    var reminderOn: Bool { didSet { save() } }
    /// Minutes after midnight, e.g. 18 * 60 = 6:00 PM.
    var reminderMinutes: Int { didSet { save() } }

    /// Voices the parent can pick from (Sarvam bulbul:v3 Indian English voices).
    static let voices: [String] = ["priya", "ritu", "neha", "kavya", "simran", "shruti", "shubh", "aditya", "rahul"]

    static let speedRange: ClosedRange<Double> = 0.75...1.25
    static let pitchRange: ClosedRange<Double> = -0.3...0.3

    private let defaults = UserDefaults.standard

    private init() {
        voice = defaults.string(forKey: "settings.voice") ?? "priya"
        voiceSpeed = defaults.object(forKey: "settings.voiceSpeed") as? Double ?? 1.0
        voicePitch = defaults.object(forKey: "settings.voicePitch") as? Double ?? 0
        pageTint = PageTint(rawValue: defaults.string(forKey: "settings.pageTint") ?? "") ?? .white
        textScale = defaults.object(forKey: "settings.textScale") as? Double ?? 1.0
        reduceAnimations = defaults.bool(forKey: "settings.reduceAnimations")
        reminderOn = defaults.bool(forKey: "settings.reminderOn")
        reminderMinutes = defaults.object(forKey: "settings.reminderMinutes") as? Int ?? 18 * 60
    }

    private func save() {
        defaults.set(voice, forKey: "settings.voice")
        defaults.set(voiceSpeed, forKey: "settings.voiceSpeed")
        defaults.set(voicePitch, forKey: "settings.voicePitch")
        defaults.set(pageTint.rawValue, forKey: "settings.pageTint")
        defaults.set(textScale, forKey: "settings.textScale")
        defaults.set(reduceAnimations, forKey: "settings.reduceAnimations")
        defaults.set(reminderOn, forKey: "settings.reminderOn")
        defaults.set(reminderMinutes, forKey: "settings.reminderMinutes")
    }
}

/// The four page tints from Figma Frame 129.
enum PageTint: String, CaseIterable, Identifiable {
    case white, cream, mint, sky

    var id: String { rawValue }

    /// Page background for this tint.
    var background: Color {
        switch self {
        case .white: Color(hex: 0xF5F7FA)
        case .cream: Color(hex: 0xFDF6E3)
        case .mint:  Color(hex: 0xEAF5E8)
        case .sky:   Color(hex: 0xEAF0FD)
        }
    }

    /// Swatch fill and border, as drawn in the "Page tint" row.
    var swatch: Color {
        switch self {
        case .white: .white
        case .cream: Color(hex: 0xFDF3D4)
        case .mint:  Color(hex: 0xE5F2E3)
        case .sky:   Color(hex: 0xE6EDFC)
        }
    }

    var swatchBorder: Color {
        switch self {
        case .white: Color(hex: 0xD5DAE3)
        case .cream: Color(hex: 0xE8C66A)
        case .mint:  Color(hex: 0x9FCF98)
        case .sky:   Color(hex: 0x9DB4EC)
        }
    }

    var name: String {
        switch self {
        case .white: "White"
        case .cream: "Cream"
        case .mint:  "Mint"
        case .sky:   "Sky"
        }
    }
}

// MARK: LearningProgress

/// Which letters of Unit 1 the child has finished (shared by the Learning Path map, the
/// lesson flow and the parent Dashboard). Saved on this device.
@Observable
final class LearningProgress {
    static let shared = LearningProgress()

    /// The units of the course. Only Unit 1 has content so far; Units 2 and 3 are shown
    /// locked (on the map and in the parent Dashboard) until the unit before them is finished.
    static let unitCount = 3

    /// True when every letter of Unit 1 is finished (Unit 2 would open then).
    var unitOneFinished: Bool { Self.unitLetters.allSatisfy { completed.contains($0) } }

    /// The letters on the Unit 1 map, in order (from Figma Frame 126).
    static let unitLetters: [Character] = ["B", "D", "E", "F", "G", "I", "K"]

    /// On first launch B starts as done, as in the design, so the child begins at D
    /// (the only letter with a full lesson so far).
    private(set) var completed: Set<Character>
    /// Stars earned per finished letter.
    private(set) var stars: [Character: Int]

    /// The first letter not finished yet.
    var current: Character? { Self.unitLetters.first { !completed.contains($0) } }

    /// All stars earned so far.
    var totalStars: Int { stars.values.reduce(0, +) }

    private static let completedKey = "progress.completed"
    private static let starsKey = "progress.stars"
    private let defaults = UserDefaults.standard

    private init() {
        if let saved = defaults.string(forKey: Self.completedKey) {
            completed = Set(saved)
            let savedStars = defaults.dictionary(forKey: Self.starsKey) as? [String: Int] ?? [:]
            stars = Dictionary(uniqueKeysWithValues: savedStars.compactMap { key, value in
                key.first.map { ($0, value) }
            })
        } else {
            completed = ["B"]
            stars = ["B": 3]
        }
    }

    func complete(_ letter: Character, stars count: Int = 3) {
        completed.insert(letter)
        stars[letter] = max(stars[letter] ?? 0, count)
        save()
    }

    private func save() {
        defaults.set(String(completed.sorted()), forKey: Self.completedKey)
        defaults.set(Dictionary(uniqueKeysWithValues: stars.map { (String($0.key), $0.value) }),
                     forKey: Self.starsKey)
    }
}

// MARK: - Game state
//
// The rules and state of one round of a game, kept in memory while the child plays. Not part of
// the saved data model: what a round produces is saved as ResponseRecords.

// MARK: TapTheLetterGame

/// Rules for "Listen and touch the letter" (Frame 117).
///
/// Each round deals 16 different random letters (A–Z) and picks one of them as the target.
/// The voice says the target; the child touches a tile. A wrong tile is never a "fail": the
/// child just hears which letter it was and tries again. After two misses the target glows
/// softly as a hint.
@Observable
final class TapTheLetterGame {
    static let tileCount = 16
    private static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")

    private(set) var letters: [Character] = []
    private(set) var target: Character = "A"
    private(set) var round = 0
    /// True once the target has been found in this round.
    private(set) var isSolved = false
    /// Tiles touched by mistake in this round.
    private(set) var missed: Set<Character> = []
    private(set) var totalFound = 0

    /// After two misses, the target tile gets a gentle glow.
    var showsHint: Bool { !isSolved && missed.count >= 2 }

    enum TapResult { case correct, wrong, ignored }

    init() { newRound() }

    func newRound() {
        letters = Array(Self.alphabet.shuffled().prefix(Self.tileCount))
        let previous = round > 0 ? target : nil
        target = letters.filter { $0 != previous }.randomElement() ?? letters[0]
        missed = []
        isSolved = false
        round += 1
    }

    func tap(_ letter: Character) -> TapResult {
        guard !isSolved, letters.contains(letter) else { return .ignored }
        if letter == target {
            isSolved = true
            totalFound += 1
            return .correct
        }
        missed.insert(letter)
        return .wrong
    }
}

// MARK: SoundSafariSession

/// Tracks the child's way through the Sound Safari sentence, one letter at a time.
///
/// The highlight always moves forward: a right letter turns green, a wrong one red.
/// The speech recogniser feeds it with `heard(_:)`; six quiet seconds call `skipLetter()`.
@Observable
final class SoundSafariSession {
    /// One letter of the sentence.
    struct Letter: Identifiable, Equatable {
        /// Position in the whole sentence: 0 is the T of "The".
        let id: Int
        /// Index of the word it belongs to.
        let word: Int
        /// The letter as written in the sentence ("T", "h", "e").
        let shown: Character
        /// nil until answered; then true (said right) or false (said wrong or skipped).
        var isRight: Bool?

        /// The letter in capitals, as the child names it.
        var capital: Character { Character(shown.uppercased()) }
    }

    static let pangram = "The quick brown fox jumps over the lazy dog."

    /// The sentence word by word, as written: "The", "quick", … "dog."
    let words: [String]
    /// Every letter of the sentence, in reading order.
    private(set) var allLetters: [Letter]
    /// Id of the letter to say now; nil once the sentence is finished.
    private(set) var current: Int?
    /// Whether the latest answer was right; nil before the first answer.
    private(set) var lastAnswer: Bool?
    /// Letters said right, in order, in capitals.
    private(set) var correctLetters: [Character] = []
    /// Letters said wrong or skipped, in order, in capitals.
    private(set) var wrongLetters: [Character] = []

    init(sentence: String = SoundSafariSession.pangram) {
        words = sentence.split(separator: " ").map(String.init)
        var letters: [Letter] = []
        for (wordIndex, word) in words.enumerated() {
            for character in word where character.isLetter {
                letters.append(Letter(id: letters.count, word: wordIndex, shown: character))
            }
        }
        allLetters = letters
        current = letters.isEmpty ? nil : 0
    }

    var isFinished: Bool { current == nil }

    /// Index of the word holding the highlight. Once the sentence is finished it is
    /// `words.count`, one past the last word, so no word glows.
    var currentWord: Int { current.map { allLetters[$0].word } ?? words.count }

    /// The letter to say now, in capitals.
    var currentLetter: Character? { current.map { allLetters[$0].capital } }

    /// How many letters were said right.
    var score: Int { correctLetters.count }

    /// The letters of one word, in order. Empty for an index outside the sentence.
    func letters(inWord word: Int) -> [Letter] {
        allLetters.filter { $0.word == word }
    }

    // MARK: - Input

    /// The recogniser wrote down `spoken`. If it sounds like a letter, it answers the current one.
    ///
    /// • Reading the whole glowing word ("quick") counts as right for each of its letters not
    ///   answered yet.
    /// • Letters said quickly can arrive as one chunk in capitals ("TH"). They count only when
    ///   they are exactly the next letters of the glowing word; any other chunk ("OK", which is
    ///   how the recogniser often writes "okay") is ignored, so chatter is never marked wrong.
    /// • Other words that aren't letters ("okay", "um", "brown") are ignored too.
    func heard(_ spoken: String) {
        guard let index = current else { return }
        let word = allLetters[index].word
        let remaining = String(allLetters[index...].prefix { $0.word == word }.map(\.capital))
        let said = spoken.filter(\.isLetter)

        if said.count > 1, said.uppercased() == String(letters(inWord: word).map(\.capital)) {
            while let next = current, allLetters[next].word == word {
                answer(with: [allLetters[next].capital])
            }
            return
        }

        let single = LetterSoundMatcher.candidates(for: spoken)
        if !single.isEmpty {
            answer(with: single)
            return
        }

        guard (2...4).contains(said.count), said == said.uppercased(),
              remaining.hasPrefix(said) else { return }
        for letter in said {
            answer(with: [letter])
        }
    }

    /// Six quiet seconds: the current letter counts as wrong and the highlight moves on.
    func skipLetter() {
        answer(with: [])
    }

    /// Back to the T of "The", with every letter unanswered.
    func restart() {
        for index in allLetters.indices {
            allLetters[index].isRight = nil
        }
        current = allLetters.isEmpty ? nil : 0
        lastAnswer = nil
        correctLetters = []
        wrongLetters = []
    }

    /// Marks the current letter right when `candidates` contains it (otherwise wrong)
    /// and moves the highlight to the next letter.
    private func answer(with candidates: Set<Character>) {
        guard let index = current else { return }
        let letter = allLetters[index].capital
        let isRight = candidates.contains(letter)
        allLetters[index].isRight = isRight
        lastAnswer = isRight
        if isRight {
            correctLetters.append(letter)
        } else {
            wrongLetters.append(letter)
        }
        current = index + 1 < allLetters.count ? index + 1 : nil
    }
}

// MARK: BubblePopGame

/// Game state for "Bubble Pop" (Figma: Group 91).
/// The child pops every bubble with the target letter (d) and leaves the look-alikes (b, p, q, o).
@Observable
final class BubblePopGame {
    struct Bubble: Identifiable, Equatable {
        let id: Int
        let letter: Character
        /// Index into the bubble colour palette.
        let tint: Int
        /// Centre position as a fraction of the play area (0…1).
        let x: CGFloat
        let y: CGFloat
        /// Diameter at Figma scale (points at 1366 × 1024).
        let size: CGFloat
        var isPopped = false
        /// Changes every time this bubble is tapped by mistake; drives the "wrong" animation.
        var wrongTap: UUID?
    }

    enum TapResult {
        case correct
        case wrong
        /// The very first mistake: no life is lost, the hearts appear and a guide is shown.
        case forgivenMistake
        case complete
        case ignored
    }

    let target: Character = "d"
    private(set) var bubbles: [Bubble] = []
    /// Ids of the target bubbles popped so far, in order. Each one fills a slot.
    private(set) var found: [Int] = []
    private(set) var hearts = 3
    let maxHearts = 3
    /// Hearts stay hidden until the first mistake, so the child starts without pressure.
    /// That first mistake is forgiven; after it, each mistake costs one heart.
    private(set) var heartsVisible = false
    /// Goes up on every wrong tap; the instruction uses it to flash the target letter.
    private(set) var mistakes = 0
    /// The bubble currently showing its "That's b" hint, if any.
    private(set) var hintBubbleID: Int?
    private(set) var isComplete = false

    var totalTargets: Int { bubbles.filter { $0.letter == target }.count }

    init() { reset() }

    /// Layout and colours follow the Figma frame.
    private static let layout: [(Character, Int, CGFloat, CGFloat, CGFloat)] = [
        ("p", 0, 0.24, 0.22, 144),
        ("b", 1, 0.41, 0.18, 152),
        ("d", 2, 0.59, 0.30, 165),
        ("q", 3, 0.76, 0.18, 144),
        ("d", 3, 0.20, 0.78, 165),
        ("o", 4, 0.35, 0.70, 152),
        ("b", 0, 0.51, 0.66, 167),
        ("d", 1, 0.69, 0.70, 137),
        ("d", 2, 0.84, 0.61, 152),
    ]

    func reset() {
        bubbles = Self.layout.enumerated().map { index, item in
            Bubble(id: index, letter: item.0, tint: item.1, x: item.2, y: item.3, size: item.4)
        }
        found = []
        hearts = maxHearts
        heartsVisible = false
        mistakes = 0
        hintBubbleID = nil
        isComplete = false
    }

    /// Handles a tap. Animations are applied by the view.
    func tap(_ id: Int) -> TapResult {
        guard !isComplete, let index = bubbles.firstIndex(where: { $0.id == id }),
              !bubbles[index].isPopped else { return .ignored }

        if bubbles[index].letter == target {
            bubbles[index].isPopped = true
            found.append(id)
            if hintBubbleID != nil { hintBubbleID = nil }
            if found.count == totalTargets {
                return .complete
            }
            return .correct
        }

        bubbles[index].wrongTap = UUID()
        mistakes += 1
        hintBubbleID = id
        if !heartsVisible {
            heartsVisible = true
            return .forgivenMistake
        }
        hearts = max(0, hearts - 1)
        return .wrong
    }

    func markComplete() { isComplete = true }

    /// A target bubble that hasn't been popped yet, for the guide to point at.
    var nextTarget: Bubble? {
        bubbles.first { $0.letter == target && !$0.isPopped }
    }

    func clearHint(for id: Int) {
        if hintBubbleID == id { hintBubbleID = nil }
    }
}

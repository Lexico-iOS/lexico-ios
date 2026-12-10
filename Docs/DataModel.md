# Data model in Swift: what we built and why

This explains how the team's data model (`Data_model.pdf`, 12 models) was turned into Swift, for code review.

**Files changed**
- `Dyslexic/Models/ChildModels.swift`: models 01, 03–10, plus the code today's screens still use
- `Dyslexic/Models/ParentModels.swift`: models 02, 11, 12
- `Dyslexic/App/DyslexicApp.swift`: sets up the on-device database (`.modelContainer`)

No screen was changed. The app builds with no new warnings, and the models were tested at runtime (see "How we checked it").

---

## 1. Which file each model is in

The rule is simple. **Parent file:** the grown-up's account and the Parent Mode home-activity feature. **Child file:** everything about one child's learning and experience.

| # | Model | File | Saved where |
|---|---|---|---|
| 01 | ChildProfile | Child | SwiftData (on the iPad) |
| 02 | ParentAccount | Parent | SwiftData copy; sign-in is Firebase |
| 03 | LearningPath | Child | SwiftData |
| 04 | Lesson | Child | JSON shipped in the app (not per child) |
| 05 | AssessmentResult | Child | SwiftData |
| 06 | LetterSkillStatus | Child | SwiftData |
| 07 | LearningSession | Child | SwiftData |
| 08 | ResponseRecord | Child | SwiftData |
| 09 | ScreenTime | Child | SwiftData |
| 10 | ChildSettings | Child | SwiftData |
| 11 | HomeActivity | Parent | JSON shipped in the app (not per family) |
| 12 | ParentObservation | Parent | SwiftData |

`ChildSettings` is in the child file even though the parent edits it: it is one record per child, and every child screen reads it.

---

## 2. How SQL ideas map to Swift

Swift has no `PRIMARY KEY` or `FOREIGN KEY` keywords, but SwiftData (the database the PDF names) has an equivalent for each.

| SQL idea | What we used | Example |
|---|---|---|
| Table | A `@Model` class (saved data) or a `Codable` struct (app content read from JSON) | `@Model final class LearningSession` |
| Primary key | `@Attribute(.unique) var id` | `@Attribute(.unique) var id: UUID` |
| Foreign key | A relationship property pointing at the other object | `var child: ChildProfile?` |
| One-to-many | A list on the "one" side, with `inverse:` so both ends stay in step | `child.sessions` ↔ `session.child` |
| `ON DELETE CASCADE` | `@Relationship(deleteRule: .cascade)` | Deleting a child deletes all their records |
| `CHECK (status IN (...))` | An `enum`, so code cannot save a value outside the list | `enum SessionStatus { case inProgress, completed, abandoned }` |

**Why a relationship instead of storing `childID`?** SwiftData keeps both ends in step automatically. When a session is added, `child.sessions` updates by itself. A cascade delete also only works through relationships.

**The delete chain (PDF §5 fix 5):**
```
ParentAccount ──cascade──▶ ChildProfile ──cascade──▶ ChildSettings, LearningPath, AssessmentResult,
                                                     LetterSkillStatus, ScreenTime, ParentObservation,
                                                     LearningSession ──cascade──▶ ResponseRecord
```
"Delete child" (D8) and "Delete account" both remove everything underneath. The App Store requires apps with sign-up to offer account deletion.

---

## 3. Decisions a reviewer will ask about

### 3.1 No date of birth
`ChildProfile` has **no `birthYear`**, because the app does not ask for it (team decision). This has two effects:
- D1's "Age 7" label and the PDF's "age-suitable word and story choice" now have no data source. Either remove them from the designs or decide another way to choose content.
- It is less personal data about a child, which is good for privacy.

### 3.2 Fixed-list fields are stored as text and read as an enum
Every field with a fixed list of values (§4.2) is written like this:
```swift
var statusRaw: String                          // what is saved
var status: SessionStatus {                    // what code uses
    get { SessionStatus(rawValue: statusRaw) ?? .inProgress }
    set { statusRaw = newValue.rawValue }
}
```
- **Why not store the enum directly?** SwiftData queries (`#Predicate`) cannot reliably filter on enum properties. Parent screens need queries such as "unfinished sessions" or "wrong answers for b", and those work on the string.
- **Why keep the enum?** So a typo like `"inprogress"` cannot be saved, as §4.2 asks.
- The PDF already names two fields this way (`onboardingStateRaw`, `authProviderRaw`). We applied the same pattern to every list field for consistency.

### 3.3 `child` is optional (`ChildProfile?`), though the PDF shows it as required
SwiftData needs to-one relationships to be optional so it can link and unlink both ends and run cascade deletes. In practice no record is created without a child; every initializer accepts one.

### 3.4 "Never changed" is enforced by the compiler
The PDF says AssessmentResult is "never updated", ResponseRecord is "append only", and ParentObservation is "never" edited. Their data fields use `private(set)`, so any code that tries to change them after creation won't compile.

### 3.5 Lesson and HomeActivity are plain structs, not database tables
They are the same for every child, so they ship as `Lessons.json` and `HomeActivities.json` inside the app (PDF §5 fix 7). Updating content then needs no database migration. Records that refer to them store their id:
- `ParentObservation.homeActivityID` (a String)
- A LearningPath node finds its lesson by `lesson.letter == node.letter`

### 3.6 Fixes from PDF §5 that are needed to express the model in Swift
| Fix | What we did |
|---|---|
| 1. `Activity` type doesn't exist | `Lesson.activities: [ActivityType]`, an enum of the 10 activities in §4.2 |
| 2. One fixed list of skill names | `enum Skill` with the four codes; `skill.title` gives the parent-facing name |
| 5. Cascade delete | Relationship lists on ChildProfile, ParentAccount and LearningSession (section 2) |
| 6. Lowercase letters | Initializers lowercase every letter they store ("B" → "b") |
| 7. Content as JSON | Lesson and HomeActivity are `Codable` structs |

§4.3 ("which activity measures which skill") is built in as `ActivityType.skill`, and a ResponseRecord's `skill` defaults to it.

### 3.7 Smaller choices
- **`LearningPath` keeps its name.** The PDF suggests `PathNode` may read better; renaming is easy if the team agrees.
- **`LearningSession.pathNodeID` stays a UUID, as in the PDF**, rather than a relationship.
- **`ResponseRecord` has no `child` field (as in the PDF).** The child is reached through `session.child`.
- **ChildSettings defaults are the PDF's example record:** andika, 1.0, 0.05, 0.9, cream, sprig, 30-minute limit. Reduce Motion and High Contrast start from the iPad's own accessibility settings, as the PDF says.
- **One `LetterSkillStatus` per child, letter and skill is not enforced by the database.** SwiftData's compound `#Unique` needs iOS 18, and the app supports iOS 17. The code that creates these records (B6) must check for an existing one first.

---

## 4. Not done yet, and why

| Item | Why it's not done | What's needed |
|---|---|---|
| Screens still use `AppSettings` and `LearningProgress` (kept, unchanged, in ChildModels.swift under "Stand-ins") | ChildSettings and LearningPath belong to a child, and the app doesn't yet know which child is playing (A6 Choose Learner is still a placeholder) | Build A4/A6, then move Settings (34) and the Learning Path (04) onto the new models |
| Voice choice and voice pitch | The app has them (Settings screen), but the data model has no fields for them | Team decision: add `voiceID` and `voicePitch` to ChildSettings, or drop the feature |
| Page tint names | Current screens use white/cream/mint/sky; the data model uses white/cream/blue/green | Unify when Settings moves to ChildSettings |
| §5 fix 3 (mastery rule fields) | "4 of the last 5" can't be calculated from `correctStreak` | Team decision |
| §5 fix 4 (goals, bedtime fields) | D7 and D3 have nowhere to save | Team decision |
| §5 fix 8 (`consentAcceptedAt`) | Not in the 12 models | **Recommended:** India's DPDP Act 2023 requires verifiable parental consent before processing a child's data |
| §5 fixes 9, 11 (sound audio file, handwriting file) | Not needed by any built screen yet | Add when C3/C8 and D2 are built |
| Level rule, mastery rule, checkpoint pass marks | The PDF lists them as "still to decide" | Keep them out of the models, in one rules file |
| Firebase | Not added to the project yet | `ParentAccount.id` is ready to hold the Firebase UID |
| `Lessons.json`, `HomeActivities.json` | Content not written yet | The structs show the expected JSON shape |

---

## 5. How we checked it

1. **Build:** a clean build succeeds, with the same 4 warnings as before the change (all from the Vision framework) and none in the models.
2. **Runtime test in the iPad simulator.** A temporary test, removed afterwards, built the PDF's example family (Priya, Rahul, Anya) in an in-memory database and passed all 28 checks:
   - Every relationship works both ways (parent ↔ children, child ↔ settings, session ↔ responses, and the rest)
   - Letters are saved lowercase, and enum accessors read and write the raw strings correctly
   - `#Predicate` queries on the raw fields work: the unfinished session, and the "expected b, given d" mix-up
   - Lesson and HomeActivity decode from JSON in the PDF's format
   - Inserting a second child with the same id updates the existing child instead of adding a copy
   - **Deleting Rahul removed all 9 kinds of records that belonged to him, and nothing of Anya's or Priya's**
   - Deleting Priya removed her account and Anya
3. **First launch:** SwiftData created the database file. CoreData prints some "error" lines on the very first launch, then "Recovery attempt … was successful!": it is creating the empty Application Support folder. A second launch printed no errors.

import SwiftData
import SwiftUI

@main
struct DyslexicApp: App {
    var body: some Scene {
        WindowGroup {
            // Sign In → Who's using? → child journey (assessment first) or parent area.
            // For the list of every screen while building, use RootView() here instead.
            AppFlow()
                .modifier(AppComfort())   // screen colour, reduce animations (text size: TextSize)
        }
        // The on-device database for the data model (ChildModels.swift, ParentModels.swift).
        // Lesson and HomeActivity are app content read from JSON, so they are not listed.
        .modelContainer(for: [
            ParentAccount.self,
            ChildProfile.self,
            ChildSettings.self,
            LearningPath.self,
            AssessmentResult.self,
            LetterSkillStatus.self,
            LearningSession.self,
            ResponseRecord.self,
            ScreenTime.self,
            ParentObservation.self,
        ])
    }
}

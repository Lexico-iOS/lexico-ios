import SwiftUI

struct ContentView: View {
    @State private var showAssessment = true
    @State private var assessmentKey = UUID()

    var body: some View {
        if showAssessment {
            SoundSafariView(onContinue: { showAssessment = false })
                .id(assessmentKey)
        } else {
            ZStack {
                SafariBackground()
                VStack(spacing: 24) {
                    Text("Great exploring!")
                        .font(.system(size: 40, weight: .heavy, design: .rounded))
                        .foregroundColor(SafariTheme.titlePurple)
                    Button {
                        assessmentKey = UUID()
                        showAssessment = true
                    } label: {
                        Text("Start a new Sound Safari")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .padding(.horizontal, 36)
                            .padding(.vertical, 18)
                            .background(Capsule().fill(SafariTheme.micPurple))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

#Preview {
    ContentView()
}

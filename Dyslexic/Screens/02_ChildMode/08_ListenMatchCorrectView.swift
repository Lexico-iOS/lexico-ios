// 08 · Listen & Match – Correct
// Figma: Frame 63 (page "version 2")
//
// The correct-answer state lives inside ListenMatchView (07) as a sheet that springs up
// from the bottom. This screen just opens Listen & Match already showing it.

import SwiftUI

struct ListenMatchCorrectView: View {
    var body: some View {
        ListenMatchView(startWith: .right)
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { ListenMatchCorrectView() }
}

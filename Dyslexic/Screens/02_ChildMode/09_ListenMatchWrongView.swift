// 09 · Listen & Match – Wrong
// Figma: Frame 19 (page "version 2")
//
// The wrong-answer state lives inside ListenMatchView (07) as a sheet that springs up
// from the bottom. This screen just opens Listen & Match already showing it.

import SwiftUI

struct ListenMatchWrongView: View {
    var body: some View {
        ListenMatchView(startWith: .wrong)
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { ListenMatchWrongView() }
}

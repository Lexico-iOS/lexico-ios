// 12 · Picture Puzzle – Wrong
// Figma: Frame 65 (page "version 2")
//
// The wrong-answer state lives inside PicturePuzzleView (10) as a sheet that springs up
// from the bottom. This screen just opens Picture Puzzle already showing it.

import SwiftUI

struct PicturePuzzleWrongView: View {
    var body: some View {
        PicturePuzzleView(startWith: .wrong)
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { PicturePuzzleWrongView() }
}

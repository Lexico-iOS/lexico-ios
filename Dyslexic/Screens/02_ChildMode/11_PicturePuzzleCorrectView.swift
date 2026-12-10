// 11 · Picture Puzzle – Correct
// Figma: Frame 29 (page "version 2")
//
// The correct-answer state lives inside PicturePuzzleView (10) as a sheet that springs up
// from the bottom. This screen just opens Picture Puzzle already showing it.

import SwiftUI

struct PicturePuzzleCorrectView: View {
    var body: some View {
        PicturePuzzleView(startWith: .right)
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { PicturePuzzleCorrectView() }
}

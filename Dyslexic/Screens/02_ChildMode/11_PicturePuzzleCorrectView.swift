import SwiftUI

struct PicturePuzzleCorrectView: View {
    var body: some View {
        PicturePuzzleView(startWith: .right)
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { PicturePuzzleCorrectView() }
}

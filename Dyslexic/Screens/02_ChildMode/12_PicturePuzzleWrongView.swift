import SwiftUI

struct PicturePuzzleWrongView: View {
    var body: some View {
        PicturePuzzleView(startWith: .wrong)
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { PicturePuzzleWrongView() }
}

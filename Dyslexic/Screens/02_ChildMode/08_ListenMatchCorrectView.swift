import SwiftUI

struct ListenMatchCorrectView: View {
    var body: some View {
        ListenMatchView(startWith: .right)
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { ListenMatchCorrectView() }
}

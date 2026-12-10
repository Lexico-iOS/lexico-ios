import SwiftUI

struct ListenMatchWrongView: View {
    var body: some View {
        ListenMatchView(startWith: .wrong)
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { ListenMatchWrongView() }
}

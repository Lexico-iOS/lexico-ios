import XCTest
@testable import SoundSafari

@MainActor
final class SoundSafariViewModelTests: XCTestCase {

    func testDefaultSentenceIsSplitIntoWordsAndLetters() {
        let vm = SoundSafariViewModel()
        XCTAssertEqual(vm.words.count, 9)
        XCTAssertEqual(vm.words.last?.displayText, "dog.")
        XCTAssertEqual(vm.words.last?.letters, ["D", "O", "G"])
        XCTAssertEqual(vm.words.last?.trailingPunctuation, ".")
        XCTAssertEqual(vm.totalLetters, 35)
    }

    func testTargetsAreOrderedAndIndexed() {
        let vm = SoundSafariViewModel()
        XCTAssertEqual(vm.targets.map(\.id), Array(0..<35))
        XCTAssertEqual(vm.targets.first?.letter, "T")
        XCTAssertEqual(vm.targets.first?.word, "THE")
        XCTAssertEqual(vm.targets.last?.letter, "G")
    }

    func testInitialState() {
        let vm = SoundSafariViewModel()
        XCTAssertEqual(vm.currentTarget?.id, 0)
        XCTAssertEqual(vm.progress, 0)
        XCTAssertFalse(vm.isCompleted)
        XCTAssertEqual(vm.instructionTitle, "Start with the glowing word!")
        XCTAssertEqual(vm.wordState(for: vm.words[0]), .active)
        XCTAssertEqual(vm.wordState(for: vm.words[1]), .upcoming)
    }
}

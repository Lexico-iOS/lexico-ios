import XCTest
@testable import SoundSafari

@MainActor
final class LetterIdentificationTests: XCTestCase {
    private let speech = SpeechManager()

    func testSingleLetterAndSpokenNames() {
        XCTAssertEqual(speech.identifyLetter("b"), "B")
        XCTAssertEqual(speech.identifyLetter("Bee"), "B")
        XCTAssertEqual(speech.identifyLetter("aitch"), "H")
        XCTAssertEqual(speech.identifyLetter("zed"), "Z")
        XCTAssertEqual(speech.identifyLetter("zee"), "Z")
    }

    func testMultiWordAndTrailingPhrases() {
        XCTAssertEqual(speech.identifyLetter("double you"), "W")
        XCTAssertEqual(speech.identifyLetter("the letter double u"), "W")
        XCTAssertEqual(speech.identifyLetter("it's a dee."), "D")
    }

    func testPunctuationAndWhitespaceAreIgnored() {
        XCTAssertEqual(speech.identifyLetter("  Kay!  "), "K")
    }

    func testUnrecognisedInputIsUnknown() {
        XCTAssertEqual(speech.identifyLetter(""), "Unknown")
        XCTAssertEqual(speech.identifyLetter("banana"), "Unknown")
    }
}

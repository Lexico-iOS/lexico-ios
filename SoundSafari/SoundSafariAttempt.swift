import Foundation

struct SoundSafariAttempt: Identifiable, Equatable {
    let id: UUID
    let word: String
    let wordIndex: Int
    let letterIndex: Int
    let expectedLetter: String
    let recognizedText: String
    let detectedLetter: String
    let isCorrect: Bool
    let timestamp: Date

    init(id: UUID = UUID(),
         word: String,
         wordIndex: Int,
         letterIndex: Int,
         expectedLetter: String,
         recognizedText: String,
         detectedLetter: String,
         isCorrect: Bool,
         timestamp: Date = Date()) {
        self.id = id
        self.word = word
        self.wordIndex = wordIndex
        self.letterIndex = letterIndex
        self.expectedLetter = expectedLetter
        self.recognizedText = recognizedText
        self.detectedLetter = detectedLetter
        self.isCorrect = isCorrect
        self.timestamp = timestamp
    }
}

/// One word of the sentence, generated dynamically.
struct SentenceWord: Identifiable, Equatable {
    let id: Int                 // word index
    let displayText: String     // e.g. "dog."
    let letters: [String]       // e.g. ["D","O","G"]
    let trailingPunctuation: String
}

/// One letter occurrence to be assessed.
struct LetterTarget: Identifiable, Equatable {
    let id: Int                 // global index 0..<35
    let word: String            // e.g. "DOG"
    let wordIndex: Int
    let letterIndex: Int
    let letter: String
}

enum MicState: Equatable {
    case ready, listening, processing, disabled
}

enum WordState: Equatable {
    case completed, active, upcoming
}

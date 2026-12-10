import Foundation

/// Turns what the speech recogniser wrote down into the letter the child most likely said.
///
/// Children may say a letter's *name* ("tee", "aitch") or its *sound* ("tuh", "huh"),
/// and the recogniser writes these in many ways ("T", "tea", "tee"). This table maps
/// those spellings back to letters. Some spellings could be more than one letter
/// ("see" → C, "kuh" → C or K), so a word maps to a set of possible letters.
enum LetterSoundMatcher {

    /// Possible letters for one recognised word. Empty when it doesn't sound like a letter.
    static func candidates(for word: String) -> Set<Character> {
        let key = normalize(word)
        guard !key.isEmpty else { return [] }
        if key.count == 1, let letter = key.uppercased().first, letter.isLetter {
            return [letter]
        }
        return table[key] ?? []
    }

    /// Lowercase letters only: "Tea." → "tea", "T.H." → "th".
    static func normalize(_ word: String) -> String {
        String(word.lowercased().filter { $0.isLetter })
    }

    /// Words to bias the recogniser towards for one sentence word:
    /// each letter, its spoken name, and the word itself.
    static func hints(for word: SafariWord) -> [String] {
        var result: [String] = []
        for letter in word.letters {
            result.append(String(letter))
            if let name = letterNames[letter] { result.append(name) }
        }
        result.append(normalize(word.text))
        return result
    }

    // MARK: - Tables

    private static let letterNames: [Character: String] = [
        "A": "ay", "B": "bee", "C": "see", "D": "dee", "E": "ee", "F": "ef", "G": "gee",
        "H": "aitch", "I": "eye", "J": "jay", "K": "kay", "L": "el", "M": "em", "N": "en",
        "O": "oh", "P": "pee", "Q": "queue", "R": "are", "S": "ess", "T": "tee", "U": "you",
        "V": "vee", "W": "double you", "X": "ex", "Y": "why", "Z": "zee",
    ]

    /// Spelling the recogniser might produce → letters it could stand for.
    private static let table: [String: Set<Character>] = {
        let entries: [(Character, [String])] = [
            // Letter names, plus common ways the recogniser writes them.
            // Hesitation sounds such as "uh", "um" and "hmm" are left out on purpose,
            // so a child thinking out loud is never marked wrong.
            ("A", ["ay", "aye", "a"]),
            ("B", ["be", "bee", "bea", "buh", "bh"]),
            ("C", ["see", "sea", "si", "cee", "kuh", "cuh"]),
            ("D", ["dee", "de", "di", "duh", "dh"]),
            ("E", ["ee", "ea", "eee", "eh", "e"]),
            ("F", ["ef", "eff", "fuh", "ff"]),
            ("G", ["gee", "ji", "jee", "guh"]),
            ("H", ["aitch", "haitch", "age", "each", "eight", "huh", "hh"]),
            ("I", ["eye", "aye", "ai", "i"]),
            ("J", ["jay", "jae", "juh" , "j"]),
            ("K", ["kay", "kae", "cay", "kuh", "cuh"]),
            ("L", ["el", "elle", "ell", "luh", "ll"]),
            ("M", ["em", "emm", "muh"]),
            ("N", ["en", "enn", "nn", "nuh"]),
            ("O", ["oh", "owe", "ow", "aw", "o"]),
            ("P", ["pee", "pea", "pe", "puh"]),
            ("Q", ["queue", "cue", "kew", "kyu", "q", "kwuh"]),
            ("R", ["are", "ar", "our", "arr", "ruh", "err"]),
            ("S", ["es", "ess", "ss", "suh", "sss"]),
            ("T", ["tee", "tea", "ti", "te", "tuh", "to", "too", "two"]),
            ("U", ["you", "yu", "ew", "yoo", "u"]),
            ("V", ["vee", "ve", "vi", "vuh"]),
            ("W", ["doubleyou", "doubleu", "dub", "dubya", "wuh", "w"]),
            ("X", ["ex", "eks", "ks", "x"]),
            ("Y", ["why", "wye", "wai", "yuh"]),
            ("Z", ["zee", "zed", "zuh", "zz"]),
        ]
        var table: [String: Set<Character>] = [:]
        for (letter, spellings) in entries {
            for spelling in spellings {
                table[spelling, default: []].insert(letter)
            }
        }
        return table
    }()
}

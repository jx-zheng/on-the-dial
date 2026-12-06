import Foundation

/// Banned wording for cards, the How to Play sheet, setup, history, and the README.
public enum CopyRules {
    public static let bannedPhrases = [
        "delightful",
        "enjoy",
        "oops",
        "nice one",
        "so close",
        "could potentially",
        "in many cases",
        "might",
        "may",
        "simply",
        "just",
        "easily",
        "experience",
        "journey",
        "seamless",
        "powerful",
        "unlock",
        "elevate",
        "vibes",
        "let's go",
        "game on",
        "ready to dive in",
        "get started",
        "voila",
        "hmm",
        "wavelength"
    ]

    public static func violations(in text: String) -> [String] {
        var found: [String] = []
        if text.contains("!") {
            found.append("!")
        }
        let lowered = text.lowercased()
        for phrase in bannedPhrases {
            let pattern = "\\b" + NSRegularExpression.escapedPattern(for: phrase) + "\\b"
            if lowered.range(of: pattern, options: .regularExpression) != nil {
                found.append(phrase)
            }
        }
        return found
    }

    /// Pulls double-quoted literals out of Swift source so operators are not scanned.
    public static func swiftStringLiterals(_ source: String) -> [String] {
        var literals: [String] = []
        var index = source.startIndex
        while index < source.endIndex {
            if source[index] != "\"" {
                index = source.index(after: index)
                continue
            }
            var cursor = source.index(after: index)
            var value = ""
            var closed = false
            while cursor < source.endIndex {
                let character = source[cursor]
                if character == "\\" {
                    let next = source.index(after: cursor)
                    if next < source.endIndex {
                        value.append(source[next])
                        cursor = source.index(after: next)
                        continue
                    }
                }
                if character == "\"" {
                    closed = true
                    cursor = source.index(after: cursor)
                    break
                }
                value.append(character)
                cursor = source.index(after: cursor)
            }
            if closed {
                literals.append(value)
            }
            index = cursor
        }
        return literals
    }
}

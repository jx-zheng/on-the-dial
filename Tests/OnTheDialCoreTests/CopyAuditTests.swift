import XCTest
@testable import OnTheDialCore

final class CopyAuditTests: XCTestCase {
    func testUserFacingCopyHasNoBannedPhrasesOrExclamation() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // OnTheDialCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent()
        var failures: [String] = []
        let app = root.appendingPathComponent("App")
        if let enumerator = FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil) {
            for case let url as URL in enumerator where url.pathExtension == "swift" {
                let source = try String(contentsOf: url, encoding: .utf8)
                for literal in CopyRules.swiftStringLiterals(source) {
                    let hits = CopyRules.violations(in: literal)
                    if !hits.isEmpty {
                        failures.append("\(url.lastPathComponent): \(literal) [\(hits.joined(separator: ", "))]")
                    }
                }
            }
        }
        let readme = try String(contentsOf: root.appendingPathComponent("README.md"), encoding: .utf8)
        let readmeHits = CopyRules.violations(in: readme)
        if !readmeHits.isEmpty {
            failures.append("README.md [\(readmeHits.joined(separator: ", "))]")
        }
        for name in ["family-cards", "spicy-cards"] {
            let cards = try BundledCards.load(resource: name)
            for card in cards {
                for side in [card.left, card.right] {
                    let hits = CopyRules.violations(in: side)
                    if !hits.isEmpty {
                        failures.append("\(card.id) \(side) [\(hits.joined(separator: ", "))]")
                    }
                }
            }
        }
        XCTAssertTrue(failures.isEmpty, failures.prefix(12).joined(separator: "\n"))
    }
}

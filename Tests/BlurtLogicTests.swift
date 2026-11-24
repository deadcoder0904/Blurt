import XCTest
@testable import Blurt

final class BlurtLogicTests: XCTestCase {
    func testBundledExportKeepsTriggersAndLongBodies() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/Resources/default-snippets.json")
        let data = try Data(contentsOf: url)
        let snippets = try SnippetCodec.decode(data: data, prefix: "/")
        XCTAssertEqual(snippets.count, 28)
        XCTAssertTrue(snippets.contains { $0.trigger == "eng" && $0.body == "Translate to English" })
        XCTAssertTrue(snippets.contains { $0.trigger == "outline" && $0.body.count > 5000 })
        XCTAssertTrue(snippets.contains { $0.trigger == "blog" && $0.body.count > 5000 })
        XCTAssertFalse(snippets.contains { $0.trigger.hasPrefix("/") })
        XCTAssertTrue(snippets.contains { $0.trigger == "laney-big-web-search-tool" })
    }

    func testCanonicalAndLooseShapes() throws {
        let canonical = """
        {"snippets":[{"trigger":"eng","body":"Translate to English","description":"ignored"}]}
        """.data(using: .utf8)!
        let decoded = try SnippetCodec.decode(data: canonical, prefix: "/")
        XCTAssertEqual(decoded.map(\.trigger), ["eng"])

        let prefixed = """
        {"settings":{"triggerPrefix":"/","allowlist":[]},"snippets":[{"abbreviation":"/eli15","text":"Explain like I'm 15","id":"6c706766-05bd-42fd-815e-1f201cbf45a8"}]}
        """.data(using: .utf8)!
        let loose = try SnippetCodec.decode(data: prefixed, prefix: "/")
        XCTAssertEqual(loose.first?.trigger, "eli15")
        XCTAssertEqual(loose.first?.id.uuidString.lowercased(), "6c706766-05bd-42fd-815e-1f201cbf45a8")

        let array = """
        [{"keyword":"concise","content":"Be brief"}]
        """.data(using: .utf8)!
        XCTAssertEqual(try SnippetCodec.decode(data: array, prefix: "/").first?.body, "Be brief")
    }

    func testEmptyArrayIsValid() throws {
        let snippets = try SnippetCodec.decode(data: Data("[]".utf8), prefix: "/")
        XCTAssertTrue(snippets.isEmpty)
        XCTAssertThrowsError(try SnippetCodec.decode(data: Data("{\"nope\":true}".utf8), prefix: "/"))
    }

    func testExportRoundTripOmitsPrefix() throws {
        let snippets = [Snippet(trigger: "eng", body: "Hello")]
        let data = try SnippetCodec.encode(snippets)
        let decoded = try SnippetCodec.decode(data: data, prefix: "/")
        XCTAssertEqual(decoded.map(\.trigger), ["eng"])
        XCTAssertEqual(decoded.map(\.body), ["Hello"])
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let rows = object?["snippets"] as? [[String: Any]]
        XCTAssertEqual(rows?.first?["trigger"] as? String, "eng")
        XCTAssertNil(rows?.first?["description"])
    }

    func testLibraryCRUDAndLongBodies() throws {
        var library = SnippetLibrary(snippets: [])
        let created = try library.add(trigger: "/eng", body: "Translate", prefix: "/", limit: 5000)
        XCTAssertEqual(created.trigger, "eng")
        XCTAssertThrowsError(try library.add(trigger: "eng", body: "Again", prefix: "/", limit: 5000))
        let long = String(repeating: "a", count: 6000)
        let outline = try library.add(trigger: "outline", body: long, prefix: "/", limit: 100_000)
        XCTAssertThrowsError(try library.update(id: outline.id, trigger: "outline", body: long + "b", prefix: "/", limit: 5000))
        XCTAssertNoThrow(try library.update(id: outline.id, trigger: "outline", body: long, prefix: "/", limit: 5000))
        library.delete(id: created.id)
        XCTAssertFalse(library.snippets.contains { $0.id == created.id })
        library.merge([Snippet(trigger: "outline", body: "replaced"), Snippet(trigger: "new", body: "added")])
        XCTAssertEqual(library.snippets.first { $0.trigger == "outline" }?.body, "replaced")
        XCTAssertTrue(library.snippets.contains { $0.trigger == "new" })
    }

    func testFuzzyRanksPrefixFirst() {
        let snippets = [
            Snippet(trigger: "english", body: ""),
            Snippet(trigger: "eng", body: ""),
            Snippet(trigger: "newline", body: "")
        ]
        let matches = FuzzyMatcher.suggestions(snippets: snippets, query: "eng", limit: 8)
        XCTAssertEqual(matches.map(\.trigger), ["eng", "english"])
        XCTAssertTrue(FuzzyMatcher.suggestions(snippets: snippets, query: "zzz", limit: 8).isEmpty)
        let empty = FuzzyMatcher.suggestions(snippets: snippets, query: "", limit: 2)
        XCTAssertEqual(empty.count, 2)
    }

    func testPlacementPrefersBelowFlipsNearBottomAndAvoidsCorners() {
        let screen = CGRect(x: 0, y: 0, width: 1200, height: 800)
        let panel = CGSize(width: 400, height: 200)

        let normalCaret = CGRect(x: 200, y: 500, width: 2, height: 16)
        let normalFrame = SuggestionPlacement.frame(caret: normalCaret, panelSize: panel, screen: screen, window: nil)
        XCTAssertLessThan(normalFrame.maxY, normalCaret.minY)
        XCTAssertFalse(normalFrame.intersects(normalCaret))

        let lowCaret = CGRect(x: 200, y: 80, width: 2, height: 16)
        let lowFrame = SuggestionPlacement.frame(caret: lowCaret, panelSize: panel, screen: screen, window: nil)
        XCTAssertGreaterThan(lowFrame.minY, lowCaret.maxY)
        XCTAssertFalse(lowFrame.intersects(lowCaret))

        let edgeCaret = CGRect(x: 1100, y: 400, width: 2, height: 16)
        let edgeFrame = SuggestionPlacement.frame(caret: edgeCaret, panelSize: panel, screen: screen, window: nil)
        XCTAssertLessThanOrEqual(edgeFrame.maxX, screen.maxX - SuggestionPlacement.margin)
        XCTAssertFalse(edgeFrame.intersects(edgeCaret))

        let bottomRightCaret = CGRect(x: 1180, y: 10, width: 2, height: 16)
        let bottomRightFrame = SuggestionPlacement.frame(caret: bottomRightCaret, panelSize: panel, screen: screen, window: nil)
        XCTAssertLessThanOrEqual(bottomRightFrame.maxX, screen.maxX - SuggestionPlacement.cornerClearance)
        XCTAssertGreaterThanOrEqual(bottomRightFrame.minY, screen.minY + SuggestionPlacement.cornerClearance)
        XCTAssertFalse(bottomRightFrame.intersects(bottomRightCaret))

        let topLeftCaret = CGRect(x: 10, y: 775, width: 2, height: 16)
        let topLeftFrame = SuggestionPlacement.frame(caret: topLeftCaret, panelSize: panel, screen: screen, window: nil)
        XCTAssertGreaterThanOrEqual(topLeftFrame.minX, screen.minX + SuggestionPlacement.cornerClearance)
        XCTAssertLessThanOrEqual(topLeftFrame.maxY, screen.maxY - SuggestionPlacement.cornerClearance)
        XCTAssertFalse(topLeftFrame.intersects(topLeftCaret))

        let shortScreen = CGRect(x: 0, y: 0, width: 1200, height: 260)
        let midCaret = CGRect(x: 400, y: 120, width: 2, height: 18)
        let nonOverlapFrame = SuggestionPlacement.frame(caret: midCaret, panelSize: panel, screen: shortScreen, window: nil)
        XCTAssertFalse(nonOverlapFrame.intersects(midCaret))

        let tightWindow = CGRect(x: 100, y: 100, width: 200, height: 80)
        XCTAssertEqual(
            SuggestionPlacement.containerBounds(screen: screen, window: tightWindow, panelSize: panel),
            screen
        )
    }

    func testTypingExpandsExactMatchAndMovesHighlight() {
        let snippets = [
            Snippet(trigger: "eng", body: "Translate to English"),
            Snippet(trigger: "english", body: "English")
        ]
        var engine = TypingEngine()
        XCTAssertEqual(engine.handle(.character("/"), snippets: snippets, prefix: "/", suggestionsEnabled: true, limit: 8, enabled: true), .pass)
        XCTAssertTrue(engine.state.visible)
        XCTAssertEqual(engine.handle(.character("e"), snippets: snippets, prefix: "/", suggestionsEnabled: true, limit: 8, enabled: true), .pass)
        XCTAssertEqual(engine.handle(.character("n"), snippets: snippets, prefix: "/", suggestionsEnabled: true, limit: 8, enabled: true), .pass)
        XCTAssertEqual(engine.handle(.character("g"), snippets: snippets, prefix: "/", suggestionsEnabled: true, limit: 8, enabled: true), .pass)
        XCTAssertEqual(engine.state.suggestions.first?.trigger, "eng")
        let command = engine.handle(.expand, snippets: snippets, prefix: "/", suggestionsEnabled: true, limit: 8, enabled: true)
        guard case .expand(let count, let id) = command else {
            return XCTFail("Expected expansion")
        }
        XCTAssertEqual(count, 4)
        XCTAssertEqual(id, snippets[0].id)
        XCTAssertFalse(engine.state.visible)
    }

    func testTypingWithoutSuggestionsStillExpandsExactTrigger() {
        let snippet = Snippet(trigger: "concise", body: "Short")
        var engine = TypingEngine()
        for character in "/concise" {
            _ = engine.handle(.character(character), snippets: [snippet], prefix: "/", suggestionsEnabled: false, limit: 8, enabled: true)
        }
        XCTAssertFalse(engine.state.visible)
        let command = engine.handle(.expand, snippets: [snippet], prefix: "/", suggestionsEnabled: false, limit: 8, enabled: true)
        guard case .expand(let count, _) = command else {
            return XCTFail("Expected expansion")
        }
        XCTAssertEqual(count, "/concise".count)
    }

    func testArrowAndEscapeAreConsumedOnlyWhileSuggestionsShow() {
        let snippet = Snippet(trigger: "eng", body: "Hi")
        var engine = TypingEngine()
        XCTAssertEqual(engine.handle(.down, snippets: [snippet], prefix: "/", suggestionsEnabled: true, limit: 8, enabled: true), .pass)
        _ = engine.handle(.character("/"), snippets: [snippet], prefix: "/", suggestionsEnabled: true, limit: 8, enabled: true)
        XCTAssertEqual(engine.handle(.down, snippets: [snippet], prefix: "/", suggestionsEnabled: true, limit: 8, enabled: true), .consume)
        XCTAssertEqual(engine.handle(.escape, snippets: [snippet], prefix: "/", suggestionsEnabled: true, limit: 8, enabled: true), .consume)
        XCTAssertFalse(engine.state.visible)
        XCTAssertEqual(engine.handle(.character("a"), snippets: [snippet], prefix: "/", suggestionsEnabled: true, limit: 8, enabled: false), .pass)
    }
}

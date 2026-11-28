import XCTest
@testable import RPSaver

final class ArchiveTests: XCTestCase {
    func testLongUnicodeRoundTrip() throws {
        let text = String(repeating: "A paragraph.\n\nAnother line. 🌙\n", count: 10000)
        var story = Story()
        story.entries = [Entry(speaker: .me, kind: .rp, text: text)]
        let archive = Archive(conversations: [Conversation(stories: [story])])
        XCTAssertEqual(try ArchiveCodec.decode(ArchiveCodec.encode(archive)), archive)
    }
    func testLegacyMarkersAndWhitespace() throws {
        let legacy = """
        {"conversations":[{"title":"Sample","participants":{"me":{"name":"A"},"partner":{"name":"B"}},"messages":[{"speaker":"system","label":"MARKER_START","text":"Chapter 1"},{"speaker":"partner","label":"RP","text":" First\\n\\nSecond "},{"speaker":"me","label":"OOC","text":"Note"},{"speaker":"system","label":"MARKER_END","text":"End"},{"speaker":"me","label":"RP","text":"After"}]}]}
        """
        let a = try ArchiveCodec.decode(Data(legacy.utf8))
        XCTAssertEqual(a.conversations[0].stories.count, 2)
        XCTAssertEqual(a.conversations[0].stories[0].entries[1].text, " First\n\nSecond ")
        XCTAssertEqual(a.conversations[0].stories[0].entries[2].kind, .ooc)
        XCTAssertEqual(a.conversations[0].stories.flatMap(\.entries).count, 5)
    }
    func testImportCopiesIDs() {
        let a = Archive(conversations: [Conversation(stories: [Story(entries: [Entry(text: "Sample")])])])
        let copy = ArchiveCodec.copyForImport(a)[0]
        XCTAssertNotEqual(copy.id, a.conversations[0].id)
        XCTAssertNotEqual(copy.stories[0].entries[0].id, a.conversations[0].stories[0].entries[0].id)
        XCTAssertEqual(copy.stories[0].entries[0].text, "Sample")
    }
    func testInvalidArchiveRejected() {
        XCTAssertThrowsError(try ArchiveCodec.decode(Data("{}".utf8)))
    }
    func testNewerVersionRejected() throws {
        let a = Archive(version: 99)
        XCTAssertThrowsError(try ArchiveCodec.decode(ArchiveCodec.encode(a)))
    }
}

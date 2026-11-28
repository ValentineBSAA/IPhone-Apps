import Foundation

enum Speaker: String, Codable, CaseIterable, Identifiable {
    case me, partner, system
    var id: String { rawValue }
}
enum Kind: String, Codable, CaseIterable, Identifiable {
    case rp = "RP", ooc = "OOC", start = "MARKER_START", end = "MARKER_END", note = "NOTE"
    var id: String { rawValue }
}
struct Entry: Codable, Identifiable, Equatable {
    var id = UUID()
    var speaker: Speaker = .partner
    var kind: Kind = .rp
    var text = ""
    var bookmarked = false
}
struct Story: Codable, Identifiable, Equatable {
    var id = UUID()
    var title = "Untitled story"
    var entries: [Entry] = []
    var cover: Data?
    var position: UUID?
    var favorite = false
}
struct Conversation: Codable, Identifiable, Equatable {
    var id = UUID()
    var title = "Untitled conversation"
    var me = "Me"
    var partner = "Partner"
    var myAvatar: Data?
    var partnerAvatar: Data?
    var cover: Data?
    var stories: [Story] = [Story()]
    var theme = "Midnight Violet"
    var pinned = false
}
struct Archive: Codable, Equatable {
    var version = 1
    var conversations: [Conversation] = []
}
enum ImportFailure: LocalizedError {
    case invalid, unsupported
    var errorDescription: String? {
        switch self {
        case .invalid: return "This is not a recognized RPSaver archive."
        case .unsupported: return "This archive uses a newer format."
        }
    }
}
enum ArchiveCodec {
    static func decode(_ data: Data) throws -> Archive {
        if let archive = try? JSONDecoder().decode(Archive.self, from: data) {
            guard archive.version == 1 else { throw ImportFailure.unsupported }
            return archive
        }
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = root["conversations"] as? [[String: Any]] else { throw ImportFailure.invalid }
        var result = Archive()
        for item in list {
            guard let messages = item["messages"] as? [[String: Any]] else { throw ImportFailure.invalid }
            var conversation = Conversation()
            conversation.title = item["title"] as? String ?? "Imported conversation"
            conversation.pinned = item["pinned"] as? Bool ?? false
            if let participants = item["participants"] as? [String: [String: Any]] {
                conversation.me = participants["me"]?["name"] as? String ?? "Me"
                conversation.partner = participants["partner"]?["name"] as? String ?? "Partner"
            }
            conversation.stories = []
            var story = Story(title: "Imported story")
            for message in messages {
                guard let content = message["text"] as? String else { throw ImportFailure.invalid }
                let speaker = Speaker(rawValue: message["speaker"] as? String ?? "") ?? .system
                let kind = Kind(rawValue: message["label"] as? String ?? "") ?? .note
                if kind == .start {
                    if !story.entries.isEmpty { conversation.stories.append(story) }
                    story = Story(title: content.isEmpty ? "Imported story" : content)
                }
                story.entries.append(Entry(speaker: speaker, kind: kind, text: content))
                if kind == .end {
                    conversation.stories.append(story)
                    story = Story(title: "Imported story")
                }
            }
            if !story.entries.isEmpty || conversation.stories.isEmpty { conversation.stories.append(story) }
            result.conversations.append(conversation)
        }
        return result
    }
    static func encode(_ archive: Archive) throws -> Data {
        try JSONEncoder().encode(archive)
    }
    // Imported IDs are regenerated so repeated imports cannot collide with live records.
    static func copyForImport(_ source: Archive) -> [Conversation] {
        source.conversations.map { original in
            var conversation = original
            conversation.id = UUID()
            conversation.stories = original.stories.map { originalStory in
                var story = originalStory
                story.id = UUID()
                story.position = nil
                story.entries = originalStory.entries.map { originalEntry in
                    var entry = originalEntry
                    entry.id = UUID()
                    return entry
                }
                return story
            }
            return conversation
        }
    }
}

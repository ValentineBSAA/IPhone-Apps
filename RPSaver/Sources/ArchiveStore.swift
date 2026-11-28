import SwiftUI
import UniformTypeIdentifiers

@MainActor final class ArchiveStore: ObservableObject {
    @Published private(set) var archive = Archive()
    @Published var error: String?
    @Published private(set) var ready = false
    private let url: URL
    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        url = base.appendingPathComponent("RPSaver", isDirectory: true).appendingPathComponent("library.json")
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [.protectionKey: FileProtectionType.complete])
            if FileManager.default.fileExists(atPath: url.path) {
                archive = try ArchiveCodec.decode(Data(contentsOf: url))
            }
            ready = true
        } catch { self.error = "Unable to open the library. Your original file has not been overwritten. \(error.localizedDescription)" }
    }
    @discardableResult func change(_ edit: (inout Archive) -> Void) -> Bool {
        guard ready else { error = "Library unavailable. Restart the app before making changes."; return false }
        var next = archive
        edit(&next)
        do {
            let data = try ArchiveCodec.encode(next)
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            archive = next
            return true
        } catch { self.error = "Save failed. Changes were not applied. \(error.localizedDescription)"; return false }
    }
    func conversation(_ id: UUID) -> Conversation? { archive.conversations.first { $0.id == id } }
    func story(_ cid: UUID, _ sid: UUID) -> Story? { conversation(cid)?.stories.first { $0.id == sid } }
    @discardableResult func editConversation(_ id: UUID, _ edit: (inout Conversation) -> Void) -> Bool {
        change { a in if let i = a.conversations.firstIndex(where: { $0.id == id }) { edit(&a.conversations[i]) } }
    }
    @discardableResult func editStory(_ cid: UUID, _ sid: UUID, _ edit: (inout Story) -> Void) -> Bool {
        editConversation(cid) { c in if let i = c.stories.firstIndex(where: { $0.id == sid }) { edit(&c.stories[i]) } }
    }
    func importData(_ data: Data) throws {
        let imported = ArchiveCodec.copyForImport(try ArchiveCodec.decode(data))
        _ = change { $0.conversations.append(contentsOf: imported) }
    }
}
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let bytes = configuration.file.regularFileContents else { throw ImportFailure.invalid }
        data = bytes
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

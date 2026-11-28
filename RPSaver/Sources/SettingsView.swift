import SwiftUI
import UniformTypeIdentifiers

struct SearchView: View {
    @EnvironmentObject var store: ArchiveStore
    @State private var query = ""
    var body: some View {
        List {
            if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { Text("Search your private story archive.").foregroundStyle(.secondary) }
            else {
                ForEach(store.archive.conversations) { c in
                    ForEach(c.stories) { s in
                        ForEach(s.entries.filter { $0.text.localizedCaseInsensitiveContains(query) }) { entry in
                            NavigationLink { ReaderView(cid: c.id, sid: s.id, initialEntry: entry.id) } label: {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(c.title + " · " + s.title).font(.caption).foregroundStyle(.secondary)
                                    Text(verbatim: entry.text).lineLimit(3)
                                }
                            }
                        }
                    }
                }
            }
        }.navigationTitle("Search").searchable(text: $query)
    }
}
struct SettingsView: View {
    @EnvironmentObject var store: ArchiveStore
    @AppStorage("faceLock") private var faceLock = false
    @AppStorage("readerSize") private var fontSize = 18.0
    @AppStorage("readerMode") private var mode = ReadingMode.messenger
    @AppStorage("hideOOC") private var hideOOC = false
    @State private var importing = false
    @State private var exporting = false
    @State private var backup: BackupDocument?
    @State private var status = ""
    var body: some View {
        Form {
            Section("Reading") {
                Picker("Layout", selection: $mode) { ForEach(ReadingMode.allCases) { Text($0.rawValue).tag($0) } }
                VStack(alignment: .leading) {
                    Text("Text size: \(Int(fontSize))")
                    Slider(value: $fontSize, in: 12...32, step: 1)
                }
                Toggle("Hide OOC messages", isOn: $hideOOC)
            }
            Section("Privacy") {
                Toggle("Require device authentication", isOn: $faceLock)
                Text("Stories stay on this device. Exported JSON backups are readable files; store them somewhere private.").font(.footnote).foregroundStyle(.secondary)
            }
            Section("Library & backup") {
                Button("Import RPSaver JSON") { importing = true }.disabled(!store.ready)
                Button("Export complete JSON backup") {
                    do { backup = BackupDocument(data: try ArchiveCodec.encode(store.archive)); exporting = true }
                    catch { store.error = error.localizedDescription }
                }.disabled(!store.ready)
                Text("\(store.archive.conversations.count) conversations").font(.footnote)
                Text("Imports add copies and never replace your existing library. Legacy Windows image paths cannot be restored automatically.").font(.footnote).foregroundStyle(.secondary)
                if !status.isEmpty { Text(status).font(.footnote) }
            }
            Section("About") { Text("RPSaver 1.0.0 · development build"); Text("Offline. No account required.") }
        }.navigationTitle("Settings")
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                do {
                    let url = try result.get()
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    try store.importData(Data(contentsOf: url))
                    if store.error == nil { status = "Import added to your library." }
                } catch { store.error = "Import failed: \(error.localizedDescription)" }
            }
            .fileExporter(isPresented: $exporting, document: backup, contentType: .json, defaultFilename: "RPSaver-backup") { result in
                switch result {
                case .success: status = "Backup exported."
                case .failure(let error): store.error = error.localizedDescription
                }
            }
    }
}

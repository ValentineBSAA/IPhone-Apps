import SwiftUI
import UIKit

enum ReadingMode: String, CaseIterable, Identifiable {
    case messenger = "Messenger", novel = "Novel", transcript = "Transcript"
    var id: String { rawValue }
}
struct ReaderView: View {
    @EnvironmentObject var store: ArchiveStore
    var cid: UUID
    @State var sid: UUID
    var initialEntry: UUID? = nil
    @AppStorage("readerMode") private var mode = ReadingMode.messenger
    @AppStorage("readerSize") private var fontSize = 18.0
    @AppStorage("hideOOC") private var hideOOC = false
    @State private var draft: Entry?
    @State private var nextSpeaker = Speaker.me
    @State private var alternate = true
    @State private var immersive = false
    @State private var jump: UUID?
    @State private var editingTitle = false
    @State private var newTitle = ""
    @State private var bookmarkedOnly = false
    @State private var pendingDelete: UUID?
    private var accent: Color {
        switch store.conversation(cid)?.theme {
        case "Rosewood": return Color(red: 0.48, green: 0.24, blue: 0.37)
        case "OLED Black": return Color(red: 0.12, green: 0.23, blue: 0.35)
        case "Enchanted Forest": return Color(red: 0.19, green: 0.34, blue: 0.24)
        default: return Color(red: 0.28, green: 0.22, blue: 0.44)
        }
    }
    var body: some View {
        Group {
            if let c = store.conversation(cid), let s = store.story(cid, sid) {
                VStack(spacing: 0) {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 18) {
                                Text(s.title).font(.largeTitle.bold()).frame(maxWidth: .infinity).multilineTextAlignment(.center).padding(.vertical, 20)
                                ForEach(s.entries.filter { (!hideOOC || $0.kind != .ooc) && (!bookmarkedOnly || $0.bookmarked) }) { entry in
                                    entryView(entry, conversation: c)
                                        .id(entry.id)
                                        .contextMenu {
                                            Button("Edit", systemImage: "pencil") { draft = entry }
                                            Button(entry.bookmarked ? "Remove bookmark" : "Bookmark", systemImage: "bookmark") {
                                                store.editStory(cid, sid) { story in if let i = story.entries.firstIndex(where: { $0.id == entry.id }) { story.entries[i].bookmarked.toggle() } }
                                            }
                                            Button("Save reading position", systemImage: "book") { store.editStory(cid, sid) { $0.position = entry.id } }
                                            Button("Copy", systemImage: "doc.on.doc") { UIPasteboard.general.string = entry.text }
                                            Button("Insert after", systemImage: "plus") {
                                                var new = Entry(speaker: nextSpeaker)
                                                new.id = UUID()
                                                insertionAfter = entry.id
                                                draft = new
                                            }
                                            Button("Delete", systemImage: "trash", role: .destructive) { pendingDelete = entry.id }
                                        }
                                }
                                if s.entries.isEmpty { Text("Paste your first message to begin.").foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(24) }
                                Color.clear.frame(height: 1).id("end")
                            }.padding()
                        }
                        .onAppear { if let target = initialEntry ?? s.position { jump = target } }
                        .onChange(of: jump) { target in
                            if let target { withAnimation { proxy.scrollTo(target, anchor: .top) }; jump = nil }
                        }
                        .onChange(of: sid) { _ in
                            if let pos = store.story(cid, sid)?.position { jump = pos } else if let first = store.story(cid, sid)?.entries.first?.id { jump = first }
                        }
                        .safeAreaInset(edge: .bottom) {
                            if !immersive {
                                VStack(spacing: 10) {
                                    HStack {
                                        Button { switchStory(c, offset: -1) } label: { Image(systemName: "chevron.left") }
                                            .disabled(c.stories.first?.id == sid)
                                        Spacer()
                                        Menu {
                                            ForEach(c.stories) { item in Button(item.title) { sid = item.id } }
                                        } label: { Text("Story \(1 + (c.stories.firstIndex { $0.id == sid } ?? 0)) of \(c.stories.count)").font(.subheadline.bold()) }
                                        Spacer()
                                        Button { switchStory(c, offset: 1) } label: { Image(systemName: "chevron.right") }
                                            .disabled(c.stories.last?.id == sid)
                                    }
                                    HStack {
                                        Button { draft = Entry(speaker: .partner) } label: { Label("Partner", systemImage: "plus.bubble").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
                                        Button { draft = Entry(speaker: nextSpeaker) } label: { Label("Add RP", systemImage: "plus").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent)
                                        Button { withAnimation { proxy.scrollTo("end", anchor: .bottom) } } label: { Image(systemName: "arrow.down.to.line") }.buttonStyle(.bordered)
                                    }
                                }.padding(12).background(.ultraThinMaterial)
                            }
                        }
                    }
                }
                .background(c.theme == "OLED Black" ? Color.black : Color(red: 0.06, green: 0.07, blue: 0.11))
                .navigationTitle(s.title).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Menu {
                            Picker("Reading mode", selection: $mode) { ForEach(ReadingMode.allCases) { Text($0.rawValue).tag($0) } }
                            Toggle("Hide OOC", isOn: $hideOOC)
                            Toggle("Bookmarks only", isOn: $bookmarkedOnly)
                            Toggle("Alternate speakers", isOn: $alternate)
                            Button(immersive ? "Show controls" : "Immersive reading") { immersive.toggle() }
                            Button("Jump to start") { jump = s.entries.first?.id }
                            Button("Resume saved position") { jump = s.position }
                            Button("Rename story") { newTitle = s.title; editingTitle = true }
                            Button(s.favorite ? "Remove favorite" : "Favorite story") { store.editStory(cid, sid) { $0.favorite.toggle() } }
                        } label: { Image(systemName: "ellipsis.circle") }
                    }
                }
                .sheet(item: $draft, onDismiss: { insertionAfter = nil }) { entry in
                    EntryEditor(entry: entry, me: c.me, partner: c.partner, isDuplicate: { edited in
                        !s.entries.contains { $0.id == edited.id } && s.entries.contains { $0.text == edited.text && $0.speaker == edited.speaker && $0.kind == edited.kind }
                    }, save: { edited in commit(edited) })
                }
                .alert("Rename story", isPresented: $editingTitle) {
                    TextField("Title", text: $newTitle)
                    Button("Save") { if !newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { store.editStory(cid, sid) { $0.title = newTitle } } }
                    Button("Cancel", role: .cancel) {}
                }
                .confirmationDialog("Delete this message? Export a backup first if needed.", isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }), titleVisibility: .visible) {
                    Button("Delete message", role: .destructive) { if let id = pendingDelete { store.editStory(cid, sid) { $0.entries.removeAll { $0.id == id } }; pendingDelete = nil } }
                }
            } else { Text("Story unavailable") }
        }
    }
    @State private var insertionAfter: UUID?
    func commit(_ entry: Entry) -> Bool {
        let ok = store.editStory(cid, sid) { story in
            if let i = story.entries.firstIndex(where: { $0.id == entry.id }) { story.entries[i] = entry }
            else if let after = insertionAfter, let i = story.entries.firstIndex(where: { $0.id == after }) { story.entries.insert(entry, at: i + 1) }
            else { story.entries.append(entry) }
        }
        if ok && alternate { nextSpeaker = entry.speaker == .me ? .partner : .me }
        return ok
    }
    func switchStory(_ c: Conversation, offset: Int) {
        guard let i = c.stories.firstIndex(where: { $0.id == sid }), c.stories.indices.contains(i + offset) else { return }
        sid = c.stories[i + offset].id
    }
    @ViewBuilder func entryView(_ e: Entry, conversation c: Conversation) -> some View {
        if e.kind == .start || e.kind == .end || e.speaker == .system || e.kind == .ooc || e.kind == .note {
            VStack(spacing: 6) {
                Text(e.kind.rawValue.replacingOccurrences(of: "MARKER_", with: "")).font(.caption2.bold()).foregroundStyle(.tint)
                Text(verbatim: e.text).font(.system(size: fontSize * 0.88)).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            }.padding(12).frame(maxWidth: .infinity).background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
        } else {
            let mine = e.speaker == .me
            let name = mine ? c.me : c.partner
            let avatar = mine ? c.myAvatar : c.partnerAvatar
            if mode == .novel {
                VStack(alignment: .leading, spacing: 7) {
                    Text(name).font(.caption.bold()).foregroundStyle(.secondary)
                    Text(verbatim: e.text).font(.system(size: fontSize, design: .serif)).lineSpacing(6).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                }.frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(alignment: .top, spacing: 8) {
                    if mode == .messenger && mine { Spacer(minLength: 12) }
                    if !mine || mode == .transcript { Avatar(data: avatar, name: name) }
                    VStack(alignment: mode == .messenger && mine ? .trailing : .leading, spacing: 5) {
                        HStack(spacing: 4) {
                            if e.bookmarked { Image(systemName: "bookmark.fill").foregroundStyle(.tint) }
                            Text(name)
                        }.font(.caption.bold()).foregroundStyle(.secondary)
                        Text(verbatim: e.text).font(.system(size: fontSize)).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled).padding(mode == .messenger ? 13 : 0)
                            .background(mode == .messenger ? (mine ? accent : Color.white.opacity(0.09)) : Color.clear, in: RoundedRectangle(cornerRadius: 17))
                    }
                    if mode == .messenger && mine { Avatar(data: avatar, name: name) }
                    if mode == .messenger && !mine { Spacer(minLength: 12) }
                }.frame(maxWidth: .infinity, alignment: mode == .messenger && mine ? .trailing : .leading)
            }
        }
    }
}
struct EntryEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var entry: Entry
    var me: String
    var partner: String
    var isDuplicate: (Entry) -> Bool
    var save: (Entry) -> Bool
    @State private var failed = false
    @State private var duplicateWarning = false
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Picker("Speaker", selection: $entry.speaker) { Text(me).tag(Speaker.me); Text(partner).tag(Speaker.partner); Text("System").tag(Speaker.system) }.pickerStyle(.segmented)
                Picker("Message type", selection: $entry.kind) { ForEach(Kind.allCases) { Text($0.rawValue).tag($0) } }
                Button("Paste from clipboard", systemImage: "doc.on.clipboard") { if let text = UIPasteboard.general.string { entry.text += text } }
                TextEditor(text: $entry.text).font(.body).padding(6).background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                Text("\(entry.text.split(whereSeparator: { $0.isWhitespace }).count) words").font(.caption).foregroundStyle(.secondary)
                if failed { Text("Message was not saved. Your draft is still here.").font(.caption).foregroundStyle(.orange) }
            }.padding().navigationTitle("Message").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button("Save") { if isDuplicate(entry) { duplicateWarning = true } else { finishSave() } }.disabled(entry.text.isEmpty) }
                }
            .alert("Possible duplicate", isPresented: $duplicateWarning) {
                Button("Save anyway") { finishSave() }
                Button("Keep editing", role: .cancel) {}
            } message: { Text("A matching message already exists in this story.") }
        }
    }
    func finishSave() { if save(entry) { dismiss() } else { failed = true } }
}

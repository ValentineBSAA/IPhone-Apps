import SwiftUI
import PhotosUI
import LocalAuthentication
import UniformTypeIdentifiers
import UIKit

@main struct RPSaverApp: App {
    @StateObject private var store = ArchiveStore()
    var body: some Scene {
        WindowGroup { RootView().environmentObject(store).tint(Color(red: 0.68, green: 0.55, blue: 0.94)).preferredColorScheme(.dark) }
    }
}
struct RootView: View {
    @EnvironmentObject var store: ArchiveStore
    @Environment(\.scenePhase) private var phase
    @AppStorage("faceLock") private var faceLock = false
    @State private var unlocked = false
    @State private var authenticating = false
    @State private var lockError = ""
    var body: some View {
        ZStack {
            if !faceLock || unlocked {
                TabView {
                    NavigationStack { LibraryView() }.tabItem { Label("Library", systemImage: "books.vertical") }
                    NavigationStack { SearchView() }.tabItem { Label("Search", systemImage: "magnifyingglass") }
                    NavigationStack { SettingsView() }.tabItem { Label("Settings", systemImage: "gearshape") }
                }
            } else {
                VStack(spacing: 24) {
                    Image(systemName: "lock.shield").font(.system(size: 52))
                    Text("Your private library").font(.title2.bold())
                    Button("Unlock RPSaver") { authenticate() }.buttonStyle(.borderedProminent).disabled(authenticating)
                    Text(lockError).font(.footnote).foregroundStyle(.secondary)
                }.padding()
            }
            if phase != .active {
                Color.black.ignoresSafeArea().overlay(Image(systemName: "books.vertical.fill").font(.largeTitle))
            }
        }
        .onChange(of: phase) { value in
            if value == .background { unlocked = false }
        }
        .alert("RPSaver", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
            Button("OK") { store.error = nil }
        } message: { Text(store.error ?? "") }
    }
    func authenticate() {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            lockError = error?.localizedDescription ?? "Device authentication unavailable."; return
        }
        authenticating = true
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock your private roleplay library") { success, failure in
            DispatchQueue.main.async {
                authenticating = false
                unlocked = success
                lockError = success ? "" : failure?.localizedDescription ?? "Authentication failed."
            }
        }
    }
}
struct Avatar: View {
    var data: Data?
    var name: String
    var size: CGFloat = 36
    var body: some View {
        Group {
            if let data, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ZStack { Circle().fill(Color.purple.opacity(0.4)); Text(String(name.prefix(1)).uppercased()).font(.headline) }
            }
        }.frame(width: size, height: size).clipShape(Circle()).accessibilityLabel(name)
    }
}
struct LibraryView: View {
    @EnvironmentObject var store: ArchiveStore
    @State private var adding = false
    @State private var title = ""
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                Text("Your stories, beautifully kept.").foregroundStyle(.secondary)
                if store.archive.conversations.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "book.closed").font(.system(size: 50)).foregroundStyle(.purple)
                        Text("A library waiting to be written").font(.title3.bold())
                        Text("Create a conversation or import an existing archive in Settings.").foregroundStyle(.secondary).multilineTextAlignment(.center)
                        Button("New conversation") { adding = true }.buttonStyle(.borderedProminent).disabled(!store.ready)
                    }.frame(maxWidth: .infinity).padding(24)
                }
                ForEach(store.archive.conversations.sorted { $0.pinned && !$1.pinned }) { c in
                    NavigationLink { ConversationView(cid: c.id) } label: {
                        HStack(spacing: 14) {
                            Avatar(data: c.cover ?? c.partnerAvatar, name: c.title, size: 68)
                            VStack(alignment: .leading, spacing: 6) {
                                Text(c.title).font(.title3.bold()).foregroundStyle(.primary)
                                Text(c.partner + " · \(c.stories.count) stories").font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if c.pinned { Image(systemName: "pin.fill") }
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                        }.padding(15).background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 20))
                    }.buttonStyle(.plain)
                }
            }.padding()
        }.navigationTitle("RPSaver").toolbar {
            Button { adding = true } label: { Image(systemName: "plus") }.disabled(!store.ready)
        }.alert("New conversation", isPresented: $adding) {
            TextField("Conversation title", text: $title)
            Button("Create") { if !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { store.change { $0.conversations.append(Conversation(title: title)) }; title = "" } }
            Button("Cancel", role: .cancel) {}
        }
    }
}
struct ConversationView: View {
    @EnvironmentObject var store: ArchiveStore
    var cid: UUID
    @State private var adding = false
    @State private var editing = false
    @State private var title = ""
    var body: some View {
        Group {
            if let c = store.conversation(cid) {
                List {
                    Section {
                        HStack {
                            Avatar(data: c.myAvatar, name: c.me, size: 54)
                            Text(c.me)
                            Spacer()
                            Text(c.partner)
                            Avatar(data: c.partnerAvatar, name: c.partner, size: 54)
                        }.padding(.vertical, 8)
                    }
                    Section("Stories") {
                        ForEach(c.stories) { s in
                            NavigationLink { ReaderView(cid: cid, sid: s.id) } label: {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(s.title).font(.headline)
                                    Text("\(s.entries.count) messages").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        Button("New story", systemImage: "plus") { adding = true }
                    }
                }.navigationTitle(c.title).toolbar { Button("Edit profile") { editing = true } }
                .sheet(isPresented: $editing) { ProfileEditor(cid: cid, draft: c) }
                .alert("New story", isPresented: $adding) {
                    TextField("Title", text: $title)
                    Button("Create") { if !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { store.editConversation(cid) { $0.stories.append(Story(title: title)) }; title = "" } }
                    Button("Cancel", role: .cancel) {}
                }
            } else { Text("Conversation not available") }
        }
    }
}
struct ProfileEditor: View {
    @EnvironmentObject var store: ArchiveStore
    @Environment(\.dismiss) private var dismiss
    var cid: UUID
    @State var draft: Conversation
    @State private var myPhoto: PhotosPickerItem?
    @State private var partnerPhoto: PhotosPickerItem?
    @State private var coverPhoto: PhotosPickerItem?
    var body: some View {
        NavigationStack {
            Form {
                TextField("Conversation name", text: $draft.title)
                TextField("Your name", text: $draft.me)
                PhotosPicker(selection: $myPhoto, matching: .images) { HStack { Avatar(data: draft.myAvatar, name: draft.me); Text("Your profile picture") } }
                TextField("Partner name", text: $draft.partner)
                PhotosPicker(selection: $partnerPhoto, matching: .images) { HStack { Avatar(data: draft.partnerAvatar, name: draft.partner); Text("Partner profile picture") } }
                PhotosPicker(selection: $coverPhoto, matching: .images) { HStack { Avatar(data: draft.cover, name: draft.title); Text("Conversation cover") } }
                Toggle("Pin conversation", isOn: $draft.pinned)
                Picker("Theme", selection: $draft.theme) { ForEach(["Midnight Violet", "OLED Black", "Rosewood", "Enchanted Forest"], id: \.self) { Text($0) } }
            }.navigationTitle("Profiles").toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") {
                    if store.editConversation(cid, { c in
                        c.title = draft.title; c.me = draft.me; c.partner = draft.partner
                        c.myAvatar = draft.myAvatar; c.partnerAvatar = draft.partnerAvatar
                        c.cover = draft.cover; c.theme = draft.theme; c.pinned = draft.pinned
                    }) { dismiss() }
                } }
            }
            .onChange(of: myPhoto) { item in Task { if let data = try? await item?.loadTransferable(type: Data.self) { draft.myAvatar = thumbnail(data) } } }
            .onChange(of: partnerPhoto) { item in Task { if let data = try? await item?.loadTransferable(type: Data.self) { draft.partnerAvatar = thumbnail(data) } } }
            .onChange(of: coverPhoto) { item in Task { if let data = try? await item?.loadTransferable(type: Data.self) { draft.cover = thumbnail(data) } } }
        }
    }
    func thumbnail(_ data: Data) -> Data? {
        guard let image = UIImage(data: data), image.size.width > 0, image.size.height > 0 else { return nil }
        let ratio = min(1, 800 / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }.jpegData(compressionQuality: 0.85)
    }
}

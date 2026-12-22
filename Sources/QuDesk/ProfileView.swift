import SwiftUI
import UniformTypeIdentifiers
import DeskKit
import MixCore

struct ProfileView: View {
    @ObservedObject var model: WindowModel
    @State private var incoming: ChurchProfile?
    @State private var title = ""
    @State private var slot = 4
    @State private var nickname = ""
    @State private var track = 0
    @State private var note = ""
    @State private var message = ""
    @State private var baseline: String?
    @State private var canRestore = false

    // Distinct picker IDs for mono inputs and mix destinations.
    private var keys: [Int] { Array(1...32) + DeskSelection.mixes.map { 100+$0 } }
    private func label(_ id:Int) -> String {
        id < 100 ? "CH \(id)" : DeskSelection.title(id-100)
    }
    private func observed(_ id:Int) -> String? {
        id < 100 ? model.observedInputs[id] : model.observedMixes[id-100]
    }
    private func entry(_ id:Int, in profile: ChurchProfile) -> ProfileEntry? {
        id < 100 ? profile.inputs[id] : profile.mixes[id-100]
    }

    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:14) {
                HStack {
                    Text(incoming == nil ? "Church profile" : "Review import").font(.title2.bold())
                    Spacer()
                    if let incoming {
                        Button("Cancel") { self.incoming = nil; message = "" }
                        Button("Use profile") { save(incoming) }.tint(Color.focus)
                    } else {
                        Button("Previous") { if let url = model.profileStore?.backupURL { preview(url) } }
                            .disabled(!canRestore)
                        Button("Import") { chooseFile() }
                        Button("Export") { export() }
                    }
                }
                if let incoming {
                    Text("\(model.profile.name)  →  \(incoming.name)").font(.headline)
                    Text("This replaces the local profile. A copy of your previous profile stays on this Mac. No desk settings change.").foregroundColor(Color.mutedText)
                } else {
                    editor
                }
                if !message.isEmpty { Text(message).foregroundColor(Color.gold) }
                entries(incoming ?? model.profile)
            }.frame(maxWidth:810,alignment:.leading).padding(16).frame(maxWidth:.infinity)
        }
        .onAppear { title = model.profile.name; slot = model.selection.channel; reload() }
        .onChange(of:slot) { _ in reload() }
        .onChange(of:observed(slot)) { _ in
            if baseline != observed(slot) { reload(); message = "Label changed. Review this slot again." }
        }
    }

    private var editor: some View {
        VStack(alignment:.leading,spacing:11) {
            HStack {
                TextField("Profile name",text:$title).accessibilityLabel("Profile name")
                Button("Rename") {
                    var next = model.profile
                    next.name = title
                    save(next)
                }.disabled(title == model.profile.name)
            }
            HStack {
                Picker("Strip",selection:$slot) {
                    ForEach(keys,id:\.self) { id in Text(label(id)+"   "+(observed(id) ?? "—")).tag(id) }
                }.labelsHidden().frame(maxWidth:.infinity)
                Picker("USB",selection:$track) {
                    Text("Unmapped").tag(0)
                    ForEach(1...32,id:\.self) { i in Text("Track \(i)").tag(i) }
                }.frame(width:166)
            }
            TextField("Nickname, e.g. Grand Piano",text:$nickname).accessibilityLabel("Nickname")
            TextField("Optional patch or tap note",text:$note).accessibilityLabel("Patch note")
            HStack {
                Text(model.selection.permitsEditing ? "Rehearsal labels" : "From the Qu-32")
                    .foregroundColor(Color.mutedText)
                Spacer()
                Button("Remove") { change(nil) }.disabled(entry(slot,in:model.profile) == nil)
                Button("Save label") {
                    guard let source = observed(slot), source == baseline else { return }
                    change(ProfileEntry(nickname:nickname.trimmingCharacters(in:.whitespaces),
                                        observedName:source,usbTrack:track == 0 ? nil : track,note:note))
                }.disabled(baseline?.isEmpty != false || nickname.isEmpty)
            }
        }.padding(14).background(Color.panel).cornerRadius(9).textFieldStyle(.roundedBorder)
    }

    @ViewBuilder private func entries(_ profile:ChurchProfile) -> some View {
        let issues = profile.mismatches(inputNames:model.observedInputs,mixNames:model.observedMixes)
        Text("SAVED LABELS   /   \(profile.inputs.count + profile.mixes.count)")
            .font(.caption.monospaced().bold()).foregroundColor(Color.focus)
        ForEach(keys,id:\.self) { id in
            let before = entry(id,in:model.profile)
            let next = entry(id,in:profile)
            if before != nil || next != nil {
                Button { slot = id } label: {
                    HStack(spacing:10) {
                        Text(label(id)).frame(width:68,alignment:.leading).foregroundColor(Color.focus)
                        VStack(alignment:.leading,spacing:4) {
                            if let item = next {
                                Text(item.nickname).bold()
                                Text(item.observedName + (item.note.isEmpty ? "" : "  ·  " + item.note)).foregroundColor(Color.mutedText)
                            }
                            if incoming != nil && before != next {
                                Text(before.map { "Replaces \($0.nickname)  ·  \($0.observedName)  ·  \($0.note)" } ?? "New entry")
                                    .foregroundColor(Color.gold)
                            }
                        }
                        Spacer(minLength:2)
                        if let usb = next?.usbTrack { Text("USB \(usb)").foregroundColor(Color.mutedText) }
                        if next == nil { Text("Remove").foregroundColor(Color.gold) }
                        else if incoming == nil { Image(systemName:"pencil").foregroundColor(Color.mutedText) }
                    }.padding(10).background(Color.panel).cornerRadius(6).contentShape(Rectangle())
                }.buttonStyle(.plain).allowsHitTesting(incoming == nil)
            }
        }
        ForEach(issues,id:\.self) { Text($0).foregroundColor(Color.gold) }
        Text("Nicknames require matching labels. Check USB routing at the desk. Export shares saved labels and notes only.")
            .font(.callout).foregroundColor(Color.mutedText)
    }

    private func reload() {
        let item = entry(slot,in:model.profile)
        nickname = item?.nickname ?? ""
        note = item?.note ?? ""
        track = item?.usbTrack ?? 0
        baseline = observed(slot)
        message = ""
        canRestore = model.profileStore.map { FileManager.default.fileExists(atPath:$0.backupURL.path) } ?? false
    }
    private func change(_ item:ProfileEntry?) {
        var next = model.profile
        next.name = title
        if slot < 100 { next.inputs[slot] = item } else { next.mixes[slot-100] = item }
        save(next)
    }
    private func save(_ profile:ChurchProfile) {
        do {
            if profile != model.profile { try model.apply(profile:profile) }
            incoming = nil
            title = profile.name
            reload()
            message = "Saved on this Mac."
        } catch { message = error.localizedDescription }
    }
    private func preview(_ url:URL) {
        do { incoming = try ProfileStore.read(url); message = "" }
        catch { message = error.localizedDescription }
    }
    private var fileType: UTType { UTType(filenameExtension:"qu32profile") ?? .data }
    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [fileType]
        if panel.runModal() == .OK, let url = panel.url { preview(url) }
    }
    private func export() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [fileType]
        panel.nameFieldStringValue = "Church.qu32profile"
        guard panel.runModal() == .OK, let url = panel.url, let store = model.profileStore else { return }
        do { try store.export(model.profile,to:url); message = "Exported \(url.lastPathComponent)" }
        catch { message = error.localizedDescription }
    }
}

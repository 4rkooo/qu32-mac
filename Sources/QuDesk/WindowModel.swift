import SwiftUI
import DeskKit
import MixCore
import QuAudio
import QuLink
import QuVoice

enum DeskPanel: String, CaseIterable {
    case mixer = "Mixer", processing = "Processing", profile = "Profile"
    case effects = "FX", groups = "DCAs", voice = "Voice", history = "History", path = "Signal path", check = "Desk check"
}

struct CommandRecord: Identifiable {
    let id = UUID()
    let request: String
    let reply: String
    let spoken: Bool
    let time = Date()
}

/// The rehearsal surface owns the only mutable faders. Neither adapter has a mix-write API.
final class WindowModel: ObservableObject {
    @Published private(set) var selection = DeskSelection()
    @Published private(set) var notice = "Try “Give the drummer a little more Main Keys”."
    @Published private(set) var network = QuSnapshot()
    @Published private(set) var audio = AudioSnapshot()
    @Published var address = ""
    @Published var uid = ""
    @Published var draft = "" {
        didSet { if !draft.isEmpty { voice.cancel() } }
    }
    @Published private(set) var panel = DeskPanel.mixer
    @Published private(set) var history = [CommandRecord]()
    @Published private(set) var profile = ChurchProfile()
    @Published private(set) var startAtInput = false
    @Published private var settings = [Int:InputProcessing]()
    let voice: VoiceController
    let profileStore: ProfileStore?
    var processing: InputProcessing { settings[selection.channel] ?? InputProcessing() }
    var report: DeskReport { DeskReport(snapshot:network, audio:audio, profile:profile) }
    var panels: [DeskPanel] {
        selection.permitsEditing ? [.mixer, .processing, .effects, .groups, .profile, .voice, .history] : [.mixer, .path, .profile, .check]
    }
    private var desk = DemoMixer()
    private let link: QuLinkClient
    private let monitor: QuAudioMonitor

    init(inputDriver: AudioInputDriver = CoreInputDriver(), profileStore: ProfileStore? = nil,
         voice: VoiceController = VoiceController(), link: QuLinkClient = QuLinkClient()) {
        self.link = link
        self.profileStore = profileStore
        self.voice = voice
        monitor = QuAudioMonitor(driver: inputDriver)
        if let store = profileStore, FileManager.default.fileExists(atPath:store.fileURL.path) {
            do { profile = try ProfileStore.read(store.fileURL) }
            catch { notice = "Profile unavailable. Open Profile to review a backup." }
        }
        configureDesk()
        voice.onFinal = { [weak self] text in
            guard let self, self.draft.isEmpty, self.selection.permitsEditing else { return }
            self.ask(text, spoken:true)
        }
        link.onSnapshot = { [weak self] in self?.network = $0 }
        monitor.onUpdate = { [weak self] snapshot in
            guard let self else { return }
            self.audio = snapshot
            if !snapshot.devices.contains(where: { $0.uid == self.uid }) {
                self.uid = snapshot.devices.first?.uid ?? ""
            }
        }
    }

    private func configureDesk() {
        desk.gainForGuidance = { [weak self] in self?.settings[$0]?.preampGain ?? 30 }
    }

    func show(_ next: DeskPanel) {
        guard selection.mode != .usb, panels.contains(next) else { return }
        voice.cancel()
        startAtInput = false
        panel = next
        if panel == .voice { voice.refresh() }
    }

    func updateProcessing(_ value: InputProcessing) {
        guard selection.permitsEditing else { return }
        voice.cancel()
        settings[selection.channel] = value
        desk.invalidateHistory()
        notice = "CH \(selection.channel) · Manual settings in rehearsal only."
    }

    @Published private(set) var effects = RehearsalFX()
    func updateEffects(_ value: RehearsalFX) {
        guard selection.permitsEditing else { return }
        voice.cancel()
        effects = value
        desk.invalidateHistory()
        notice = "FX updated in rehearsal only."
    }

    var groups: RehearsalGroups { desk.groups }
    func updateGroups(_ value: RehearsalGroups) {
        guard selection.permitsEditing else { return }
        voice.cancel()
        desk.setGroups(value)
        notice = "DCA updated in rehearsal only."
    }

    var observedInputs: [Int:String] {
        if selection.permitsEditing {
            return Dictionary(uniqueKeysWithValues:(1...32).map { ($0, desk.name($0)) })
        }
        return network.isSynced ? network.names : [:]
    }

    var observedMixes: [Int:String] {
        if selection.permitsEditing {
            var names = Dictionary(uniqueKeysWithValues:DeskSelection.mixes.map { ($0,DeskSelection.title($0)) })
            names[0] = "Room"; names[2] = "Drummer"; names[9] = "Stream"
            return names
        }
        return network.isSynced ? network.masterNames : [:]
    }

    func apply(profile value: ChurchProfile) throws {
        try value.validate()
        try profileStore?.save(value)
        voice.cancel()
        desk.invalidateHistory()
        draft = ""
        profile = value
        notice = "Profile saved. Unmatched names stay inactive."
    }

    func clearHistory() { history.removeAll() }

    func pick(mode: Mode) {
        guard mode != selection.mode else { return }
        voice.cancel()
        panel = .mixer
        startAtInput = false
        draft = ""
        desk.stop()
        if audio.pendingUID != nil { monitor.stop() }
        selection.mode = mode
        notice = "Rehearsal only. No mixer changes are sent."
        if mode == .usb { monitor.refresh() }
    }
    func pick(mix: Int) {
        voice.cancel()
        desk.stop()
        selection.show(channel:selection.channel,mix:mix)
    }
    func focus(_ input:Int) {
        voice.cancel()
        desk.stop()
        selection.show(channel:input,mix:selection.mix)
    }
    func edit(_ ch:Int, db: Double) {
        guard selection.permitsEditing else { return }
        voice.cancel()
        desk.setLevel(db,channel:ch,mix:selection.mix)
        notice = "\(strip(ch).title)  ·  \(selection.destination)  ·  \(Fader.text(db)) dB"
    }
    func mute(_ ch:Int) {
        guard selection.permitsEditing else { return }
        let mix = selection.mix
        voice.cancel()
        if let group = groups.mutedBy(ch) {
            notice = "\(group.name) DCA is muted. Individual mutes are unchanged."
            return
        }
        desk.setMute(!desk.muted(ch,mix:mix), channel:ch, mix:mix)
        let muted = desk.muted(ch,mix:mix)
        notice = "\(strip(ch).title) \(muted ? "muted" : "unmuted") · " + (ch == 0 ? selection.destination : "all demo mixes")
    }
    func ask(_ text:String, spoken:Bool = false) {
        let request = text.trimmingCharacters(in:.whitespacesAndNewlines)
        guard selection.permitsEditing, !request.isEmpty else { return }
        voice.cancel()
        draft = ""
        do {
            let resolved = try profile.resolve(request, inputNames:observedInputs, mixNames:observedMixes)
            notice = desk.command(resolved)
            if let ch = desk.lastChannel {
                selection.show(channel:ch == 0 ? selection.channel : ch, mix:desk.lastMix ?? selection.mix)
                startAtInput = desk.lastGainRequest != nil
                panel = startAtInput ? .processing : .mixer
            }
        } catch {
            desk.stop()
            notice = error.localizedDescription
        }
        history.insert(CommandRecord(request:String(request.prefix(240)), reply:notice, spoken:spoken),at:0)
        if history.count > 40 { history.removeLast() }
    }
    func reset() {
        guard selection.permitsEditing else { return }
        voice.cancel()
        history.removeAll()
        settings.removeAll()
        effects = RehearsalFX()
        panel = .mixer
        startAtInput = false
        desk = DemoMixer()
        configureDesk()
        selection = DeskSelection()
        draft = ""
        notice = "Rehearsal reset. No hardware changes."
    }
    func connect() {
        if network.isSynced || network.isConnecting { link.stop() }
        else { link.start(host:address) }
    }
    func refreshAudio() { monitor.refresh() }
    func startAudio() {
        guard selection.mode == .usb, audio.pendingUID == nil, audio.activeUID == nil else { return }
        monitor.start(uid:uid)
    }
    func clearPeaks() { monitor.clearPeaks() }
    func stopAudio() { monitor.stop() }
    func close() { voice.cancel(); link.stop(); monitor.stop() }

    /// Never infer a USB track from a channel number or use rehearsal labels.
    func usbLabel(_ track: Int) -> String? {
        guard network.isSynced else { return nil }
        for input in [true,false] {
            let entries = input ? profile.inputs : profile.mixes
            let labels = input ? network.names : network.masterNames
            guard let slot = entries.first(where:{ $0.value.usbTrack == track })?.key,
                  let item = profile.activeEntry(input:input,slot:slot,labels:labels) else { continue }
            let name = input ? "CH \(slot)" : DeskSelection.title(slot)
            return "\(name) · \(item.nickname)"
        }
        return nil
    }

    func busName(_ mix: Int) -> String {
        if profile.mixes[mix] != nil,
           let alias = profile.activeEntry(input:false, slot:mix, labels:observedMixes) { return alias.nickname }
        if !selection.permitsEditing { return network.isSynced ? network.masterNames[mix] ?? "" : "" }
        switch mix { case 0: return "Room"; case 2: return "Drummer"; case 9: return "Stream"; default: return "" }
    }
    func strip(_ channel:Int) -> StripData {
        let mix = selection.mix
        let master = channel == 0
        let selected = selection.channel == channel
        let bus = busName(mix)
        let rawName = selection.permitsEditing ? desk.name(channel) : (network.isSynced ? network.names[channel] : nil)
        let alias = profile.inputs[channel] == nil ? nil :
            profile.activeEntry(input:true, slot:channel, labels:observedInputs)?.nickname
        let mixName = bus.isEmpty ? selection.destination : bus
        if selection.permitsEditing {
            let level = desk.level(channel,mix:mix)
            let muted = desk.muted(channel,mix:mix)
            let fixture = [-13.0,-21,-24,-18,-12,-26,-14,-20,-24][channel % 9]
            let peak = muted || (channel != 0 && desk.muted(0,mix:mix)) ? -120 : min(0,fixture+level*0.45)
            return StripData(channel:channel,title:master ? mixName : alias ?? desk.name(channel),
                             db:level,muted:muted,peak:peak,selected:selected,mix:mix)
        }
        let title = alias ?? rawName ?? ""
        let input = title.isEmpty ? "Input \(channel)" : title
        let fader = mix == 0 ? network.faders[channel] : network.sends[mix]?[channel]
        let ready = network.isSynced && selection.mode == .monitor
        return StripData(channel:channel,title:master ? mixName : input,
                         db:ready ? (master ? network.masters[mix] : fader) : nil,
                         muted:ready ? (master ? network.masterMutes[mix] : network.mutes[channel]) : nil,
                         peak:ready ? (master ? network.masterMeters[mix] : network.meters[channel]) : nil,
                         selected:selected,demo:false,mix:mix)
    }
}

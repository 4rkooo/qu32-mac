import SwiftUI
import DeskKit
import MixCore
import QuAudio
import QuLink

/// The rehearsal surface owns the only mutable faders. Neither adapter has a mix-write API.
final class WindowModel: ObservableObject {
    @Published private(set) var selection = DeskSelection()
    @Published private(set) var notice = "Try “Give the drummer a little more Main Keys”."
    @Published private(set) var network = QuSnapshot()
    @Published private(set) var audio = AudioSnapshot()
    @Published var address = ""
    @Published var uid = ""
    @Published var draft = ""
    private var desk = DemoMixer()
    private let link = QuLinkClient()
    private let monitor: QuAudioMonitor

    init(inputDriver: AudioInputDriver = CoreInputDriver()) {
        monitor = QuAudioMonitor(driver: inputDriver)
        link.onSnapshot = { [weak self] in self?.network = $0 }
        monitor.onUpdate = { [weak self] snapshot in
            guard let self else { return }
            self.audio = snapshot
            if !snapshot.devices.contains(where: { $0.uid == self.uid }) {
                self.uid = snapshot.devices.first?.uid ?? ""
            }
        }
    }

    func pick(mode: Mode) {
        guard mode != selection.mode else { return }
        draft = ""
        desk.stop()
        if audio.pendingUID != nil { monitor.stop() }
        selection.mode = mode
        notice = "Rehearsal only. No mixer changes are sent."
        if mode == .usb { monitor.refresh() }
    }
    func pick(mix: Int) {
        desk.stop()
        selection.show(channel:selection.channel,mix:mix)
    }
    func focus(_ input:Int) {
        desk.stop()
        selection.show(channel:input,mix:selection.mix)
    }
    func edit(_ ch:Int, db: Double) {
        guard selection.permitsEditing else { return }
        desk.setLevel(db,channel:ch,mix:selection.mix)
        notice = "\(strip(ch).title)  ·  \(selection.destination)  ·  \(Fader.text(db)) dB"
    }
    func mute(_ ch:Int) {
        guard selection.permitsEditing else { return }
        let mix = selection.mix
        guard !desk.mutedByDCA(ch) else {
            notice = "Band DCA is muted. Unmute the band first. Individual mutes are unchanged."
            return
        }
        desk.setMute(!desk.muted(ch,mix:mix), channel:ch, mix:mix)
        let muted = desk.muted(ch,mix:mix)
        notice = "\(strip(ch).title) \(muted ? "muted" : "unmuted") · " + (ch == 0 ? selection.destination : "all demo mixes")
    }
    func ask(_ text:String) {
        guard selection.permitsEditing, !text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { return }
        draft = ""
        notice = desk.command(text)
        if let ch = desk.lastChannel {
            selection.show(channel:ch == 0 ? selection.channel : ch, mix:desk.lastMix ?? selection.mix)
        }
    }
    func reset() {
        guard selection.permitsEditing else { return }
        desk = DemoMixer()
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
    func stopAudio() { monitor.stop() }
    func close() { link.stop(); monitor.stop() }

    func busName(_ mix: Int) -> String {
        if !selection.permitsEditing { return network.masterNames[mix] ?? "" }
        switch mix { case 0: return "Room"; case 2: return "Drummer"; case 9: return "Stream"; default: return "" }
    }
    func strip(_ channel:Int) -> StripData {
        let mix = selection.mix
        let master = channel == 0
        let selected = selection.channel == channel
        let bus = busName(mix)
        let mixName = bus.isEmpty ? selection.destination : bus
        if selection.permitsEditing {
            let level = desk.level(channel,mix:mix)
            let muted = desk.muted(channel,mix:mix)
            let fixture = [-13.0,-21,-24,-18,-12,-26,-14,-20,-24][channel % 9]
            let peak = muted || (channel != 0 && desk.muted(0,mix:mix)) ? -120 : min(0,fixture+level*0.45)
            return StripData(channel:channel,title:master ? mixName : desk.name(channel),
                             db:level,muted:muted,peak:peak,selected:selected,mix:mix)
        }
        let title = network.names[channel] ?? ""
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

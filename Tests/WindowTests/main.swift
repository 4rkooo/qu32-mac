import Foundation
import DeskKit
import MixCore
import QuLink
import QuAudio

let model = WindowModel()
precondition(model.selection.mode == .rehearsal)
let original = model.strip(4).db
model.ask("Give the drummer a little more Main Keys")
precondition(model.selection.mix == 2 && model.strip(4).db == -9.5)
model.ask("Undo")
precondition(model.strip(4).db == -10)
model.pick(mix: 0)
precondition(model.strip(4).db == original)
model.pick(mode: .monitor)
precondition(!model.selection.permitsEditing)
precondition(model.strip(4).db == nil && model.strip(4).peak == nil)
model.ask("turn up keys")
model.edit(4, db: 10)
model.mute(4)
model.pick(mode: .rehearsal)
precondition(model.strip(4).db == original && model.strip(4).muted == false)

// Direct edits must not shift a different fader under the pointer in compact mode.
let visible = model.selection.visible(count: 3)
model.edit(3, db:-2.5)
model.edit(3, db:-2)
let stayedPut = model.selection.visible(count:3) == visible
if !stayedPut { print("FAIL: direct edit moved compact strips") }
model.ask("Mute Kick")
model.ask("Mute the band")
model.mute(1)
let explained = model.notice.contains("Band DCA")
model.ask("Unmute the band")
let independentMute = model.strip(1).muted == true && explained
if !independentMute { print("FAIL: DCA toggle cleared the channel mute or didn't explain the lock") }
if !stayedPut || !independentMute { exit(1) }
print("Window passed • isolation, stable compact edits and independent mutes")

// A permission sheet can outlive the USB tab. A late grant must not start capture.
final class DelayedAudio: AudioInputDriver {
    var reply: ((Bool) -> Void)?
    var opens = 0
    func devices() -> [QuAudioDevice] {
        [QuAudioDevice(uid:"fake", name:"Qu-32", channels:32, sampleRate:48000, isUSB:true)!]
    }
    func authorize(_ completion: @escaping (Bool) -> Void) { reply = completion }
    func open(_ input: QuAudioDevice, window: MeterWindow) throws -> AudioInputStream {
        opens += 1
        throw CocoaError(.fileNoSuchFile)
    }
}
let stub = DelayedAudio()
let usb = WindowModel(inputDriver:stub)
usb.pick(mode:.usb)
precondition(usb.uid == "fake" && stub.reply == nil)
usb.startAudio()
precondition(usb.audio.pendingUID == "fake")
usb.pick(mode:.rehearsal)
precondition(usb.audio.pendingUID == nil)
stub.reply?(true)
RunLoop.main.run(until:Date().addingTimeInterval(0.03))
precondition(stub.opens == 0 && usb.audio.activeUID == nil)
stub.reply = nil
usb.startAudio()
precondition(stub.reply == nil)
print("Window passed • leaving USB cancels pending input")

// Only file-backed tests get a storage URL. All other windows are memory-only.
let scratch = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
let store = ProfileStore(directory: scratch)
let rehearsal = WindowModel(profileStore: store)
var config = ChurchProfile()
config.name = "Rehearsal A"
config.inputs[4] = ProfileEntry(nickname:"Grand Piano", observedName:"Main Keys", usbTrack: 14)
config.mixes[2] = ProfileEntry(nickname:"Stage Left", observedName:"Drummer")
try rehearsal.apply(profile: config)
let handoff = scratch.appendingPathComponent("transfer.qu32profile")
try store.export(config, to:handoff)
precondition(tryLoad(handoff) == config)
func tryLoad(_ url:URL) -> ChurchProfile? { try? ProfileStore.read(url) }
rehearsal.ask("More Grand Piano in Stage Left")
precondition(rehearsal.strip(4).db == -9.5 && rehearsal.selection.mix == 2)
precondition(rehearsal.strip(4).title == "Grand Piano" && rehearsal.busName(2) == "Stage Left")
let second = WindowModel(profileStore:store)
precondition(second.profile == config && second.strip(4).db == -8)
second.pick(mix:2)
precondition(second.strip(4).db == -10)
config.name = "Rehearsal B"
try rehearsal.apply(profile: config)
precondition(tryLoad(store.backupURL)?.name == "Rehearsal A")
config.inputs[4]?.observedName = "Old label"
try rehearsal.apply(profile:config)
precondition(rehearsal.strip(4).title == "Main Keys")
rehearsal.ask("More Grand Piano in Stage Left")
precondition(rehearsal.strip(4).db == -9.5)
var invalid = config
invalid.inputs[34] = config.inputs[4]
do { try rehearsal.apply(profile: invalid); fatalError("invalid profile saved") } catch {}
precondition(rehearsal.profile == config && tryLoad(store.fileURL) == config)
try Data(repeating:0,count:ChurchProfile.maxBytes + 1).write(to:handoff)
precondition(tryLoad(handoff) == nil)
try FileManager.default.removeItem(at:scratch)
print("Window passed • handoff, stale labels, file size, backup and no recalled faders")

let tools = WindowModel()
tools.show(.processing)
var settings = tools.processing
settings.preampGain = 35
settings.compressorEnabled = true
tools.updateProcessing(settings)
tools.focus(3)
precondition(tools.processing.preampGain == 30 && !tools.processing.compressorEnabled)
tools.focus(4)
tools.ask("Lower Main Keys input gain by 5 dB")
precondition(tools.processing.preampGain == 35 && tools.notice.contains("+30"))
precondition(tools.panel == .processing && tools.startAtInput)
let originalGain = tools.processing
tools.ask("The main keys are too loud, adjust the compressor")
precondition(tools.processing == originalGain && tools.strip(4).db == -8)
tools.ask("More Main Keys in Mix 2")
precondition(tools.panel == .mixer && tools.strip(4).db == -9.5)
tools.pick(mode:.monitor)
tools.show(.processing)
precondition(tools.panel != .processing)
tools.ask("Unmute Pastor")
precondition(tools.strip(4).db == nil && tools.strip(4).peak == nil)
tools.pick(mode:.rehearsal)
tools.reset()
precondition(tools.processing == InputProcessing() && tools.history.isEmpty)
print("Window passed • per-channel settings, protected guidance and session reset")

var simulated = QuStream()
let sys: [UInt8] = [0xf0,0,0,0x1a,0x50,0x11,1,0,0]
simulated.receive(sys + [0x11,3,1,99,0xf7])
simulated.receive(sys + [2,0x23] + Array("Private".utf8) + [0xf7])
simulated.receive([0xb0,99,0x23,98,0x17,6,0x62,38,7])
let pending = DeskReport(snapshot:simulated.snapshot, audio:AudioSnapshot(), profile:config)
precondition(pending.inputCount == 0 && !pending.synced)
simulated.receive(sys + [0x14,0xf7])
let report = DeskReport(snapshot:simulated.snapshot, audio:AudioSnapshot(), profile:config)
precondition(report.inputCount == 1 && report.missingLabels == 31 && report.synced)
precondition(!report.text.contains("Private") && !report.text.contains(config.name))
precondition(report.text.contains("1.99") && report.text.contains("1 / 32"))
precondition(report.conflicts.count == 2 && report.usbTracks == 0)
print("Desk report passed • label privacy, partial sync and missing USB")

let dcaWindow = WindowModel()
dcaWindow.show(.groups)
precondition(dcaWindow.panel == .groups)
var newGroups = dcaWindow.groups
try newGroups.assign(slot:2, name:"Choir", members:[3,6,7])
dcaWindow.updateGroups(newGroups)
dcaWindow.ask("Mute channel 6")
dcaWindow.ask("Mute DCA Choir")
precondition(dcaWindow.strip(3).muted == true && dcaWindow.strip(7).muted == true)
dcaWindow.mute(7)
precondition(dcaWindow.notice.contains("Choir DCA"))
dcaWindow.ask("Undo")
precondition(dcaWindow.strip(6).muted == true && dcaWindow.strip(7).muted == false)
dcaWindow.pick(mode:.monitor)
dcaWindow.updateGroups(RehearsalGroups())
precondition(dcaWindow.groups == newGroups)
dcaWindow.pick(mode:.rehearsal)
dcaWindow.reset()
precondition(dcaWindow.groups.slots.count == 1)
print("DCA window passed • overlapping mutes, group undo and mode isolation")

import CoreAudio
@_spi(Testing) import QuVoice

final class WindowMic: VoiceDriver, VoiceStream {
    let offlineAvailable = true
    var event: ((VoiceEvent)->Void)?
    func devices() -> [VoiceDevice] {
        [VoiceDevice(uid:"test",name:"Operator",channels:1,transport:kAudioDeviceTransportTypeBuiltIn)!]
    }
    func requestSpeech(_ completion: @escaping (Bool)->Void) { completion(true) }
    func requestMicrophone(_ completion: @escaping (Bool)->Void) { completion(true) }
    func makeStream(uid:String,receive:@escaping (VoiceEvent)->Void) -> VoiceStream {
        event = receive
        return self
    }
    func start() { event?(.listening) }
    func finish() {}
    func cancel() {}
}
let microphone = WindowMic()
let speech = VoiceController(driver:microphone)
let spoken = WindowModel(voice:speech)
spoken.show(.voice)
speech.select(uid:"test")
speech.begin()
speech.end()
microphone.event?(.final("Give the drummer a little more Main Keys."))
microphone.event?(.final("Give the drummer a little more Main Keys."))
precondition(spoken.history.count == 1 && spoken.history[0].spoken && spoken.strip(4).db == -9.5)
for interrupt in [{ spoken.show(.history) }, { spoken.focus(3) }, { spoken.pick(mix:1) },
                  { spoken.draft = "unfinished" }, { spoken.pick(mode:.monitor) }] {
    spoken.draft = ""
    speech.begin()
    speech.end()
    interrupt()
    microphone.event?(.final("Mute the band"))
    precondition(spoken.history.count == 1 && !speech.isBusy)
}
print("Spoken window passed • one final response, cancellation on edits and stale speech")

let testLink = QuLinkClient()
let patch = WindowModel(link:testLink)
var patchProfile = ChurchProfile()
patchProfile.inputs[4] = ProfileEntry(nickname:"Piano", observedName:"Private", usbTrack:14)
try patch.apply(profile:patchProfile)
patch.pick(mode:.monitor)
precondition(patch.usbLabel(14) == nil)
testLink.onSnapshot?(simulated.snapshot)
precondition(patch.usbLabel(14) == "CH 4 · Piano" && patch.usbLabel(4) == nil)
precondition(patch.strip(4).title == "Piano")
simulated.receive(sys + [2,0x24] + Array("Piano".utf8) + [0xf7])
testLink.onSnapshot?(simulated.snapshot)
precondition(patch.usbLabel(14) == nil && patch.strip(4).title == "Private")
simulated.receive(sys + [2,0x23] + Array("Changed".utf8) + [0xf7])
testLink.onSnapshot?(simulated.snapshot)
precondition(patch.usbLabel(14) == nil && patch.strip(4).title == "Changed")
testLink.onSnapshot?(QuSnapshot())
precondition(patch.usbLabel(14) == nil && patch.strip(4).db == nil)
print("Patch labels passed • user mapping only, stale, duplicate and disconnected names")

let fxWindow = WindowModel()
fxWindow.ask("Give the drummer a little more Main Keys")
fxWindow.show(.effects)
var rack = fxWindow.effects
rack.setSend(-25, unit:.hall, channel:4)
rack.setReturn(-18, unit:.hall, mix:2)
fxWindow.updateEffects(rack)
fxWindow.ask("Undo")
precondition(fxWindow.notice.contains("manual") && fxWindow.strip(4).db == -9.5)
fxWindow.pick(mode:.monitor)
fxWindow.show(.effects)
fxWindow.updateEffects(RehearsalFX())
precondition(fxWindow.effects == rack && fxWindow.panel != .effects)
fxWindow.pick(mode:.rehearsal)
fxWindow.reset()
precondition(fxWindow.effects == RehearsalFX())
print("FX window passed • independent edits, manual override and reset")

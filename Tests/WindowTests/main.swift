import Foundation
import DeskKit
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

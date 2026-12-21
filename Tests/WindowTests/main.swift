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
print("Window passed • demo isolated from read-only data and commands")

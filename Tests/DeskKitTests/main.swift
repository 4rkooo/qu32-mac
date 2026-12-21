import DeskKit

var selection = DeskSelection()
precondition(selection.channels == Array(1...8))
selection.show(channel: 32, mix: 9)
precondition(selection.channels == Array(25...32))
precondition(selection.destination == "Mix 9–10")
precondition(selection.visible(count: 3) == [30,31,32])
selection.show(channel: 4, mix: 2)
precondition(selection.visible(count: 3) == [3,4,5])
selection.show(channel: 0, mix: 6)
precondition(selection.mix == 2 && selection.channel == 4)
precondition(selection.permitsEditing)
selection.mode = .monitor
precondition(!selection.permitsEditing)
selection.mode = .usb
precondition(!selection.permitsEditing)
for db in [-60.0, -30, -10, -5.5, 0, 10] {
    precondition(abs(Fader.db(at: Fader.position(db))-db) < 0.01)
}
precondition(Fader.db(at: 0) == -.infinity)
precondition(Fader.position(-.infinity) == 0)
precondition(Fader.position(0) > 0.7)
precondition(Fader.text(nil) == "—")
precondition(Fader.text(-.infinity) == "−∞")
precondition(Fader.nudge(-.infinity, up: false) == nil)
precondition(Fader.nudge(-.infinity, up: true) == nil)
precondition(Fader.nudge(nil, up: true) == nil)
precondition(Fader.nudge(-60, up: false) == nil)
precondition(Fader.nudge(10, up: true) == nil)
precondition(Fader.nudge(-8, up: true) == -7.5)
precondition(Fader.nudge(-8, up: false) == -8.5)
print("DeskKit passed • banks, compact focus, read-only modes, scale and unknown values")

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

// Rehearsal processing is a value owned by one channel. Curves are display models.
var strip = InputProcessing()
let flat = strip
precondition(strip.preampGain == 30 && strip.digitalTrim == 0 && strip.pan == 0)
precondition(!strip.highPassEnabled && !strip.gateEnabled && !strip.compressorEnabled)
precondition(strip.eqEnabled && EQBand.allCases.count == 4)
for frequency in [20.0, 100, 500, 1_000, 4_000, 20_000] {
    precondition(strip.responseDB(at: frequency) == 0)
}
strip[.lowMid].frequency = 500
strip[.lowMid].gain = 9
strip[.lowMid].width = 1
precondition(abs(strip.responseDB(at: 500) - 9) < 0.001)
precondition(abs(strip.responseDB(at: 500 * 2.0.squareRoot()) - 4.5) < 0.001)
strip[.highMid].frequency = 500
strip[.highMid].width = 1
strip[.highMid].gain = -9
precondition(abs(strip.responseDB(at: 500)) < 0.001)
precondition(abs(strip.responseDB(at: 670)) < 0.001)
strip[.highMid].gain = 0
strip.eqEnabled = false
precondition(strip.responseDB(at: 500) == 0 && strip[.lowMid].gain == 9)
strip.highPassEnabled = true
strip.highPassHz = 100
precondition(abs(strip.responseDB(at: 100) + 3.0103) < 0.001)
precondition(strip.responseDB(at: 50) < -12 && strip.responseDB(at: 800) > -0.01)
precondition(flat == InputProcessing() && flat != strip)

strip.preampGain = 80
strip.digitalTrim = -77
strip.pan = 500
strip.highPassHz = 4_000
precondition(strip.preampGain == 60 && strip.digitalTrim == -24 && strip.pan == 100)
precondition(strip.highPassHz == 2_000)
strip.preampGain = -50
strip.digitalTrim = 55
strip.pan = -300
strip.highPassHz = 0
precondition(strip.preampGain == -5 && strip.digitalTrim == 24 && strip.pan == -100)
precondition(strip.highPassHz == 20)
for band in EQBand.allCases {
    strip[band].frequency = 60_000
    strip[band].gain = 22
    strip[band].width = 92
    precondition(strip[band].frequency == 20_000 && strip[band].gain == 15 && strip[band].width == 1.5)
    strip[band].frequency = 0
    strip[band].gain = -88
    strip[band].width = 0
    precondition(strip[band].frequency == 20 && strip[band].gain == -15 && strip[band].width > 0)
}
let stored = strip
for invalid in [Double.nan, .infinity, -.infinity] {
    strip.preampGain = invalid
    strip[.low].frequency = invalid
    strip.compressorRatio = invalid
    precondition(strip == stored)
    precondition(strip.responseDB(at: invalid).isFinite)
}
precondition(strip.responseDB(at: 0).isFinite)

strip.gateThreshold = -30
strip.gateDepth = 20
strip.compressorThreshold = -20
strip.compressorRatio = 4
precondition(strip.gatedDB(-40) == -40 && strip.compressedDB(-4) == -4)
strip.gateEnabled = true
strip.compressorEnabled = true
precondition(strip.gatedDB(-40) == -60 && strip.gatedDB(-29) == -29)
precondition(strip.compressedDB(-4) == -16 && strip.compressedDB(-40) == -40)
strip.makeupGain = 3
precondition(strip.compressedDB(-4) == -13)
strip.gateAttack = 0
strip.gateHold = 9_000
strip.gateRelease = 0
strip.compressorRatio = 0
strip.compressorAttack = 0
strip.compressorRelease = 9_000
precondition(strip.gateAttack == 0.05 && strip.gateHold == 5_000 && strip.gateRelease == 10)
precondition(strip.compressorRatio == 1 && strip.compressorAttack == 0.3 && strip.compressorRelease == 2_000)
print("Processing passed • isolated settings, EQ response, bypass, dynamics and parameter limits")

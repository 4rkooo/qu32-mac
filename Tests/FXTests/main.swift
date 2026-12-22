import MixCore

var rack = RehearsalFX()
let fresh = rack
let units = RehearsalFX.Unit.allCases
let mixes = [0, 1, 2, 3, 4, 5, 7, 9]
precondition(units == [.hall, .plate, .delay, .chorus])
for unit in units {
    precondition(!rack.muted(unit))
    precondition(unit.range.contains(rack.control(unit)))
    precondition(rack.returnLevel(unit, mix: 0).isFinite)
    for mix in mixes.dropFirst() {
        precondition(rack.returnLevel(unit, mix: mix) == -.infinity)
    }
}

// Each control belongs to a single unit. Input sends are shared by all of its returns.
for (index, unit) in units.enumerated() {
    for channel in 1...32 {
        rack.setSend(-Double(channel + index), unit: unit, channel: channel)
    }
    for mix in mixes {
        rack.setReturn(-Double(mix + index), unit: unit, mix: mix)
    }
}
for (index, unit) in units.enumerated() {
    for channel in 1...32 {
        precondition(rack.send(unit, channel: channel) == -Double(channel + index))
    }
    for mix in mixes {
        precondition(rack.returnLevel(unit, mix: mix) == -Double(mix + index))
    }
}

let beforeMute = rack
rack.setMuted(true, unit: .hall)
precondition(rack.muted(.hall) && !rack.muted(.delay))
precondition(rack.send(.hall, channel: 1) == -1)
precondition(rack.returnLevel(.hall, mix: 9) == -9)
rack.setMuted(false, unit: .hall)
precondition(rack == beforeMute, "Muting must preserve the return and send settings")

for db in [-Double.infinity, -60, -0.5, 0, 10] {
    rack.setSend(db, unit: .delay, channel: 32)
    rack.setReturn(db, unit: .chorus, mix: 5)
    precondition(rack.send(.delay, channel: 32) == db)
    precondition(rack.returnLevel(.chorus, mix: 5) == db)
}

for unit in units {
    for value in [unit.range.lowerBound, unit.range.upperBound] {
        rack.setControl(value, unit: unit)
        precondition(rack.control(unit) == value)
    }
}
precondition(rack.control(.hall) == 10 && rack.control(.delay) == 1200)
precondition(rack.control(.plate) == 5 && rack.control(.chorus) == 100)

let beforeInvalid = rack
for channel in [-1, 0, 33] {
    rack.setSend(-2, unit: .plate, channel: channel)
    precondition(rack.send(.plate, channel: channel) == -.infinity)
}
for mix in [-1, 6, 8, 10, 11] {
    rack.setReturn(-2, unit: .plate, mix: mix)
    precondition(rack.returnLevel(.plate, mix: mix) == -.infinity)
}
for db in [-60.5, 10.5, .infinity, .nan] as [Double] {
    rack.setSend(db, unit: .hall, channel: 4)
    rack.setReturn(db, unit: .plate, mix: 0)
}
for unit in units {
    for value in [unit.range.lowerBound - 1, unit.range.upperBound + 1, .infinity, -.infinity, .nan] {
        rack.setControl(value, unit: unit)
    }
}
precondition(rack == beforeInvalid)
precondition(fresh == RehearsalFX() && rack != fresh)
print("PASS · FX sends, return isolation, global return mutes and parameter bounds")

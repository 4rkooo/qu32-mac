import Foundation
import QuLink

var checks = 0
func check(_ condition: Bool, _ description: String, line: Int = #line) {
    checks += 1
    if !condition { print("FAIL line \(line): \(description)"); exit(1) }
}

// Independent Qu v1.9 fixtures. Input 4, Mix 2, MIDI channel 4 by default.
func nrpn(_ address: UInt8, _ kind: UInt8, _ data: UInt8, _ index: UInt8, _ cc: UInt8 = 0xb3) -> [UInt8] {
    [cc, 99, address, cc, 98, kind, cc, 6, data, cc, 38, index]
}

func fixture(input: Int = 4, mix: Int = 2, midi: UInt8 = 3, send: UInt8 = 63,
             omit: String = "") -> [UInt8] {
    let header: [UInt8] = [240, 0, 0, 26, 80, 17, 1, 0, midi]
    let address = UInt8(31 + input), master = UInt8(95 + mix)
    let cc = 0xb0 + midi, note = 0x90 + midi, index = UInt8(mix - 1)
    var bytes = header + [17, 3, 1, 99, 247]
    func add(_ key: String, _ data: [UInt8]) {
        if key != omit { bytes += data }
    }
    add("input", [note, address, 63])
    add("mix", [note, master, 63])
    add("source", nrpn(address, 0x12, 0, 0, cc) + nrpn(address, 0x57, 0, 0, cc))
    add("assigned", nrpn(address, 0x55, 1, index, cc))
    add("pre", nrpn(address, 0x50, 1, index, cc))
    add("input LR", nrpn(address, 0x17, 98, 7, cc))
    add("main", nrpn(0x67, 0x17, 79, 7, cc))
    add("master", nrpn(master, 0x17, 79, 7, cc))
    for slot: UInt8 in 0...3 {
        add("DCA", nrpn(address, 0x40, slot, 7, cc))
        add("group", nrpn(address, 0x5c, slot, 7, cc))
    }
    for i: UInt8 in 0...6 {
        add(i == index ? "send" : "other", nrpn(address, 0x20, i == index ? send : 79, i, cc))
    }
    add("sync", header + [20, 247])
    return bytes
}

let request = SendRequest(id: "test", input: 4, mix: 2, step: 1, isolated: true)
let echo = nrpn(0x23, 0x20, 64, 1)
let initial = fixture()
let bench = IsolatedSend(initial)
let before = bench.snapshot
check(bench.plan(request), "eligible")
check(!bench.plan(request), "no duplicate while planned")
check(bench.execute(id: "other") == nil, "wrong request ID")
check(bench.execute(id: "test") == echo, "one indexed NRPN on reported channel")
check(bench.snapshot == before, "no optimistic state update")
check(bench.execute(id: "test") == nil, "no retry in flight")
bench.receive(Array(echo.prefix(8)))
check(bench.state == .waiting, "partial echo cannot verify")
bench.receive(Array(echo.dropFirst(8)))
check(bench.state == .verified, "exact echo")
check(bench.snapshot.paths[4]?.sendCodes[2] == 64, "raw target")
check(bench.snapshot.sends[2]?[4] == -9.6875, "estimated level")
check(before.rawFaders == bench.snapshot.rawFaders && before.masters == bench.snapshot.masters, "LR and masters unchanged")
for mix in [1, 3, 4, 5, 7, 9] {
    check(before.sends[mix] == bench.snapshot.sends[mix], "unchanged Mix \(mix)")
}
check(!bench.plan(request) && bench.execute(id: "test") == nil, "no replay after success")
check(!bench.plan(SendRequest(id: "next", input: 4, mix: 2, step: 1, isolated: true)), "one step per rehearsal")

for (input, mix, midi) in [(1, 1, UInt8(0)), (32, 4, UInt8(15)), (16, 3, UInt8(6))] {
    let desk = IsolatedSend(fixture(input: input, mix: mix, midi: midi, send: 79))
    let other = SendRequest(id: "down", input: input, mix: mix, step: -1, isolated: true)
    let answer = nrpn(UInt8(31 + input), 0x20, 78, UInt8(mix - 1), 0xb0 + midi)
    check(desk.plan(other) && desk.execute(id: "down") == answer, "input \(input), mix \(mix), MIDI \(midi + 1)")
    desk.receive(answer)
    check(desk.state == .verified, "down one step")
}

for omitted in ["sync", "input", "mix", "assigned", "pre", "source", "DCA", "group", "input LR", "main", "master", "send", "other"] {
    check(!IsolatedSend(fixture(omit: omitted)).plan(request), "missing \(omitted)")
}
for send: UInt8 in [0, 5, 12, 62, 127] {
    check(!IsolatedSend(fixture(send: send)).plan(request), "unknown, off, large step or overflow \(send)")
}
let edits: [[UInt8]] = [
    [0x93, 0x23, 127], [0x93, 0x61, 127], [0xc3, 2],
    nrpn(0x23, 0x50, 0, 1), nrpn(0x23, 0x55, 0, 1), nrpn(0x23, 0x12, 1, 0),
    nrpn(0x23, 0x40, 64, 7), nrpn(0x23, 0x5c, 65, 7)
]
for edit in edits {
    check(!IsolatedSend(initial + edit).plan(request), "muted, recalled, post, unassigned, USB or grouped")
}
for (input, mix, step, isolated) in [(0,2,1,true), (33,2,1,true), (4,0,1,true), (4,5,1,true),
                                     (4,2,0,true), (4,2,2,true), (4,2,-2,true), (4,2,1,false)] {
    check(!IsolatedSend(initial).plan(SendRequest(id: "bad", input: input, mix: mix, step: step, isolated: isolated)), "invalid request")
}

let changed = IsolatedSend(initial)
check(changed.plan(request), "plan before conflict")
changed.receive(echo + nrpn(0x23, 0x20, 63, 1))
check(changed.snapshot == before && changed.execute(id: "test") == nil, "even reverted changes invalidate plans")
check(!changed.plan(request), "invalidated ID stays consumed")
let oldFixture = IsolatedSend(initial)
oldFixture.advance(milliseconds: 1000)
check(!oldFixture.plan(request), "expired baseline")
let stale = IsolatedSend(initial)
check(stale.plan(request), "plan before timeout")
stale.advance(milliseconds: 1000)
check(stale.execute(id: "test") == nil, "expired plan")
let extra = IsolatedSend(initial)
check(extra.plan(request) && extra.execute(id: "test") != nil, "plan before extra edit")
extra.receive(echo + nrpn(0x61, 0x17, 77, 7))
check(extra.state == .uncertain, "no verification if the same batch contains another edit")
let lost = IsolatedSend(initial)
check(lost.plan(request) && lost.execute(id: "test") != nil, "start timeout case")
lost.advance(milliseconds: 1000)
lost.receive(echo)
check(lost.state == .uncertain && lost.execute(id: "test") == nil, "late echo cannot clear uncertainty")

for conflict in [nrpn(0x23, 0x17, 77, 7), nrpn(0x67, 0x17, 77, 7), nrpn(0x61, 0x17, 77, 7),
                 nrpn(0x23, 0x20, 65, 1), nrpn(0x23, 0x20, 65, 0), nrpn(0x24, 0x20, 64, 1),
                 nrpn(0x23, 0x20, 64, 1, 0xb4), [0xc3, 1]] {
    let desk = IsolatedSend(initial)
    check(desk.plan(request) && desk.execute(id: "test") != nil, "start conflict case")
    desk.receive(conflict + echo)
    check(desk.state == .uncertain && !desk.plan(request), "bad echo or collateral change")
}
print("Synthetic isolated send · \(checks) checks passed")

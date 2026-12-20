import Foundation
import QuLink

// Synthetic byte fixtures. No desk is required or contacted by these tests.
var checks = 0
var failures = 0
func check(_ value: Bool, _ label: String, line: Int = #line) {
    checks += 1
    if !value {
        failures += 1
        print("FAIL line \(line): \(label)")
    }
}

let prefix: [UInt8] = [0xf0, 0x00, 0x00, 0x1a, 0x50, 0x11, 1, 0]
func frame(_ body: [UInt8], channel: UInt8 = 3) -> [UInt8] {
    prefix + [channel] + body + [0xf7]
}

let identity = frame([0x11, 3, 1, 99])
let endSync = frame([0x14])
func level(_ channel: UInt8, _ value: UInt8, parameter: UInt8 = 0x17, index: UInt8 = 7) -> [UInt8] {
    [0xb3, 0x63, channel, 0xb3, 0x62, parameter, 0xb3, 0x06, value, 0xb3, 0x26, index]
}

check(QuStream.stateRequest == frame([0x10, 0], channel: 0x7f), "all-call, never identify as Qu-Pad")
check(QuStream.activeSense == [0xfe], "active sensing")
var stream = QuStream()
check(stream.receive(endSync + level(0x20, 98)).isEmpty, "no requests without identity")
check(stream.snapshot.faders.isEmpty && !stream.snapshot.isSynced, "no desk until Qu-32 confirmed")
var wrongDesk = QuStream()
let replies = wrongDesk.receive(frame([0x11, 2, 1, 99]) + identity + endSync)
check(wrongDesk.snapshot.error != nil && !wrongDesk.snapshot.isSynced && replies.isEmpty, "reject other models")
var fragmented = identity
fragmented.insert(0xfe, at: 7)
for byte in fragmented { _ = stream.receive([byte]) }
check(stream.snapshot.midiChannel == 4 && stream.snapshot.firmware == "1.99", "fragmented identity and display channel")
check(stream.receive(frame([0x14], channel: 4)).isEmpty && !stream.snapshot.isSynced, "MIDI N+1 is reserved for DAW")
_ = stream.receive(level(0x20, 0x62) + level(0x3f, 0x3f))
let queries = stream.receive(endSync)
check(stream.snapshot.isSynced && stream.snapshot.error == nil, "complete sync only after End Sync")
check(queries.contains(frame([1, 0x20])) && queries.contains(frame([1, 0x3f])), "request names across both banks")
check(queries.contains(frame([0x12, 1])), "subscribe to meters")
let nameReads = (0x20...0x3f).map { frame([1, UInt8($0)]) }
let mixReads = (0x60...0x67).map { frame([1, UInt8($0)]) }
let allowed = nameReads + mixReads + [frame([0x12, 1])]
check(queries.count == allowed.count && Set(queries) == Set(allowed), "allowlist covers every outgoing frame")
check(stream.receive(endSync).isEmpty, "do not resend queries on repeated End Sync")
check(stream.snapshot.faders == [1: 0, 32: -10], "input fader anchors")
_ = stream.receive(frame([2, 0x23] + Array("Main K  ".utf8)) + frame([2, 0x61] + Array("Drums".utf8)))
check(stream.snapshot.names == [4:"Main K"] && stream.snapshot.masterNames[2] == "Drums", "ASCII labels")
_ = stream.receive([0x93, 0x23, 0x40, 0x23, 0, 0x94, 0x23, 0x3f])
check(stream.snapshot.mutes == [4: true], "mute on, ignore note off and DAW data")
_ = stream.receive([0x93, 0x23, 0x3f, 0x61, 0x7f, 0x83, 0x23, 0x7f])
check(stream.snapshot.mutes[4] == false && stream.snapshot.masterMutes[2] == true, "input unmute and master mute")
_ = stream.receive([0xb3, 99, 0x21, 98, 0x17, 6, 0xfe, 0x7f, 38, 7])
check(stream.snapshot.faders[2] == 10, "running status, interleaved active sense")
_ = stream.receive(level(0x62, 0) + level(0x67, 0x4f))
check(stream.snapshot.masters == [3: -.infinity, 0: -5], "mix and main masters")
_ = stream.receive(level(0x23, 0x3f, parameter: 0x20, index: 1) + level(0x23, 0x62, parameter: 0x20, index: 6))
check(stream.snapshot.sends[2]?[4] == -10 && stream.snapshot.sends[9]?[4] == 0, "mono and stereo sends")
let before = stream.snapshot
_ = stream.receive([0xb3, 99, 0x21, 98, 0x17, 38, 7] + level(0x23, 0x62, parameter: 0x20, index: 16))
check(stream.snapshot == before, "ignore malformed NRPN and FX send without corrupting input")
_ = stream.receive(level(0x20, 0x72))
check(stream.snapshot.faders[1] == 5 && stream.snapshot.rawFaders[1] == 114, "track physical edits")
let recalled = stream.receive([0xc3, 1])
check(!stream.snapshot.isSynced && stream.snapshot.names.isEmpty && recalled == [QuStream.stateRequest], "invalidate on recall")
print("QuLink: \(checks - failures)/\(checks) checks passed")
if failures > 0 { exit(1) }

import Foundation
@_spi(Testing) import QuLink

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
// Qu-32 layout (protocol pp. 11–12). The non-contiguous last eight
// inputs and several seven-byte group boundaries catch indexing mistakes.
var words = [Int](repeating: 0, count: 754)
words[0] = 0x7c80 // Official -3.5 dB example
words[2] = 0x8160
words[8] = 0x7f00
words[230] = 0x8000
words[240] = 0x8100 // ST1 L, must not be used for 25
words[320] = 0x6c00
words[390] = 0x6c80
words[405] = 0x7f40 // Mix 1
words[445] = 0x7e00 // Mix 5 L
words[455] = 0x7f00 // Mix 5 R
words[515] = 0x7900 // LR R

func pack(_ words: [Int]) -> [UInt8] {
    let bytes = words.flatMap { [UInt8($0 >> 8), UInt8($0 & 255)] }
    var packed: [UInt8] = []
    for start in stride(from: 0, to: bytes.count, by: 7) {
        let block = bytes[start..<min(start + 7, bytes.count)]
        var highBits: UInt8 = 0
        for (i, b) in block.enumerated() where b >= 128 { highBits |= 64 >> i }
        packed.append(highBits)
        packed.append(contentsOf: block.map { $0 & 0x7f })
    }
    return packed
}

let packed = pack(words)
let meterReport = frame([0x13] + packed)
var meterStream = QuStream()
meterStream.receive(identity + endSync)
meterStream.receive(Array(meterReport.prefix(800)))
check(meterStream.snapshot.meters.isEmpty, "no partial meter report")
meterStream.receive([0xfe] + Array(meterReport.dropFirst(800)))
let reading = meterStream.snapshot
check(reading.meters[1] == -3.5 && reading.meters[24] == 0, "Q7.8 dB and zero offset")
check(reading.meters.count == 32 && reading.meters[25] == -20 && reading.meters[32] == -19.5, "Qu-32 meter bank offsets")
check(reading.postCompressorMeters[1] == 1.375 && reading.gainReductionMeters[1] == -1, "compressor taps")
check(reading.masterMeters[1] == -0.75 && reading.masterMeters[5] == -1 && reading.masterMeters[0] == -7, "mono and stereo mix peaks")
meterStream.receive(frame([0x13, 0x20, 0x7c, 0]))
check(meterStream.snapshot.meters.isEmpty && meterStream.snapshot.masterMeters.isEmpty, "discard truncated meter frames")
meterStream.receive(frame([2, 0x23] + [UInt8](repeating: 65, count: 10_000)) + level(0x23, 0x62))
check(meterStream.snapshot.names.isEmpty && meterStream.snapshot.faders[4] == 0, "recover from an overlong SysEx message")
// Simulate a lost path without opening a socket. A stalled connection may
// leave .ready without ever delivering a read error.
func timedOut(_ synced: Bool, ready: Bool, elapsed: Double, idle: Double) -> Bool {
    QuLinkClient.timeoutError(synced: synced, ready: ready, elapsed: elapsed, idle: idle) != nil
}
check(!timedOut(false, ready: false, elapsed: 6, idle: 6), "allow initial connection time")
check(timedOut(false, ready: false, elapsed: 11, idle: 11), "initial connection expires")
check(timedOut(false, ready: true, elapsed: 11, idle: 0), "busy but incomplete sync expires")
check(timedOut(true, ready: true, elapsed: 20, idle: 4.1), "silent peer expires")
check(timedOut(true, ready: false, elapsed: 20, idle: 4.1), "stalled path expires even outside ready state")
check(!timedOut(true, ready: true, elapsed: 20, idle: 0.3), "responsive desk stays connected")

// Source and route observations are independent. An unreported switch isn't "off".
var patch = QuStream()
patch.receive(identity)
func report(_ id: UInt8, _ value: UInt8, _ index: UInt8 = 0, input: UInt8 = 0x23) {
    for byte in level(input, value, parameter:id, index:index) { patch.receive([byte]) }
}
report(0x57, 1)
report(0x5d, 27)
check(patch.snapshot.paths[4]?.source == nil, "cannot infer input source without USB selector")
report(0x12, 0)
check(patch.snapshot.paths[4]?.source == "dSNAKE 28", "remote patch is one based for display")
report(0x12,1)
check(patch.snapshot.paths[4]?.source == "USB", "USB return overrides preamp source")
report(0x12,0); report(0x57,0)
check(patch.snapshot.paths[4]?.source == "Local", "local mic source")
report(0x18,1,7); report(0x55,1,1); report(0x50,0,1); report(0x50,1,6)
let path = patch.snapshot.paths[4]!
check(path.assigned == [0:true, 2:true] && path.preFader == [2:false, 9:true], "LR, mono and stereo destinations")
check(path.preFader[1] == nil && path.assigned[9] == nil, "missing data remains unknown")
report(0x40,0x41,7); report(0x40,0x03,7); report(0x5c,0x40,7)
check(patch.snapshot.paths[4]?.dca == [2:true,4:false] && patch.snapshot.paths[4]?.muteGroups == [1:true], "group assignment flags")
report(0x68,1); report(0x46,0); report(0x11,1); report(0x14,0); report(0x69,1,7)
let unit = patch.snapshot.paths[4]!
check(unit.compressor == true && unit.gate == false && unit.peq == true && unit.hpf == false && unit.localPhantom == true, "enabled vs bypassed")
report(0x16,37,7); report(0x16,74,5)
check(patch.snapshot.paths[4]?.pan == [0:37,7:74], "LR vs stereo pan")
report(0x20,0x3f,1)
check(patch.snapshot.paths[4]?.sendCodes[2] == 0x3f, "raw send retained for verification")
let unchanged = patch.snapshot
report(0x46,3); report(0x55,2,6); report(0x50,1,7); report(0x40,0x44,7); report(0x16,75,5)
check(patch.snapshot == unchanged, "invalid values or indices don't overwrite known observations")
patch.receive(endSync)
patch.receive([0xc3, 1])
check(patch.snapshot.paths.isEmpty, "scene change expires the patch")
var legacy = QuStream()
legacy.receive(frame([0x11, 3, 1, 82]) + endSync)
check(legacy.snapshot.status.contains("firmware"), "flag unverified legacy protocol")
check(!stream.snapshot.status.contains("firmware"), "do not alarm on 1.99")
print("QuLink: \(checks - failures)/\(checks) checks passed")
if failures > 0 { exit(1) }

// Invalid hosts never trigger network access, including from the app's connection field.
let client = QuLinkClient()
var last = QuSnapshot()
client.onSnapshot = { last = $0 }
client.start(host: "not a mixer IP")
precondition(last.error != nil && !last.isConnecting)
client.stop()
precondition(last == QuSnapshot())
for host in ["0.0.0.0", "255.255.255.255", "239.4.6.1", "127.0.0.1", "8.8.8.8"] {
    client.start(host: host)
    precondition(last.error != nil)
}
print("Address and disconnect checks passed")

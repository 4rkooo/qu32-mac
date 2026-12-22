import Foundation
import MixCore

// Standalone so the checks also run with just Apple Command Line Tools.
var failures = 0
var checks = 0
func check(_ condition: Bool, _ message: String, line: Int = #line) {
    checks += 1
    guard !condition else { return }
    failures += 1
    print("FAIL at line \(line): \(message)")
}

let mixes = [0, 1, 2, 3, 4, 5, 7, 9]
func snapshot(_ desk: DemoMixer) -> [Double] {
    mixes.flatMap { mix in
        (0...32).flatMap { channel -> [Double] in
            [desk.level(channel, mix: mix), desk.muted(channel, mix: mix) ? 1 : 0]
        }
    }
}

do {
    let desk = DemoMixer()
    let original = snapshot(desk)
    for phrase in ["Lower Main Keys input gain by 5 dB", "Turn down the keys gain 5db", "Lower gain on channel 4 by 5 dB"] {
        let guidance = desk.command(phrase)
        check(desk.lastChannel == 4 && guidance.contains("25") && guidance.contains("manual"),
              "Named input gets manual guidance in one step for \(phrase)")
    }
    check(desk.command("Lower gain on channel 4 by 2 dB").contains("28"), "Guidance uses the requested amount.")
    _ = desk.command("Set keys to -8.001 dB")
    check(snapshot(desk) == original, "Manual guidance and sub-display increments move nothing.")
}

do {
    let desk = DemoMixer()
    check(desk.name(4) == "Main Keys", "The example keys are channel 4.")
    check(Set((1...32).map(desk.name)).count == 32, "All inputs have unique names.")
    check(desk.level(4, mix: 2) == -10, "Main Keys starts at −10 dB in Mix 2.")
    let room = desk.level(32, mix: 0)
    desk.setLevel(-21.5, channel: 32, mix: 9)
    check(desk.level(32, mix: 9) == -21.5 && desk.level(32, mix: 0) == room, "Sends are independent of room.")
    desk.setLevel(-10, channel: 0, mix: 3)
    check(desk.level(0, mix: 3) == -10 && desk.level(0, mix: 0) != -10, "Separate master levels.")
    desk.setMute(true, channel: 16)
    check(desk.muted(16, mix: 2), "Input mutes affect all sends.")
    desk.setMute(true, channel: 0, mix: 4)
    check(desk.muted(0, mix: 4) && !desk.muted(0, mix: 1), "Master mutes affect only the selected mix.")
    let before = snapshot(desk)
    for value in [Double.nan, .infinity, 20, -99] {
        desk.setLevel(value, channel: 32, mix: 9)
    }
    desk.setLevel(5, channel: 42, mix: 0)
    desk.setLevel(5, channel: 1, mix: 99)
    check(snapshot(desk) == before, "Ignore corrupt values and unknown controls.")
}

do {
    let desk = DemoMixer()
    let before = snapshot(desk)
    let reply = desk.command("Give the drummer a little more Main Keys.")
    check(reply.contains("Main Keys") && reply.contains("−9.5"), "Reply includes measured simulated value.")
    check(desk.lastChannel == 4 && desk.lastMix == 2, "Focus follows the exact send.")
    let expected = DemoMixer()
    expected.setLevel(-9.5, channel: 4, mix: 2)
    check(snapshot(desk) == snapshot(expected), "Only the drummer send moved.")
    _ = desk.command("A bit more.")
    check(desk.level(4, mix: 2) == -9, "Short follow-up reuses the same send.")
    _ = desk.command("Undo that.")
    check(snapshot(desk) == snapshot(expected), "Undo rolls back only the latest adjustment.")
    _ = desk.undo()
    check(snapshot(desk) == before, "Undo returns to the initial state.")
}

for phrase in [
    "More keys in the drummer’s monitor",
    "The drummer needs more keys",
    "A little more Main Keys in the drummer's ears",
    "Turn up Main Keys in bus 2 by 0.5 dB",
    "Raise channel 4 in Mix 2",
    "Can you give the drummer a little more of the main keys without changing the room?"
] {
    let desk = DemoMixer()
    _ = desk.command(phrase)
    check(desk.level(4, mix: 2) == -9.5, "Natural language: \(phrase)")
}

for phrase in [
    "Turn it down", "a little more", "more guitar in my ears", "turn down the monitor",
    "more keys in mix 99", "turn channel 42 down", "raise bass and keys",
    "mute the room", "mute master", "mute everything", "unmute all channels",
    "mute keys in the room only", "What would happen if I muted the band?",
    "don't mute the lead", "never turn down Main Keys", "don't turn the keys down",
    "Turn up keys or bass", "Test the command: raise Main Keys",
    "Tell me how to mute Guitar", "How can I turn up Main Keys?", "Stop. Raise Main Keys.",
    "more keys in mix 9 and mix 2", "raise Main Keys 50 dB", "turn down guitar 0 dB",
    "Turn up Main Keys by -1 dB", "Turn the keys down to -20 dB", "raise Main Keys 2.2 dB",
    "Raise the keys by fifteen", "raise keys by 1 dB then lower them",
    "recall scene 3", "turn on phantom power", "shut down", "repatch the guitar",
    "Lower the keys gain 5 dB", "set channel 1 trim to 0", "The main keys are too loud, adjust the compressor"
] {
    let desk = DemoMixer()
    let before = snapshot(desk)
    let reply = desk.command(phrase)
    check(snapshot(desk) == before && !reply.isEmpty, "Refuse or clarify: \(phrase)")
}

do {
    let desk = DemoMixer()
    let id = UUID()
    _ = desk.command("More keys in Mix 2", requestID: id)
    _ = desk.command("More keys in Mix 2", requestID: id)
    check(desk.level(4, mix: 2) == -9.5, "Retrying an identified request moves exactly once.")
    desk.setLevel(-8, channel: 4, mix: 2)
    desk.setLevel(-9.5, channel: 4, mix: 2)
    check(desk.undo().contains("manual") && desk.level(4, mix: 2) == -9.5, "Manual edit and return invalidates an old undo.")
    _ = desk.command("A little more")
    check(desk.level(4, mix: 2) == -9.5, "No follow-up after manual change.")
}

do {
    let desk = DemoMixer()
    let room = desk.level(4, mix: 0)
    _ = desk.command("The main keys are too loud.")
    check(desk.level(4, mix: 0) == room - 0.5, "Default complaints to the room.")
    _ = desk.command("Turn down the keys on the stream.")
    check(desk.level(4, mix: 9) == -17.5, "Keep the stream independent.")
    desk.stop()
    let afterStop = snapshot(desk)
    _ = desk.command("a little less")
    check(snapshot(desk) == afterStop, "Stop clears follow-up context without muting.")
    desk.setLevel(-.infinity, channel: 4, mix: 2)
    _ = desk.command("more piano in mix 2")
    check(desk.level(4, mix: 2) == -.infinity, "Do not raise an off send.")
    _ = desk.command("Set Main Keys to -9 dB")
    check(desk.level(4, mix: 0) == -9, "Handle an explicit bounded absolute target.")
    _ = desk.command("Set Main Keys to -35 dB")
    check(desk.level(4, mix: 0) == -9, "Do not partially apply an excessive absolute move.")
    _ = desk.command("raise Mix 2 master by 1.5 dB")
    check(desk.level(0, mix: 2) == 0, "A master is limited to 1 dB per request.")
    _ = desk.command("raise Mix 2 master by 1 dB")
    check(desk.level(0, mix: 2) == 1, "An explicit master target is accepted.")
}

do {
    let desk = DemoMixer()
    let before = snapshot(desk)
    check(desk.command("I can't hear the pastor").contains("muted"), "Explain an observed mute without changing it.")
    check(snapshot(desk) == before, "A troubleshooting question does not unmute a microphone.")
    _ = desk.command("Unmute Pastor")
    check(!desk.muted(8), "An explicit single-channel unmute works.")
    _ = desk.undo()
    check(desk.muted(8), "Undo restores the original mute.")
    _ = desk.command("mute the band")
    check((1...5).allSatisfy { desk.muted($0) } && !desk.muted(6), "DCA targets only its verified members.")
    _ = desk.command("Unmute Bass")
    check(desk.muted(3), "Unmuting one member cannot unmute a muted DCA.")
    desk.setMute(true, channel: 1)
    _ = desk.command("Unmute Band")
    check(desk.muted(1) && !desk.muted(3), "DCA mute preserves an independent input mute.")
    _ = desk.command("Mute Guitar")
    desk.setMute(false, channel: 5)
    desk.setMute(true, channel: 5)
    _ = desk.undo()
    check(desk.muted(5), "A manual mute wins even if its value returned to the previous state.")
}

do {
    let desk = DemoMixer()
    let before = snapshot(desk)
    check(desk.command("Turn down gain 5 dB").contains("Which input"), "A gain request needs a named channel.")
    let reply = desk.command("Main Keys")
    check(reply.contains("manual") && reply.contains("25") && desk.lastChannel == 4, "An answer completes guidance only.")
    check(snapshot(desk) == before, "Never substitute a fader for protected input gain.")
    _ = desk.command("More keys in Mix 2")
    _ = desk.command("Turn down gain 5 dB")
    _ = desk.command("a little more")
    check(desk.level(4, mix: 2) == -9.5, "Never reuse a previous send to resolve a gain request.")
}

do {
    let desk = DemoMixer()
    for _ in 0..<3 { _ = desk.command("Raise keys by 2 dB") }
    check(desk.level(4, mix: 0) == -4, "Limit repeated assistant movement to 4 dB per input.")
    _ = desk.command("Raise room master")
    check(desk.level(0, mix: 0) == 0, "A master cannot bypass a member's cumulative movement limit.")
    for _ in 0..<3 { _ = desk.command("raise Mix 3 master by 1 dB") }
    check(desk.level(0, mix: 3) == 2, "Limit master movement to 2 dB.")
    _ = desk.command("raise the keys in mix 3 by 2 dB")
    _ = desk.command("raise the keys in mix 3 by 1 dB")
    check(desk.level(4, mix: 3) == -9, "Account for master and input moves together.")
}

// Speech produces a mix of digits and small English cardinals. A number must
// still be attached to its channel, mix or unit in the supported grammar.
do {
    let desk = DemoMixer()
    _ = desk.command("Turn up channel four in mix two")
    check(desk.level(4, mix: 2) == -9.5, "Spoken channel and mix numbers.")
    _ = desk.command("Raise input thirty-two in bus seven by one decibel")
    check(desk.lastChannel == 32 && desk.lastMix == 7, "Spoken two-word input and stereo mix.")
    check(desk.command("Turn down gain five decibels").contains("Which input"), "Spoken gain needs an input.")
    check(desk.command("Channel four").contains("25"), "Spoken gain reply stays manual.")
    _ = desk.command("Turn down gain 5 decibels")
    check(desk.command("Channel four").contains("25"), "Numeric gain and spoken unit.")
    _ = desk.command("Raise channel four in mix two by half a decibel")
    check(desk.level(4, mix: 2) == -9.0, "Half a decibel can be spoken.")
    _ = desk.command("Lower channel four in mix two by zero point five decibels")
    check(desk.level(4, mix: 2) == -9.5, "A spoken decimal can reverse a level step.")
    let before = snapshot(desk)
    for text in ["Turn up channel zero", "Lower input thirty three", "Mute channel forty",
                 "More keys in bus six", "Raise channel four or five", "Raise bass by three decibels",
                 "Turn up channel nine in mix two and three", "Turn down channel four in mix too"] {
        _ = desk.command(text)
        check(snapshot(desk) == before, "No guess for ambiguous or unsupported number: \(text)")
    }
}

func testProfiles() throws {
    let inputs = [4: "Main Keys", 11: "Choir"]
    let mixes = [2: "Drummer", 9: "Stream"]
    var profile = ChurchProfile()
    profile.name = "Example Church"
    profile.inputs[4] = ProfileEntry(nickname: "Grand Piano", observedName: "Main Keys", usbTrack: 12, note: "Direct")
    profile.mixes[2] = ProfileEntry(nickname: "Stage Left", observedName: "Drummer")
    let bytes = try profile.encoded()
    let received = try ChurchProfile.decode(bytes)
    check(profile == received, "A profile round-trips between independent machines.")
    check(try received.encoded() == bytes, "Profile exports are deterministic.")
    let json = String(decoding: bytes, as: UTF8.self)
    check(!json.contains("fader") && !json.contains("recording") && !json.contains("UID"), "No live values or per-Mac device metadata.")
    check(received.mismatches(inputNames: inputs, mixNames: mixes).isEmpty, "Layout verified.")
    check(received.mismatches(inputNames: [:], mixNames: [2: "Vocal"]).count == 2, "Missing or changed labels invalidate references.")
    check(received.inputs[4]?.matches(" Main Keys ") == true && received.inputs[4]?.matches(nil) == false, "Match labels only with current evidence.")

    func issue(_ text: String, desk: DemoMixer) throws -> String {
        desk.command(try received.resolve(text, inputNames: inputs, mixNames: mixes))
    }
    for text in ["More grand piano in the drummer’s ears", "More Grand Piano in Stage Left", "Turn up the GRAND PIANO in the stage left",
                 "More grand piano in mix two", "Give the drummer a little more Grand Piano",
                 "Raise Grand Piano in Stage Left by 0.5 dB"] {
        let desk = DemoMixer(), desired = DemoMixer()
        desired.setLevel(-9.5, channel: 4, mix: 2)
        _ = try issue(text, desk: desk)
        check(snapshot(desk) == snapshot(desired), "Resolve nicknames without touching the room: \(text)")
    }
    let desk = DemoMixer()
    _ = try issue("Mute Grand Piano", desk: desk)
    check(desk.muted(4), "Named channel mute.")
    _ = try issue("Undo", desk: desk)
    check(!desk.muted(4), "Undo works with a profile.")
    _ = try issue("Turn down gain five decibels", desk: desk)
    check(try issue("Grand Piano", desk: desk).contains("25"), "A nickname answers a gain question without changing levels.")
    _ = try issue("Grand Piano is too loud", desk: desk)
    check(desk.level(4, mix: 0) == -8.5, "Alias in natural language volume complaint.")
    _ = try issue("Set Grand Piano to -8 dB", desk: desk)
    check(desk.level(4, mix: 0) == -8, "Named absolute target preserves explicit dB value.")
    _ = try issue("Give Stage Left a little more Grand Piano", desk: desk)
    check(desk.level(4, mix: 2) == -9.5, "A named feed may lead the request.")
    _ = try issue("Stage Left needs less Grand Piano", desk: desk)
    check(desk.level(4, mix: 2) == -10, "A named feed supports 'needs' phrasing.")
    _ = try issue("Raise Stage Left master", desk: desk)
    check(desk.level(0, mix: 2) == 0.5, "Master level requires an explicit master target.")
    let before = snapshot(desk)
    for text in ["Don't raise Grand Piano", "Mute Grand Piano and lead", "Raise Grand Piano or guitar",
                 "Do not unmute Grand Piano", "Give the drummer more Grand Piano then mute bass",
                 "Lower Grand Piano in Stage Left and room", "More Grand Piano in Stage Left only if muted",
                 "More Grand Piano player", "I want to know how to raise Grand Piano", "Mute Stage Left",
                 "Give Stage Left more Grand Piano in the room", "Stage Left needs more Grand Piano in the stream",
                 "Turn down Grand Piano gain by 5 dB", "Set Grand Piano trim to -1 dB"] {
        _ = try? issue(text, desk: desk)
        check(snapshot(desk) == before, "Reject partial or unsafe requests using aliases: \(text)")
    }
    check((try? received.resolve("Mute Grand Piano", inputNames: [:], mixNames: mixes)) == nil, "Unknown input blocks nickname.")
    check((try? received.resolve("More Grand Piano in Stage Left", inputNames: inputs, mixNames: [2: "Subs"])) == nil, "Stale destination blocks send.")
    let collision = [4: "Main Keys", 11: "Grand Piano"]
    check((try? received.resolve("Mute Grand Piano", inputNames: collision, mixNames: mixes)) == nil, "Another desk strip already has this name.")
    check(received.mismatches(inputNames: collision, mixNames: mixes).count == 1, "Show conflicts before an ambiguous command.")
    check((try? received.resolve("Stop", inputNames: [:], mixNames: [:])) != nil, "Stop stays available with a stale mapping.")

    func reject(_ description: String, _ change: (inout ChurchProfile) -> Void) {
        var invalid = profile
        change(&invalid)
        check((try? invalid.validate()) == nil && (try? invalid.encoded()) == nil, description)
    }
    reject("Duplicate across inputs and mixes") { $0.inputs[4]?.nickname = "  stage   LEFT  " }
    reject("Input number is outside the Qu-32") { $0.inputs[33] = ProfileEntry(nickname: "Aux", observedName: "Aux") }
    reject("No invented mix numbers") { $0.mixes[6] = ProfileEntry(nickname: "Aux", observedName: "Aux") }
    reject("A USB track is one-based") { $0.inputs[4]?.usbTrack = 0 }
    reject("A USB track cannot exceed 32") { $0.inputs[4]?.usbTrack = 33 }
    reject("A USB track cannot name two sources") { $0.mixes[2]?.usbTrack = 12 }
    reject("Observe a real label before mapping") { $0.inputs[4]?.observedName = " " }
    reject("No empty aliases") { $0.inputs[4]?.nickname = "" }
    reject("Keep alias size bounded") { $0.inputs[4]?.nickname = String(repeating: "a", count: 33) }
    reject("Keep note size bounded") { $0.inputs[4]?.note = String(repeating: "x", count: 161) }
    reject("No control characters") { $0.name = "Name\nChannel" }
    for name in ["band", "room", "pastor", "lead singer", "channel six", "channel 99", "bus 1", "Mix 9",
                 "Stop", "mute bass", "bass and keys", "keys in mix two", "never guitar", "gain", "phantom power", "go back", "that's enough",
                 "leave it", "put it back", "ch99", "dont-mute-bass"] {
        reject("Reject built-in conflicts and command fragments: \(name)") { $0.inputs[4]?.nickname = name }
    }
    check((try? ChurchProfile.decode(Data(repeating: 32, count: ChurchProfile.maxBytes+1))) == nil, "Bound file size.")
    check((try? ChurchProfile.decode(Data("{}".utf8))) == nil, "Missing fields fail.")
    var object = try JSONSerialization.jsonObject(with: bytes) as! [String: Any]
    object["version"] = 2
    check((try? ChurchProfile.decode(JSONSerialization.data(withJSONObject: object))) == nil, "Unsupported schema.")
    object["version"] = 1
    object["model"] = "Qu-16"
    check((try? ChurchProfile.decode(JSONSerialization.data(withJSONObject: object))) == nil, "Wrong desk model.")
    object["model"] = "Qu-32"
    let rows = object["inputs"] as! [Any]
    object["inputs"] = rows + rows
    check((try? ChurchProfile.decode(JSONSerialization.data(withJSONObject: object))) == nil, "No duplicate input entries in a file.")
}
do { try testProfiles() }
catch { check(false, "Unexpected profile failure: \(error.localizedDescription)") }

if failures != 0 { print("MixCore: \(failures) of \(checks) checks failed"); exit(1) }
print("MixCore: \(checks) checks passed")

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

if failures != 0 { print("MixCore: \(failures) of \(checks) checks failed"); exit(1) }
print("MixCore: \(checks) checks passed")

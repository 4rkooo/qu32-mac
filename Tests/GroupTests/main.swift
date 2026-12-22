import MixCore

var groups = RehearsalGroups()
func reject(_ slot: Int, _ name: String, _ members: Set<Int>) {
    let before = groups
    do {
        try groups.assign(slot: slot, name: name, members: members)
        fatalError("Accepted invalid DCA assignment \(slot) \(name) \(members)")
    } catch {
        precondition(groups == before, "Rejected assignment altered the mixer")
    }
}

func expect(_ phrase: String, _ slot: Int, muted: Bool) {
    let before = groups
    let result = groups.request(phrase)
    precondition(result?.slot == slot && result?.muted == muted, phrase)
    precondition(groups == before, "Parsing should never move the desk")
}

precondition(groups.slots.count == 1)
precondition(groups.slots[1]?.name == "Band" && groups.slots[1]?.members == Set(1...5))
precondition(groups.slots[1]?.muted == false)
precondition(!groups.setMuted(true, slot: 2) && groups.slots[2] == nil)
reject(0, "Drums", [1])
reject(5, "Drums", [1])
reject(1, "Drums", [1])
reject(2, "Drums", [])
reject(2, "Drums", [0, 1])
reject(2, "Drums", [1, 33])
for name in ["  ", "bANd", "DCA", "Master", "mute Drums", "Choir and band", "Chorus\nMic",
             "Vocals!", "123", String(repeating: "A", count: 33)] {
    reject(2, name, [6, 7])
}

try groups.assign(slot: 2, name: "  Vocals ", members: [6, 7])
precondition(groups.slots[2]?.name == "Vocals")
reject(3, "vocALS", [8])
try groups.assign(slot: 3, name: "  Stage   Left ", members: [1, 6, 32])
reject(4, "stage left", [7])
try groups.assign(slot: 4, name: "Choir", members: [7, 8])
precondition(groups.slots.count == 4)

expect("Mute the band", 1, muted: true)
expect("unmute Band", 1, muted: false)
expect(" Mute DCA   VOCALS. ", 2, muted: true)
expect("unmute Vocals DCA", 2, muted: false)
expect("Mute the Stage Left DCA", 3, muted: true)
expect("unmute DCA Choir", 4, muted: false)
for phrase in ["mute vocals", "unmute the choir", "mute DCA", "mute DCA 2", "mute the master",
               "don't mute DCA vocals", "mute DCA choir in the room", "mute the band and vocals",
               "mute DCA vocals DCA", "mute DCA vocal", "mute band then unmute DCA vocals"] {
    precondition(groups.request(phrase) == nil, phrase)
}

precondition(groups.mutedBy(6) == nil)
precondition(groups.setMuted(true, slot: 3))
precondition(groups.mutedBy(32)?.slot == 3 && groups.mutedBy(0) == nil)
precondition(groups.setMuted(true, slot: 2))
reject(2, "Override", [8])
precondition(groups.mutedBy(6)?.slot == 2, "Report the lowest numbered active DCA")
precondition(groups.setMuted(false, slot: 2))
precondition(groups.mutedBy(7) == nil && groups.mutedBy(6)?.slot == 3)
precondition(groups.setMuted(false, slot: 3))
precondition((1...32).allSatisfy { groups.mutedBy($0) == nil })
print("PASS · DCA slot protection, named requests and independent overlapping mutes")

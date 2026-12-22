import Foundation

public struct DCAGroup: Equatable {
    public let slot: Int
    public let name: String
    public let members: Set<Int>
    public fileprivate(set) var muted = false
}

private struct GroupError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

/// Rehearsal only. A DCA mask never replaces an input's own mute.
public struct RehearsalGroups: Equatable {
    public private(set) var slots: [Int: DCAGroup] = [
        1: DCAGroup(slot: 1, name: "Band", members: Set(1...5))
    ]

    public init() {}

    public mutating func assign(slot: Int, name: String, members: Set<Int>) throws {
        guard (1...4).contains(slot), slots[slot] == nil else {
            throw GroupError("Choose a free DCA slot. Existing assignments are locked.")
        }
        guard !members.isEmpty, members.allSatisfy({ (1...32).contains($0) }) else {
            throw GroupError("Select at least one input between 1 and 32.")
        }
        let label = name.split(separator: " ").joined(separator: " ")
            .replacingOccurrences(of: "’", with: "'")
        guard label.count <= 32, label.contains(where: { $0.isLetter }),
              label.allSatisfy({ $0.isLetter || $0.isNumber || " '-".contains($0) }) else {
            throw GroupError("Use 1–32 characters with letters, numbers, spaces, hyphens or apostrophes.")
        }
        let key = label.lowercased()
        // No input can be channel zero. Reserve all existing input and mix commands.
        guard RehearsalRequest.allowsNickname(key, input: true, slot: 0),
              !slots.values.contains(where: { $0.name.lowercased() == key }) else {
            throw GroupError("Choose another name. “\(label)” is reserved or already in use.")
        }
        slots[slot] = DCAGroup(slot: slot, name: label, members: members)
    }

    @discardableResult
    public mutating func setMuted(_ value: Bool, slot: Int) -> Bool {
        guard slots[slot] != nil else { return false }
        slots[slot]?.muted = value
        return true
    }

    public func mutedBy(_ channel: Int) -> DCAGroup? {
        for slot in 1...4 {
            if let group = slots[slot], group.muted, group.members.contains(channel) { return group }
        }
        return nil
    }

    /// The original Band shortcut is reserved. All user groups need an explicit DCA target.
    public func request(_ phrase: String) -> (slot: Int, muted: Bool)? {
        guard phrase.count <= 240 else { return nil }
        var words = RehearsalRequest.normalized(phrase).split(separator: " ")[...]
        guard let verb = words.popFirst(), verb == "mute" || verb == "unmute" else { return nil }
        if words.first == "the" { words.removeFirst() }
        let target = words.joined(separator: " ")
        for group in slots.values {
            let name = group.name.lowercased()
            if target == "dca \(name)" || target == "\(name) dca" || (group.slot == 1 && target == name) {
                return (group.slot, verb == "mute")
            }
        }
        return nil
    }
}

import Foundation

/// The desk's observed label is kept separately so a nickname can never
/// silently follow a changed patch label. USB tracks use one-based numbering.
public struct ProfileEntry: Equatable, Codable {
    public var nickname: String
    public var observedName: String
    public var usbTrack: Int?
    public var note: String

    public init(nickname: String, observedName: String, usbTrack: Int? = nil, note: String = "") {
        self.nickname = nickname
        self.observedName = observedName
        self.usbTrack = usbTrack
        self.note = note
    }

    public func matches(_ observed: String?) -> Bool {
        let label = observedName.trimmingCharacters(in: .whitespaces)
        return !label.isEmpty && observed?.trimmingCharacters(in: .whitespaces) == label
    }
}

private struct ProfileError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

/// Portable metadata only. Never decode a mixer scene, device ID or fader
/// snapshot into this type. Use decode(_:) to bound untrusted files.
public struct ChurchProfile: Equatable, Codable {
    public static let maxBytes = 65_536
    public var name: String
    public var inputs: [Int: ProfileEntry]
    public var mixes: [Int: ProfileEntry]

    public init(name: String = "Church", inputs: [Int: ProfileEntry] = [:], mixes: [Int: ProfileEntry] = [:]) {
        self.name = name
        self.inputs = inputs
        self.mixes = mixes
    }

    // Rows avoid JSON object-key coercion and allow duplicate slot detection.
    private struct Row: Codable {
        let number: Int
        let entry: ProfileEntry
    }
    private struct File: Codable {
        let version: Int
        let model: String
        let name: String
        let inputs: [Row]
        let mixes: [Row]
    }

    public init(from decoder: Decoder) throws {
        let file = try File(from: decoder)
        guard file.version == 1, file.model == "Qu-32" else {
            throw ProfileError("Use a version 1 Qu-32 church profile.")
        }
        func dictionary(_ rows: [Row]) throws -> [Int: ProfileEntry] {
            var result: [Int: ProfileEntry] = [:]
            for row in rows {
                guard result[row.number] == nil else { throw ProfileError("Duplicate profile slot.") }
                result[row.number] = row.entry
            }
            return result
        }
        self.init(name: file.name, inputs: try dictionary(file.inputs), mixes: try dictionary(file.mixes))
        try validate()
    }

    public func encode(to encoder: Encoder) throws {
        try validate()
        func rows(_ entries: [Int: ProfileEntry]) -> [Row] {
            entries.map { Row(number: $0.key, entry: $0.value) }.sorted { $0.number < $1.number }
        }
        try File(version: 1, model: "Qu-32", name: name, inputs: rows(inputs), mixes: rows(mixes)).encode(to: encoder)
    }

    public static func decode(_ data: Data) throws -> Self {
        guard data.count <= maxBytes else { throw ProfileError("Profile exceeds 64 KB.") }
        do { return try JSONDecoder().decode(Self.self, from: data) }
        catch is DecodingError { throw ProfileError("Incomplete or unreadable Qu-32 profile.") }
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        let data = try encoder.encode(self)
        guard data.count <= Self.maxBytes else { throw ProfileError("Profile exceeds 64 KB.") }
        return data
    }

    private static func identifier(_ text: String) -> String {
        let name = text.lowercased().replacingOccurrences(of: "’", with: "'")
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        return name.hasPrefix("the ") ? String(name.dropFirst(4)) : name
    }

    public func validate() throws {
        func field(_ text: String, max: Int, optional: Bool = false) -> Bool {
            text.count <= max && text.utf8.count <= max * 4 &&
                text.rangeOfCharacter(from: .controlCharacters) == nil &&
                (optional || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        guard field(name, max: 64) else { throw ProfileError("Enter a profile name of 1–64 characters.") }
        var aliases = Set<String>()
        var tracks = Set<Int>()
        for (isInput, group) in [(true, inputs), (false, mixes)] {
            for (slot, item) in group.sorted(by: { $0.key < $1.key }) {
                guard isInput ? (1...32).contains(slot) : [0,1,2,3,4,5,7,9].contains(slot) else {
                    throw ProfileError("Unknown Qu-32 input or mix.")
                }
                guard field(item.observedName, max: 64), field(item.note, max: 160, optional: true) else {
                    throw ProfileError("Check the original label and use at most 160 characters for notes.")
                }
                guard field(item.nickname, max: 32) else { throw ProfileError("Use a nickname of 1–32 characters.") }
                let alias = Self.identifier(item.nickname)
                guard !alias.isEmpty, alias.contains(where: { $0.isLetter }),
                      alias.allSatisfy({ $0.isLetter || $0.isNumber || " '-".contains($0) }) else {
                    throw ProfileError("Use letters, numbers, spaces, apostrophes or hyphens in nicknames.")
                }
                guard aliases.insert(alias).inserted else { throw ProfileError("Use a different nickname for each input and mix.") }
                guard RehearsalRequest.allowsNickname(alias, input: isInput, slot: slot) else {
                    throw ProfileError("“\(item.nickname)” is reserved. Choose a distinct name.")
                }
                if let track = item.usbTrack {
                    guard (1...32).contains(track), tracks.insert(track).inserted else {
                        throw ProfileError("Use each USB track from 1 to 32 at most once.")
                    }
                }
            }
        }
    }

    private func collides(_ item: ProfileEntry, at slot: Int, labels: [Int: String]) -> Bool {
        let name = Self.identifier(item.nickname)
        return labels.contains { $0.key != slot && Self.identifier($0.value) == name }
    }

    /// Use the same collision check on labels and on command targets.
    public func activeEntry(input: Bool, slot: Int, labels: [Int:String]) -> ProfileEntry? {
        guard let entry = (input ? inputs : mixes)[slot], entry.matches(labels[slot]),
              !collides(entry, at: slot, labels: labels) else { return nil }
        return entry
    }

    public func mismatches(inputNames: [Int: String], mixNames: [Int: String]) -> [String] {
        var result = [String]()
        for (kind, group, observed) in [("Input", inputs, inputNames), ("Mix", mixes, mixNames)] {
            for (slot, item) in group.sorted(by: { $0.key < $1.key }) {
                let title = slot == 0 ? "Main LR" : "\(kind) \(slot)"
                if !item.matches(observed[slot]) {
                    result.append("\(title) · \(item.observedName) → \(observed[slot] ?? "unknown")")
                } else if collides(item, at: slot, labels: observed) {
                    result.append("\(title) · Another strip is named \(item.nickname).")
                }
            }
        }
        return result
    }

    /// Resolve exact noun phrases through the same grammar as typed requests.
    /// Only numeric IDs and parsed amounts can enter the resulting command.
    /// Unknown statements keep the parser's normal no-action behavior.
    public func resolve(_ text: String, inputNames: [Int: String], mixNames: [Int: String]) throws -> String {
        guard text.count <= 240, !inputs.isEmpty || !mixes.isEmpty else { return text }
        try validate()
        var matched = false
        var stale: String?
        func lookup(_ name: String, in entries: [Int: ProfileEntry], observed: [Int: String]) -> Int? {
            let alias = Self.identifier(name)
            guard let (slot, item) = entries.first(where: { Self.identifier($0.value.nickname) == alias })
            else { return nil }
            matched = true
            if !item.matches(observed[slot]) || collides(item, at: slot, labels: observed) {
                stale = item.nickname
            }
            return slot
        }

        let command: String
        if let id = lookup(RehearsalRequest.normalized(text), in: inputs, observed: inputNames) {
            // A bare name can complete a manual gain question. It cannot move a level.
            command = "channel \(id)"
        } else {
            let request = RehearsalRequest.parse(text, input: {
                lookup($0, in: inputs, observed: inputNames) ?? RehearsalRequest.channel($0)
            }, destinationID: {
                lookup($0, in: mixes, observed: mixNames) ?? RehearsalRequest.bus($0)
            })
            guard matched else { return text }
            switch request {
            case .adjust(let send, let delta):
                let bus = send.mix == 0 ? "room" : "mix \(send.mix)"
                let target = send.channel == 0 ? "\(bus) master" : "channel \(send.channel) in \(bus)"
                command = "\(delta > 0 ? "raise" : "lower") \(target) by \(abs(delta)) db"
            case .set(let target, let level):
                command = "set channel \(target.channel) to \(level) db"
            case .mute(let id?, let muted):
                command = "\(muted ? "mute" : "unmute") channel \(id)"
            case .explainGain(let id, let amount):
                command = "lower gain on channel \(id) by \(amount) db"
            default:
                command = text
            }
        }
        if let stale { throw ProfileError("Verify the current layout for “\(stale)” before using it.") }
        return command
    }
}

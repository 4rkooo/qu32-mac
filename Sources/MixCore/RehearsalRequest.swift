import Foundation

struct Send: Hashable {
    let channel: Int
    let mix: Int

    var destination: String {
        switch mix {
        case 0: return "Room"
        case 2: return "Drummer (Mix 2)"
        case 5, 7: return "Mix \(mix)–\(mix + 1)"
        case 9: return "Stream (Mix 9–10)"
        default: return "Mix \(mix)"
        }
    }
}

/// Deliberately small whole-phrase grammar for rehearsal. Unmatched words, mixed
/// intentions and unknown destinations must not turn into an implicit LR edit.
enum RehearsalRequest {
    case adjust(Send, Double)
    case set(Send, Double)
    case mute(Int?, Bool)
    case askGain, checkPastor
    case followUp(Double)
    case undo
    case message(String)

    private static let unknown = Self.message("Which input and mix? Try “more Main Keys in Mix 2”.")
    private static let aliases = [
        "kick": 1, "kick drum": 1, "snare": 2, "bass": 3, "bass guitar": 3,
        "main keys": 4, "piano": 4, "keyboard": 4, "keys": 4, "guitar": 5,
        "lead": 6, "lead singer": 6, "lead vocal": 6, "worship leader": 6,
        "vocal 2": 7, "vocal two": 7, "pastor": 8, "pastor's mic": 8, "pastor mic": 8
    ]

    static func parse(_ text: String) -> Self {
        guard text.count <= 240 else { return unknown }
        var s = text.lowercased()
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "–", with: "-")
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: " .!?"))
        s = s.droppingPrefix(["can you ", "could you ", "please "]).droppingSuffix([" please"])
        switch s {
        case "stop", "cancel", "that's enough", "leave it": return .message("Stopped. No further changes.")
        case "undo", "undo that", "go back", "put it back": return .undo
        case "more", "a little more", "a bit more", "a touch more": return .followUp(0.5)
        case "less", "a little less", "a bit less", "a touch less": return .followUp(-0.5)
        case "which mix is the drummer using", "which mix is the drummer on":
            return .message("The demo drummer uses Mix 2.")
        default: break
        }

        if ["turn down gain 5 db", "turn down gain 5db", "turn down gain by 5 db"].contains(s) {
            return .askGain
        }
        if ["i can't hear the pastor", "i cant hear the pastor", "i cannot hear the pastor"].contains(s) {
            return .checkPastor
        }
        if s.hasPrefix("mute ") || s.hasPrefix("unmute ") {
            let target = s.droppingPrefix(["mute ", "unmute "]).droppingPrefix(["the "])
            if target == "band" { return .mute(nil, s.hasPrefix("mute ")) }
            if let ch = channel(target) { return .mute(ch, s.hasPrefix("mute ")) }
            return .message("Name one input or the Band DCA. Master mutes are manual.")
        }
        if s.hasPrefix("set "), let marker = s.range(of:" to "), s.hasSuffix(" db"),
           let ch = channel(String(s[..<marker.lowerBound].dropFirst(4))),
           let value = Double(s[marker.upperBound...].dropLast(3)), value.isFinite {
            return .set(Send(channel:ch, mix:0),value)
        }
        if s.contains("gain") || s.contains("trim") {
            return .message("Which input? Preamp gain and trim are manual to protect recordings.")
        }
        if s.contains("compress") {
            return .message("Compression can change the stream. Use the manual controls.")
        }
        if ["phantom", "48v", "scene", "patch", "shutdown", "shut down"].contains(where: s.contains) {
            return .message("That control is manual only.")
        }

        if s.hasPrefix("give the drummer ") || s.hasPrefix("the drummer needs ") {
            s = s.droppingPrefix(["give the drummer ", "the drummer needs "])
                .droppingSuffix([" without changing the room"]) + " in mix 2"
        }
        // Strip an optional magnitude only when attached to an explicit dB unit.
        var amount = 0.5
        if let range = s.range(of: #" (?:by )?([0-9]+(?:\.[0-9]+)?) ?(?:db|decibels?)$"#,
                               options: .regularExpression) {
            let decimal = s[range].filter { $0.isNumber || $0 == "." }
            guard let value = Double(decimal), value > 0, value <= 2, value * 10 == (value * 10).rounded()
            else { return .message("Use a positive change of 2 dB or less.") }
            amount = value
            s.removeSubrange(range)
        }

        var destination: Int?
        for connector in [" in ", " on ", " to ", " for ", " from ", " out "] {
            if let index = s.range(of: connector) {
                let location = String(s[index.upperBound...]).droppingSuffix([" only"])
                guard let mix = bus(location) else { return unknown }
                destination = mix
                s.removeSubrange(index.lowerBound...)
                break
            }
        }
        s = s.droppingPrefix(["a little ", "a bit ", "a touch ", "just a touch ", "just "])
        guard let (target, direction) = movement(s) else { return unknown }
        if target.hasSuffix(" master"), destination == nil,
           let mix = bus(target.droppingSuffix([" master"])) {
            return .adjust(Send(channel: 0, mix: mix), amount * direction)
        }
        guard let id = channel(target) else { return unknown }
        return .adjust(Send(channel: id, mix: destination ?? 0), amount * direction)
    }

    private static func movement(_ s: String) -> (String, Double)? {
        for (direction, starts, ends) in [
            (1.0, ["turn up ", "bring up ", "raise ", "more ", "increase "],
             [" up", " louder", " is too quiet", " are too quiet"]),
            (-1.0, ["turn down ", "bring down ", "lower ", "less ", "decrease ", "reduce "],
             [" down", " quieter", " is too loud", " are too loud"])
        ] {
            let tail = s.droppingPrefix(starts)
            if tail != s { return (tail.droppingPrefix(["of "]), direction) }
            let head = s.droppingSuffix(ends)
            if head != s { return (head.droppingPrefix(["turn ", "bring ", "make "]), direction) }
        }
        return nil
    }

    static func channel(_ name: String) -> Int? {
        let s = name.droppingPrefix(["the "])
        if let id = aliases[s] { return id }
        let number = s.droppingPrefix(["channel ", "ch ", "ch", "input "])
        guard s != number, let id = Int(number), (1...32).contains(id) else { return nil }
        return id
    }

    private static func bus(_ destination: String) -> Int? {
        let s = destination.droppingPrefix(["the "])
        switch s {
        case "main lr", "lr", "room", "house", "front", "main mix": return 0
        case "drummer", "drummer's ears", "drummer's monitor", "drummer's mix", "drummer monitor": return 2
        case "livestream", "stream", "live stream": return 9
        default:
            let number = s.droppingPrefix(["mix ", "bus ", "bus #", "mix #"])
            guard number != s else { return nil }
            return ["1": 1, "2": 2, "3": 3, "4": 4,
                    "5": 5, "5-6": 5, "7": 7, "7-8": 7, "9": 9, "9-10": 9][number]
        }
    }
}

private extension String {
    func droppingPrefix(_ candidates: [String]) -> String {
        guard let prefix = candidates.first(where: hasPrefix) else { return self }
        return String(dropFirst(prefix.count))
    }

    func droppingSuffix(_ candidates: [String]) -> String {
        guard let suffix = candidates.first(where: hasSuffix) else { return self }
        return String(dropLast(suffix.count))
    }
}

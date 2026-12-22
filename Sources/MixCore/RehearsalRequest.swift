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
    case askGain(Int), checkPastor
    case explainGain(Int, Int)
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

    /// Give input and destination names meaning only inside a recognized
    /// command. A user-supplied name must never introduce a new verb or target.
    static func allowsNickname(_ name: String, input: Bool, slot: Int) -> Bool {
        if let id = channel(name) { return input && id == slot }
        if let id = bus(name) { return !input && id == slot }
        if ["go back", "put it back", "leave it", "that's enough"].contains(name) ||
           name.range(of: #"^ch[0-9]"#, options: .regularExpression) != nil { return false }
        let reserved: Set<String> = [
            "and", "or", "then", "but", "except", "if", "without", "only", "never", "no", "not",
            "don't", "dont", "can't", "cant", "cannot", "all", "everything", "the", "please", "needs",
            "turn", "give", "up", "down", "more", "less", "raise", "lower", "reduce", "increase",
            "decrease", "louder", "quieter", "too", "by", "in", "on", "for", "to", "from", "out",
            "cancel", "stop", "undo", "mute", "unmute", "band", "dca", "master", "set", "db",
            "gain", "trim", "compress", "compressor", "phantom", "48v", "scene", "patch", "shutdown",
            "channel", "ch", "input", "mix", "bus"
        ]
        return name.split(whereSeparator: { $0 == " " || $0 == "-" }).allSatisfy { !reserved.contains(String($0)) }
    }

    private static let cardinals: [String:Int] = {
        let words = ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
                     "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen",
                     "eighteen", "nineteen", "twenty"]
        var result = Dictionary(uniqueKeysWithValues: words.enumerated().map { ($1, $0 + 1) })
        for i in 21...32 {
            let tens = i < 30 ? "twenty" : "thirty"
            let key = i == 30 ? tens : tens + " " + words[i % 10 - 1]
            result[key] = i
        }
        return result
    }()

    static func normalized(_ text: String) -> String {
        text.lowercased()
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "–", with: "-")
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: " .!?"))
    }

    /// Only normalize an amount at the very end of a request with an explicit
    /// unit. Global word replacement would also alter names such as Vocal Two.
    private static func spokenAmount(_ text: String) -> String {
        let phrase = text.droppingSuffix([" db", " decibel", " decibels"])
        guard phrase != text else { return text }
        for half in [" half a", " half", " zero point five"] where phrase.hasSuffix(half) {
            return String(phrase.dropLast(half.count)) + " 0.5 db"
        }
        let words = phrase.split(separator: " ")
        if let unit = words.last, Double(unit) != nil { return phrase + " db" }
        for length in [2,1] where words.count > length {
            let amount = words.suffix(length).joined(separator: " ").replacingOccurrences(of: "-", with: " ")
            guard let number = cardinals[amount] else { continue }
            return words.dropLast(length).joined(separator: " ") + " \(number) db"
        }
        return text
    }

    static func parse(_ text: String,
                      input: (String) -> Int? = RehearsalRequest.channel,
                      destinationID: (String) -> Int? = RehearsalRequest.bus) -> Self {
        guard text.count <= 240 else { return unknown }
        var s = normalized(text)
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

        s = spokenAmount(s)
        if s.contains("gain"), let request = gainGuidance(s, input: input) { return request }
        if ["i can't hear the pastor", "i cant hear the pastor", "i cannot hear the pastor"].contains(s) {
            return .checkPastor
        }
        if s.hasPrefix("mute ") || s.hasPrefix("unmute ") {
            let target = s.droppingPrefix(["mute ", "unmute "]).droppingPrefix(["the "])
            if target == "band" { return .mute(nil, s.hasPrefix("mute ")) }
            if let ch = input(target) { return .mute(ch, s.hasPrefix("mute ")) }
            return .message("Name one input or the Band DCA. Master mutes are manual.")
        }
        if s.hasPrefix("set "), let marker = s.range(of:" to "), s.hasSuffix(" db"),
           let ch = input(String(s[..<marker.lowerBound].dropFirst(4))),
           let value = Double(s[marker.upperBound...].dropLast(3)), value.isFinite, (-60...10).contains(value), value * 10 == (value * 10).rounded() {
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

        var destination: Int?
        if s.hasPrefix("give ") {
            let rest = String(s.dropFirst(5))
            let lead = #" (?:(?:a little|a bit|a touch|just a touch|just) )?(?:more|less) "#
            guard let marker = rest.range(of: lead, options: .regularExpression),
                  let id = destinationID(String(rest[..<marker.lowerBound])) else { return unknown }
            destination = id
            s = String(rest[marker.lowerBound...].dropFirst())
        } else if let marker = s.range(of: " needs ") {
            guard let id = destinationID(String(s[..<marker.lowerBound])) else { return unknown }
            destination = id
            s = String(s[marker.upperBound...])
        }
        if let destination, destination != 0 { s = s.droppingSuffix([" without changing the room"]) }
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

        for connector in [" in ", " on ", " to ", " for ", " from ", " out "] {
            if let index = s.range(of: connector) {
                let location = String(s[index.upperBound...]).droppingSuffix([" only"])
                guard destination == nil, let mix = destinationID(location) else { return unknown }
                destination = mix
                s.removeSubrange(index.lowerBound...)
                break
            }
        }
        s = s.droppingPrefix(["a little ", "a bit ", "a touch ", "just a touch ", "just "])
        guard let (target, direction) = movement(s) else { return unknown }
        if target.hasSuffix(" master"), destination == nil,
           let mix = destinationID(target.droppingSuffix([" master"])) {
            return .adjust(Send(channel: 0, mix: mix), amount * direction)
        }
        guard let id = input(target) else { return unknown }
        return .adjust(Send(channel: id, mix: destination ?? 0), amount * direction)
    }

    /// Rehearsal guidance only. Never translate a gain request to a fader move.
    private static func gainGuidance(_ text: String, input: (String) -> Int?) -> Self? {
        let phrase = text.droppingPrefix(["turn down ", "lower ", "reduce "])
        guard phrase != text,
              let units = phrase.range(of: #" (?:by )?[0-9]{1,2} ?db$"#, options: .regularExpression),
              let amount = Int(phrase[units].filter(\.isNumber)), (1...30).contains(amount) else { return nil }
        let source = String(phrase[..<units.lowerBound]).droppingPrefix(["the "])
        if ["gain", "input gain", "preamp gain"].contains(source) { return .askGain(amount) }
        let name = source.droppingPrefix(["gain on ", "input gain on ", "preamp gain on "])
                         .droppingSuffix([" input gain", " preamp gain", " gain"])
        guard name != source, let id = input(name) else { return nil }
        return .explainGain(id, amount)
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
        guard s != number, let id = cardinals[number.replacingOccurrences(of: "-", with: " ")] ?? Int(number),
              (1...32).contains(id) else { return nil }
        return id
    }

    static func bus(_ destination: String) -> Int? {
        let s = destination.droppingPrefix(["the "])
        switch s {
        case "main lr", "lr", "room", "house", "front", "main mix": return 0
        case "drummer", "drummer's ears", "drummer's monitor", "drummer's mix", "drummer monitor": return 2
        case "livestream", "stream", "live stream": return 9
        default:
            let number = s.droppingPrefix(["mix ", "bus ", "bus #", "mix #"])
            guard number != s else { return nil }
            if let id = cardinals[number] { return [1,2,3,4,5,7,9].contains(id) ? id : nil }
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

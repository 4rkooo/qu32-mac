/// Received mono-input facts from Qu MIDI v1.9+, pp. 5–8. Each flag can be
/// unknown. Destination keys follow QuSnapshot (0 = LR, 5 = 5–6, etc.).
public struct QuInputPath: Equatable {
    public internal(set) var usbSource: Bool?
    public internal(set) var remoteSource: Bool?
    public internal(set) var socket: Int?
    public internal(set) var localPhantom: Bool?
    public internal(set) var polarity: Bool?
    public internal(set) var hpf: Bool?
    public internal(set) var peq: Bool?
    public internal(set) var gate: Bool?
    public internal(set) var compressor: Bool?
    public internal(set) var delay: Bool?
    public internal(set) var assigned: [Int: Bool] = [:]
    public internal(set) var preFader: [Int: Bool] = [:]
    public internal(set) var dca: [Int: Bool] = [:]
    public internal(set) var muteGroups: [Int: Bool] = [:]
    public internal(set) var pan: [Int: UInt8] = [:]
    public internal(set) var sendCodes: [Int: UInt8] = [:]

    public init() {}

    public var source: String? {
        guard let usbSource else { return nil }
        if usbSource { return "USB" }
        guard let remoteSource else { return nil }
        guard remoteSource else { return "Local" }
        return socket.map { "dSNAKE \($0)" } ?? "dSNAKE"
    }

    mutating func apply(kind: UInt8, data: UInt8, index: UInt8) -> Bool {
        let mixes = [1, 2, 3, 4, 5, 7, 9, 0]
        let i = Int(index)
        let flag = data == 1
        switch (kind, i) {
        case (0x12, 0) where data < 2: usbSource = flag
        case (0x57, 0) where data < 2: remoteSource = flag
        case (0x5d, 0) where data < 40: socket = Int(data) + 1
        case (0x69, 7) where data < 2: localPhantom = flag
        case (0x6a, 7) where data < 2: polarity = flag
        case (0x14, 0) where data < 2: hpf = flag
        case (0x11, 0) where data < 2: peq = flag
        case (0x46, 0) where data < 2: gate = flag
        case (0x68, 0) where data < 2: compressor = flag
        case (0x6d, 0) where data < 2: delay = flag
        case (0x18, 7) where data < 2: assigned[0] = flag
        case (0x55, 0...7) where data < 2: assigned[mixes[i]] = flag
        case (0x50, 0...6) where data < 2: preFader[mixes[i]] = flag
        case (0x20, 0...6): sendCodes[mixes[i]] = data
        case (0x16, 4...7) where data <= 0x4a: pan[mixes[i]] = data
        case (0x40, 7), (0x5c, 7):
            guard data & 0x3f < 4 else { return false }
            let slot = Int(data & 3) + 1
            if kind == 0x40 { dca[slot] = data >= 64 }
            else { muteGroups[slot] = data >= 64 }
        default: return false
        }
        return true
    }
}

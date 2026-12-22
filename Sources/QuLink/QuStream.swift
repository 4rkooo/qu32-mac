import Foundation

/// Streaming decoder for Allen & Heath Qu MIDI V1.9+, pp. 3, 5–6, 9–13.
/// One instance per TCP session. Only state, name and meter reads leave this type.
public struct QuStream {
    private static let header: [UInt8] = [0xf0, 0, 0, 0x1a, 0x50, 0x11, 1, 0]
    public static let stateRequest = header + [0x7f, 0x10, 0, 0xf7]
    public static let activeSense: [UInt8] = [0xfe]
    private static let buses = [1, 2, 3, 4, 5, 7, 9, 0]
    public private(set) var snapshot = QuSnapshot()

    private(set) var meterSequence: UInt = 0
    private var sysex: [UInt8] = []
    private var running: UInt8?
    private var key: UInt8?
    private var parameter: [UInt8] = []

    public init() {
        snapshot.status = "Identifying desk"
        snapshot.isConnecting = true
    }

    /// TCP reads may split any message, or contain several. Return new read
    /// requests only at state transitions, never in response to fader moves.
    @discardableResult
    public mutating func receive(_ bytes: [UInt8]) -> [[UInt8]] {
        var reads: [[UInt8]] = []
        for byte in bytes {
            guard snapshot.error == nil else { break }
            if byte >= 0xf8 { continue } // Real-time bytes can occur even inside SysEx.
            if byte >= 0x80 {
                if byte == 0xf7, !sysex.isEmpty {
                    reads += processSysEx()
                }
                sysex.removeAll(keepingCapacity: true)
                if byte == 0xf0 { sysex.append(byte) }
                running = byte < 0xf0 ? byte : nil
                key = nil
            } else if !sysex.isEmpty {
                // Never grow an unterminated device message without bound.
                if sysex.count < 8192 { sysex.append(byte) } else { sysex.removeAll() }
            } else if let status = running {
                let type = status & 0xf0
                guard Int(status & 0x0f) + 1 == snapshot.midiChannel else { continue }
                if type == 0xc0 {
                    // Program change indicates a scene recall. Discard all old
                    // assignments and wait for a fresh, verified identity.
                    self = QuStream()
                    reads.append(Self.stateRequest)
                } else if type == 0x90 || type == 0xb0 {
                    if let first = key {
                        key = nil
                        if type == 0x90 { mute(first, byte) }
                        else { control(first, byte) }
                    } else {
                        key = byte
                    }
                }
            }
        }
        return reads
    }

    private mutating func processSysEx() -> [[UInt8]] {
        guard sysex.count >= 10, sysex.starts(with: Self.header) else { return [] }
        let channel = sysex[8]
        guard channel < 16 else { return [] }
        let payload = sysex.dropFirst(10)
        if sysex[9] == 0x11 {
            guard payload.count == 3 else { return [] }
            guard sysex[10] == 3 else {
                snapshot = QuSnapshot()
                snapshot.error = "The responding desk is not a Qu-32."
                snapshot.status = "Unsupported desk"
                return []
            }
            snapshot = QuSnapshot()
            snapshot.midiChannel = Int(channel) + 1
            snapshot.firmware = "\(sysex[11]).\(sysex[12])"
            snapshot.isConnecting = true
            snapshot.status = "Reading Qu-32"
            parameter.removeAll()
            return []
        }

        guard snapshot.midiChannel == Int(channel) + 1 else { return [] }
        switch sysex[9] {
        case 0x14 where payload.isEmpty && !snapshot.isSynced:
            snapshot.isSynced = true
            snapshot.isConnecting = false
            let version = snapshot.firmware?.split(separator:".").compactMap { Int($0) } ?? []
            let supported = version.count == 2 && version[0] == 1 && (90...99).contains(version[1])
            snapshot.status = supported ? "Qu-32 · Read only" : "Unverified firmware · Compare readings at the desk"
            let prefix = Self.header + [channel]
            let channels = Array(0x20...0x3f) + Array(0x60...0x67)
            var reads = channels.map { prefix + [0x01, UInt8($0), 0xf7] }
            reads.append(prefix + [0x12, 1, 0xf7])
            return reads
        case 0x13 where snapshot.isSynced:
            snapshot.readMeters(payload)
            meterSequence &+= 1
        case 0x02 where !payload.isEmpty:
            let id = payload.first!
            let bytes = payload.dropFirst().prefix(while: { $0 != 0 })
            guard bytes.count <= 32, bytes.allSatisfy({ (32...126).contains($0) }) else { break }
            let name = String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespaces)
            if let ch = Self.input(id) { snapshot.names[ch] = name }
            if let mix = Self.mix(id) { snapshot.masterNames[mix] = name }
        default: break
        }
        return []
    }

    private static func input(_ id: UInt8) -> Int? {
        (0x20...0x3f).contains(id) ? Int(id) - 0x1f : nil
    }

    private static func mix(_ id: UInt8) -> Int? {
        (0x60...0x67).contains(id) ? buses[Int(id) - 0x60] : nil
    }

    private mutating func mute(_ id: UInt8, _ velocity: UInt8) {
        guard velocity > 0 else { return }
        let muted = velocity >= 0x40
        if let ch = Self.input(id) { snapshot.mutes[ch] = muted }
        if let mix = Self.mix(id) { snapshot.masterMutes[mix] = muted }
    }

    private mutating func control(_ cc: UInt8, _ value: UInt8) {
        // Assemble a complete CH, ID, VA, VX record. Reject a partial or
        // out-of-order quartet instead of borrowing values from previous ones.
        if cc == 0x63 { parameter = [value]; return }
        switch (parameter.count, cc) {
        case (1, 0x62), (2, 0x06): parameter.append(value)
        case (3, 0x26):
            let id = parameter[0], kind = parameter[1], raw = parameter[2]
            parameter.removeAll(keepingCapacity: true)
            if let ch = Self.input(id) {
                var path = snapshot.paths[ch] ?? QuInputPath()
                if path.apply(kind: kind, data: raw, index: value) { snapshot.paths[ch] = path }
            }
            if kind == 0x17 && value == 7 {
                if let ch = Self.input(id) {
                    snapshot.rawFaders[ch] = raw
                    snapshot.faders[ch] = Self.decibels(raw)
                } else if let mix = Self.mix(id) {
                    snapshot.masters[mix] = Self.decibels(raw)
                }
            } else if kind == 0x20, value < 7, let ch = Self.input(id) {
                snapshot.sends[Self.buses[Int(value)], default: [:]][ch] = Self.decibels(raw)
            }
        default: parameter.removeAll(keepingCapacity: true)
        }
    }

    private static let anchors: [(UInt8, Double)] = [
        (0x0c, -45), (0x10, -40), (0x17, -35), (0x1f, -30), (0x27, -25),
        (0x2f, -20), (0x36, -15), (0x3f, -10), (0x4f, -5), (0x62, 0),
        (0x72, 5), (0x7f, 10)
    ]

    private static func decibels(_ raw: UInt8) -> Double? {
        if raw == 0 { return -.infinity }
        // The table gives no finite lower anchor below -45 dB.
        guard raw >= anchors[0].0 else { return nil }
        var lower = anchors[0]
        for upper in anchors.dropFirst() {
            if raw <= upper.0 {
                let fraction = Double(raw - lower.0) / Double(upper.0 - lower.0)
                return lower.1 + fraction * (upper.1 - lower.1)
            }
            lower = upper
        }
        return nil
    }
}

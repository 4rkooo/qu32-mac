import Foundation

public enum Mode: String, CaseIterable {
    case rehearsal = "Rehearsal"
    case monitor = "Qu-32"
    case usb = "USB audio"
}

public struct DeskSelection {
    public init() {}
    public static let mixes = [0, 1, 2, 3, 4, 5, 7, 9]
    public var mode = Mode.rehearsal
    public private(set) var channel = 4
    public private(set) var mix = 0
    public var bank: Int { (channel - 1) / 8 }
    public var channels: [Int] { Array((bank * 8 + 1)...(bank * 8 + 8)) }
    public var destination: String { Self.title(mix) }
    public static func title(_ bus: Int) -> String {
        if bus == 0 { return "Main LR" }
        return bus < 5 ? "Mix \(bus)" : "Mix \(bus)–\(bus + 1)"
    }
    public var permitsEditing: Bool { mode == .rehearsal }
    public mutating func show(channel: Int, mix: Int) {
        guard (1...32).contains(channel), Self.mixes.contains(mix) else { return }
        self.channel = channel
        self.mix = mix
    }
    public func visible(count: Int) -> [Int] {
        let width = min(8, max(1, count))
        let first = max(bank * 8 + 1, min(channel - width / 2, bank * 8 + 9 - width))
        return Array(first..<(first + width))
    }
}

/// Visual travel only. Hardware conversions live in QuLink.
public enum Fader {
    public static func position(_ db: Double) -> Double {
        guard db.isFinite else { return 0 }
        return db < -20 ? max(0.025, 0.025 + (db + 60) * 0.008125) : min(1, 0.35 + (db + 20) * 0.65 / 30)
    }
    public static func db(at p: Double) -> Double {
        guard p >= 0.0125 else { return -.infinity }
        let level = p < 0.35 ? -60 + (max(p, 0.025) - 0.025) / 0.008125 : -20 + (min(p, 1) - 0.35) * 30 / 0.65
        return (level * 2).rounded() / 2
    }
    /// Off sends stay off until deliberately moved with the fader.
    public static func nudge(_ db: Double?, up: Bool) -> Double? {
        guard let db, db.isFinite else { return nil }
        let newValue = min(10, max(-60, db + (up ? 0.5 : -0.5)))
        return newValue == db ? nil : newValue
    }
    public static func text(_ db: Double?) -> String {
        guard let db else { return "—" }
        guard db.isFinite else { return "−∞" }
        return String(format: "%.1f", db)
    }
}

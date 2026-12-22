/// Synthetic FX settings for practicing send/return routing. No DSP or transport.
/// An input sends once into a unit. Each mix has its own return from that unit.
public struct RehearsalFX: Equatable {
    public enum Unit: Int, CaseIterable {
        case hall, plate, delay, chorus

        /// Illustrative decay (seconds), delay (milliseconds) or depth (percent).
        public var range: ClosedRange<Double> {
            switch self {
            case .hall: return 0.2...10
            case .plate: return 0.2...5
            case .delay: return 20...1200
            case .chorus: return 0...100
            }
        }
    }

    private struct Settings: Equatable {
        var control: Double
        var sends = Array(repeating: -Double.infinity, count: 32)
        var returns: [Int: Double] = [0: -6, 1: -.infinity, 2: -.infinity, 3: -.infinity,
                                      4: -.infinity, 5: -.infinity, 7: -.infinity, 9: -.infinity]
        var muted = false
    }

    private var units = [Settings(control: 2.4), Settings(control: 1.6),
                         Settings(control: 375), Settings(control: 35)]

    public init() {
        setSend(-16, unit: .hall, channel: 4)
        setSend(-22, unit: .chorus, channel: 4)
        setSend(-14, unit: .plate, channel: 6)
        setSend(-20, unit: .delay, channel: 6)
    }

    private func valid(_ db: Double) -> Bool { db == -.infinity || (-60...10).contains(db) }

    public func send(_ unit: Unit, channel: Int) -> Double {
        guard (1...32).contains(channel) else { return -.infinity }
        return units[unit.rawValue].sends[channel - 1]
    }

    public mutating func setSend(_ db: Double, unit: Unit, channel: Int) {
        guard (1...32).contains(channel), valid(db) else { return }
        units[unit.rawValue].sends[channel - 1] = db
    }

    public func returnLevel(_ unit: Unit, mix: Int) -> Double {
        units[unit.rawValue].returns[mix] ?? -.infinity
    }

    public mutating func setReturn(_ db: Double, unit: Unit, mix: Int) {
        guard units[unit.rawValue].returns[mix] != nil, valid(db) else { return }
        units[unit.rawValue].returns[mix] = db
    }

    /// A return mute applies across mixes, preserving all send and return faders.
    public func muted(_ unit: Unit) -> Bool { units[unit.rawValue].muted }

    public mutating func setMuted(_ value: Bool, unit: Unit) {
        units[unit.rawValue].muted = value
    }

    public func control(_ unit: Unit) -> Double { units[unit.rawValue].control }

    public mutating func setControl(_ value: Double, unit: Unit) {
        guard unit.range.contains(value) else { return }
        units[unit.rawValue].control = value
    }
}

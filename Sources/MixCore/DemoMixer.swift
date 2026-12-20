import Foundation

/// Isolated rehearsal state. There is deliberately no transport or live-desk reference here.
/// Mix 0 is LR. Other send keys are the first number printed on the mix button.
/// Channel 0 addresses that mix's master. All demo monitor and stream sends are pre-fader.
public final class DemoMixer {
    public private(set) var lastChannel: Int?
    public private(set) var lastMix: Int?

    private static let firstBank = ["Master", "Kick", "Snare", "Bass", "Main Keys",
                                    "Guitar", "Lead", "Vocal 2", "Pastor"]
    private static let mixes = [0, 1, 2, 3, 4, 5, 7, 9]
    private var levels: [Send: Double] = [:]
    private var mutes: Set<Send> = []
    private var context: Send?
    private var history: [(Send, Double)] = []

    public init() {
        let room: [Double] = [0, -4, -6, -3, -8, -8, -2, -12, -18]
        for bus in Self.mixes {
            for channel in 0...32 {
                let level = channel < room.count ? room[channel] : -Double(10 + channel % 11)
                let key = Send(channel: channel, mix: bus)
                levels[key] = channel == 0 || bus == 0 ? level : level - Double(bus)
            }
        }
        mutes.insert(Send(channel: 8, mix: 0))
    }

    public func name(_ channel: Int) -> String {
        Self.firstBank.indices.contains(channel) ? Self.firstBank[channel] : "Channel \(channel)"
    }

    public func level(_ channel: Int, mix: Int) -> Double {
        levels[Send(channel: channel, mix: mix)] ?? -.infinity
    }

    public func setLevel(_ db: Double, channel: Int, mix: Int) {
        let key = Send(channel: channel, mix: mix)
        guard levels[key] != nil, (-60...10).contains(db) || db == -.infinity else { return }
        levels[key] = db
        stop()
    }

    public func muted(_ channel: Int, mix: Int = 0) -> Bool {
        mutes.contains(Send(channel: channel, mix: channel == 0 ? mix : 0))
    }

    public func setMute(_ value: Bool, channel: Int, mix: Int = 0) {
        guard (0...32).contains(channel), Self.mixes.contains(mix) else { return }
        let key = Send(channel: channel, mix: channel == 0 ? mix : 0)
        if value { mutes.insert(key) } else { mutes.remove(key) }
        stop()
    }

    public func command(_ text: String, requestID: UUID = UUID()) -> String {
        let previous = context
        stop()
        switch RehearsalRequest.parse(text) {
        case .adjust(let target, let delta):
            return adjust(target, by: delta)
        case .followUp(let delta):
            guard let target = previous else { return "Which input and mix?" }
            return adjust(target, by: delta)
        case .undo:
            return undo()
        case .message(let reply):
            return reply
        }
    }

    private func adjust(_ target: Send, by delta: Double) -> String {
        guard let old = levels[target], old.isFinite else { return "That send is off." }
        guard delta != 0, abs(delta) <= (target.channel == 0 ? 1 : 2),
              (-60...10).contains(old + delta) else {
            return "Outside the rehearsal limit. Try a smaller change."
        }
        guard !muted(target.channel, mix: target.mix), !muted(0, mix: target.mix) else {
            return "That path is muted. No level change."
        }
        history.append((target, old))
        levels[target] = old + delta
        context = target
        return focus(target)
    }

    public func undo() -> String {
        stop()
        guard let (target, old) = history.popLast() else { return "Nothing to undo." }
        levels[target] = old
        return "Restored " + focus(target)
    }

    public func stop() {
        lastChannel = nil
        lastMix = nil
        context = nil
    }

    private func focus(_ target: Send) -> String {
        lastChannel = target.channel
        lastMix = target.mix
        let value = level(target.channel, mix: target.mix)
        let db = String(format: "%.1f", value).replacingOccurrences(of: "-", with: "−")
        let room = target.mix == 0 ? "" : " Room unchanged."
        return "\(name(target.channel)) → \(target.destination) · \(db) dB.\(room)"
    }
}

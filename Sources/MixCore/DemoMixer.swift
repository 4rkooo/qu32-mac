import Foundation

/// Isolated rehearsal state. There is deliberately no transport or live-desk reference here.
/// Mix 0 is LR. Other send keys are the first number printed on the mix button.
/// Channel 0 addresses that mix's master. All demo monitor and stream sends are pre-fader.
public final class DemoMixer {
    public private(set) var lastChannel: Int?
    public private(set) var lastMix: Int?
    public private(set) var lastGainRequest: Int?
    public var gainForGuidance: (Int) -> Double = { _ in 30 }
    public func invalidateHistory() { manualEdit() }

    private static let firstBank = ["Master", "Kick", "Snare", "Bass", "Main Keys",
                                    "Guitar", "Lead", "Vocal 2", "Pastor"]
    private static let mixes = [0, 1, 2, 3, 4, 5, 7, 9]
    private var levels: [Send: Double] = [:]
    private var mutes: Set<Send> = []
    private var context: Send?
    private enum Restore {
        case level(Send, Double)
        case mute(Int, Bool)
        case group(Int, Bool)
    }
    private var history: [Restore] = []
    public private(set) var groups = RehearsalGroups()
    public func setGroups(_ value: RehearsalGroups) {
        groups = value
        manualEdit()
    }
    private var manualOverride = false
    private var gainQuestion: Int?
    private var contextTime = 0.0
    private var requests: [UUID] = []
    private var recent: [(time: Double, target: Send, movement: Double)] = []
    private var now: Double { ProcessInfo.processInfo.systemUptime }

    private func manualEdit() {
        manualOverride = !history.isEmpty || manualOverride
        history.removeAll()
        stop()
    }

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
        manualEdit()
    }

    public func mutedByDCA(_ channel: Int) -> Bool {
        groups.mutedBy(channel) != nil
    }

    public func muted(_ channel: Int, mix: Int = 0) -> Bool {
        mutedByDCA(channel) || mutes.contains(Send(channel: channel, mix: channel == 0 ? mix : 0))
    }

    public func setMute(_ value: Bool, channel: Int, mix: Int = 0) {
        guard (0...32).contains(channel), Self.mixes.contains(mix) else { return }
        let key = Send(channel: channel, mix: channel == 0 ? mix : 0)
        if value { mutes.insert(key) } else { mutes.remove(key) }
        manualEdit()
    }

    public func command(_ text: String, requestID: UUID = UUID()) -> String {
        guard !requests.contains(requestID) else { return "Already handled. No repeat change." }
        requests.append(requestID)
        if requests.count > 128 { requests.removeFirst() }
        let fresh = now - contextTime < 15
        let previous = fresh ? context : nil
        let gain = fresh ? gainQuestion : nil
        stop()
        if let group = groups.request(text) {
            return changeGroup(group.slot, group.muted)
        }
        if let gain, let ch = RehearsalRequest.channel(text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)) {
            return explainGain(ch, amount: gain)
        }
        switch RehearsalRequest.parse(text) {
        case .adjust(let target, let delta):
            return adjust(target, by: delta)
        case .explainGain(let channel, let amount):
            return explainGain(channel, amount: amount)
        case .askGain(let amount):
            gainQuestion = amount
            contextTime = now
            return "Which input? Gain stays manual."
        case .mute(let channel, let state):
            return channel.map { changeMute($0, state) } ?? changeGroup(1, state)
        case .set(let target, let value):
            return adjust(target, by: value - level(target.channel, mix:target.mix))
        case .followUp(let delta):
            guard let target = previous else { return "Which input and mix?" }
            return adjust(target, by: delta)
        case .undo:
            return undo()
        case .checkPastor:
            return muted(8) ? "Pastor is muted. Say “Unmute Pastor” to change it." : "Pastor is unmuted. Check the selected destination."
        case .message(let reply):
            return reply
        }
    }

    private func explainGain(_ input: Int, amount: Int) -> String {
        lastChannel = input
        lastGainRequest = input
        let current = gainForGuidance(input)
        guard (-5...60).contains(current - Double(amount)) else {
            return "\(name(input)) · Outside the gain range. Gain stays manual."
        }
        let values = String(format: "%+.1f → %+.1f", current, current - Double(amount))
        return "\(name(input)) · Demo gain \(values) dB. Gain is manual. Nothing moved."
    }

    private func changeGroup(_ slot: Int, _ value: Bool, restoring: Bool = false) -> String {
        guard let group = groups.slots[slot] else { return "DCA is unassigned." }
        if !restoring && group.muted != value { history.append(.group(slot,group.muted)) }
        groups.setMuted(value, slot:slot)
        return group.name + " DCA" + (value ? " muted" : " unmuted") + " · all demo mixes."
    }

    private func changeMute(_ ch: Int, _ value: Bool, restoring: Bool = false) -> String {
        if let group = groups.mutedBy(ch), !value && !restoring {
            return group.name + " DCA is muted. The group stays muted."
        }
        let key = Send(channel:ch,mix:0)
        let old = mutes.contains(key)
        if value { mutes.insert(key) } else { mutes.remove(key) }
        lastChannel = ch
        if !restoring && old != value { history.append(.mute(ch,old)) }
        return name(ch) + (value ? " muted" : " unmuted") + " · all demo mixes."
    }

    private func permits(_ target: Send, _ delta: Double) -> Bool {
        let time = now
        recent.removeAll { time - $0.time >= 30 }
        var movements = [Int:Double]()
        for event in recent where event.target.mix == target.mix {
            movements[event.target.channel,default:0] += event.movement
        }
        movements[target.channel,default:0] += abs(delta)
        let master = movements[0,default:0]
        guard master <= 2, (1...32).allSatisfy({ master + movements[$0,default:0] <= 4 }) else { return false }
        recent.append((time,target,abs(delta)))
        return true
    }

    private func adjust(_ target: Send, by delta: Double, restoring: Bool = false) -> String {
        guard let old = levels[target], old.isFinite else { return "That send is off." }
        guard delta != 0, abs(delta) <= (target.channel == 0 ? 1 : 2),
              (-60...10).contains(old + delta) else {
            return "Outside the rehearsal limit. Try a smaller change."
        }
        guard !muted(target.channel, mix: target.mix), !muted(0, mix: target.mix) else {
            return "That path is muted. No level change."
        }
        guard permits(target,delta) else { return "30-second movement limit. Nothing moved." }
        if !restoring { history.append(.level(target,old)) }
        contextTime = now
        levels[target] = old + delta
        context = target
        return focus(target)
    }

    public func undo() -> String {
        stop()
        guard let action = history.last else {
            return manualOverride ? "Undo unavailable after a manual change." : "Nothing to undo."
        }
        switch action {
        case .level(let target,let old):
            let reply = adjust(target, by: old - levels[target]!, restoring:true)
            guard lastChannel != nil else { return reply }
            history.removeLast()
            return "Restored " + reply
        case .group(let slot,let value):
            history.removeLast()
            return "Restored " + changeGroup(slot,value,restoring:true)
        case .mute(let channel,let value):
            history.removeLast()
            return "Restored " + changeMute(channel,value,restoring:true)
        }
    }

    public func stop() {
        lastChannel = nil
        lastMix = nil
        lastGainRequest = nil
        context = nil
        gainQuestion = nil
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

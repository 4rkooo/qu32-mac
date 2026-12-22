/// Short-term line-check evidence only. No audio, names or commands are retained.
public struct SignalSummary: Equatable {
    public let peakHold: Double
    public let active: Bool
    public let repeatedPeaks: Bool
    public let crest: Double?
}

public struct SignalHistory {
    private struct Frame {
        let time: Double
        let peaks: [Double]
    }
    private var history = [Frame]()
    public init() {}

    public mutating func reset() { history.removeAll(keepingCapacity:true) }

    /// Called by the monitor after analysis, never on the audio callback.
    /// A long gap, time reversal or change of track count expires the previous source.
    public mutating func update(_ meters:[TrackMeter], at time:Double) -> [SignalSummary] {
        guard time.isFinite, meters.count == MeterWindow.trackCount else { reset(); return [] }
        if let last = history.last, time <= last.time || time-last.time > 0.3 { reset() }
        while let first = history.first, time-first.time >= 10 || history.count >= 256 {
            history.removeFirst()
        }
        let levels = meters.map(\.peakDB)
        history.append(Frame(time:time,peaks:levels))
        var hold = levels
        var hot = Array(repeating:0,count:levels.count)
        for frame in history {
            let recent = time - frame.time < 1
            for i in levels.indices {
                hold[i] = max(hold[i],frame.peaks[i])
                if recent && frame.peaks[i] >= -1 { hot[i] += 1 }
            }
        }
        return meters.indices.map { i in
            let active = levels[i] >= -60
            return SignalSummary(peakHold:hold[i],active:active,repeatedPeaks:hot[i] >= 3,
                                 crest:active ? max(0,levels[i]-meters[i].rmsDB) : nil)
        }
    }
}

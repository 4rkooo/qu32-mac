import Foundation

/// The same limits constrain both direct edits and the on-screen sliders.
@propertyWrapper
public struct ProcessorValue: Equatable {
    public let projectedValue: ClosedRange<Double>
    private var value: Double

    public init(wrappedValue: Double, _ range: ClosedRange<Double>) {
        precondition(range.contains(wrappedValue))
        projectedValue = range
        value = wrappedValue
    }

    public var wrappedValue: Double {
        get { value }
        set {
            guard newValue.isFinite else { return }
            value = min(projectedValue.upperBound, max(projectedValue.lowerBound, newValue))
        }
    }
}

public enum EQBand: Int, CaseIterable {
    case low, lowMid, highMid, high
}

public struct BellFilter: Equatable {
    @ProcessorValue(20...20_000) public var frequency = 100.0
    @ProcessorValue(-15...15) public var gain = 0.0
    @ProcessorValue((1.0/9)...1.5) public var width = 1.0  // octaves

    fileprivate init(_ hz: Double) { frequency = hz }

    /// Analog peaking filter preview with gain/2 at each edge of the chosen bandwidth.
    fileprivate func responseDB(_ hz: Double) -> Double {
        guard gain != 0 else { return 0 }
        let ratio = hz / frequency
        let upper = exp2(width / 2)
        let detune = (ratio - 1 / ratio) / (upper - 1 / upper)
        let amplitude = pow(10, gain / 20)
        return 10 * log10((detune * detune + amplitude) / (detune * detune + 1 / amplitude))
    }
}

/// Manual simulation only. Curves are idealized, with no signal processing or desk writes.
/// Range reference: Qu-32 v1.8 Chrome Technical Datasheet, pp. 5–6.
public struct InputProcessing: Equatable {
    public init() {}

    @ProcessorValue(-5...60) public var preampGain = 30.0
    @ProcessorValue(-24...24) public var digitalTrim = 0.0
    @ProcessorValue(-100...100) public var pan = 0.0
    public var polarityInverted = false

    public var highPassEnabled = false
    @ProcessorValue(20...2_000) public var highPassHz = 80.0
    public var eqEnabled = true
    private var filters = [100, 400, 2_000, 8_000].map(BellFilter.init)

    public subscript(band: EQBand) -> BellFilter {
        get { filters[band.rawValue] }
        set { filters[band.rawValue] = newValue }
    }

    public var gateEnabled = false
    @ProcessorValue(-72...18) public var gateThreshold = -36.0
    @ProcessorValue(0...60) public var gateDepth = 20.0
    @ProcessorValue(0.05...300) public var gateAttack = 1.0
    @ProcessorValue(10...5_000) public var gateHold = 100.0
    @ProcessorValue(10...1_000) public var gateRelease = 200.0

    public var compressorEnabled = false
    @ProcessorValue(-46...18) public var compressorThreshold = -12.0
    @ProcessorValue(1...20) public var compressorRatio = 3.0
    @ProcessorValue(0...18) public var makeupGain = 0.0
    @ProcessorValue(0.3...300) public var compressorAttack = 20.0
    @ProcessorValue(100...2_000) public var compressorRelease = 250.0

    /// Bell filters in series with a second-order Butterworth high-pass preview.
    public func responseDB(at frequency: Double) -> Double {
        guard frequency.isFinite, frequency > 0 else { return 0 }
        let hz = min(20_000, max(20, frequency))
        let hp = highPassEnabled ? -10 * log10(1 + pow(highPassHz / hz, 4)) : 0
        return eqEnabled ? filters.reduce(hp) { $0 + $1.responseDB(hz) } : hp
    }

    /// Steady-state transfer curves omit attack, hold and release transients.
    public func gatedDB(_ input: Double) -> Double {
        gateEnabled && input < gateThreshold ? input - gateDepth : input
    }

    public func compressedDB(_ input: Double) -> Double {
        guard compressorEnabled else { return input }
        let above = max(0, input - compressorThreshold)
        return input - above + above / compressorRatio + makeupGain
    }
}

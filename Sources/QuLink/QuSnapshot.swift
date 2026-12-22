/// Last values received from a single Qu-32 session. Missing dictionary keys mean
/// unknown. Inputs use 1...32, mixes use 1,2,3,4,5,7,9 and main LR uses 0.
/// Levels are expressed in dB. Off is -infinity. Values between the documented
/// fader anchors are estimates. Never use them as input to a hardware write.
public struct QuSnapshot: Equatable {
    public internal(set) var status = "Disconnected"
    public internal(set) var error: String?
    public internal(set) var isConnecting = false
    public internal(set) var isSynced = false
    public internal(set) var firmware: String?
    public internal(set) var midiChannel: Int?
    public internal(set) var names: [Int: String] = [:]
    public internal(set) var paths: [Int: QuInputPath] = [:]
    public internal(set) var mutes: [Int: Bool] = [:]
    public internal(set) var rawFaders: [Int: UInt8] = [:]
    public internal(set) var faders: [Int: Double] = [:]
    public internal(set) var sends: [Int: [Int: Double]] = [:]
    public internal(set) var postCompressorMeters: [Int: Double] = [:]
    public internal(set) var gainReductionMeters: [Int: Double] = [:]
    public internal(set) var masterMeters: [Int: Double] = [:]
    /// Post-preamp input meters, distinct from USB track number or fader position.
    public internal(set) var meters: [Int: Double] = [:]
    public internal(set) var masters: [Int: Double] = [:]
    public internal(set) var masterMutes: [Int: Bool] = [:]
    public internal(set) var masterNames: [Int: String] = [:]

    public init() {}
}

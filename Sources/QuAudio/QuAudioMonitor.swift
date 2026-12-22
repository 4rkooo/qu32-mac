import Foundation

public struct QuAudioDevice: Identifiable, Equatable {
    public let uid: String
    public let name: String
    public let channels: Int
    public var id: String { uid }

    public init?(uid: String, name: String, channels: Int, sampleRate: Double, isUSB: Bool) {
        guard isUSB, channels == MeterWindow.trackCount, sampleRate == 48_000,
              Self.matches(name, uid: uid) else { return nil }
        self.uid = uid
        self.name = name
        self.channels = channels
    }

    public static func matches(_ name: String, uid: String) -> Bool {
        !uid.isEmpty && name.range(of: #"(?i)\bqu[ _-]?32\b"#, options: .regularExpression) != nil
    }
}

public struct AudioSnapshot {
    public internal(set) var devices: [QuAudioDevice] = []
    /// The device selected when requesting access. Stop cancels this request.
    public internal(set) var pendingUID: String?
    public internal(set) var activeUID: String?
    public internal(set) var status = "USB idle"
    public internal(set) var summaries: [SignalSummary] = []
    public internal(set) var meters: [TrackMeter] = []
    public init() {}
}

public protocol AudioInputDriver {
    func devices() -> [QuAudioDevice]
    func authorize(_ completion: @escaping (Bool) -> Void)
    func open(_ input: QuAudioDevice, window: MeterWindow) throws -> AudioInputStream
}

public protocol AudioInputStream: AnyObject {
    func close()
}

/// All calls and results use the main queue. Only explicit start opens an input.
/// Device changes and late permission completions never auto-reconnect.
public final class QuAudioMonitor {
    public var onUpdate: ((AudioSnapshot) -> Void)?
    private let driver: AudioInputDriver
    private let analysis = DispatchQueue(label: "QuAudio.measure", qos: .userInitiated)
    private var state = AudioSnapshot()
    private var stream: AudioInputStream?
    private var timer: DispatchSourceTimer?
    private var generation = 0
    private var lastPacket = 0.0
    private var lastDeviceCheck = 0.0
    private var measuring = false
    private var history = SignalHistory()

    public func clearPeaks() {
        dispatchPrecondition(condition: .onQueue(.main))
        history.reset()
        state.summaries = []
        publish()
    }

    public init(driver: AudioInputDriver) { self.driver = driver }

    deinit {
        timer?.cancel()
        stream?.close()
    }

    public func refresh() {
        dispatchPrecondition(condition: .onQueue(.main))
        state.devices = driver.devices()
        if let selected = state.activeUID ?? state.pendingUID {
            guard state.devices.contains(where: { $0.uid == selected }) else {
                finish("Qu-32 disconnected")
                return
            }
        } else {
            state.status = state.devices.isEmpty ? "No Qu-32 USB input" : "Choose a USB input"
        }
        publish()
    }

    public func start(uid: String) {
        dispatchPrecondition(condition: .onQueue(.main))
        reset()
        state.devices = driver.devices()
        guard let selected = state.devices.first(where: { $0.uid == uid }) else {
            finish("Selected Qu-32 unavailable")
            return
        }
        let token = generation
        state.pendingUID = selected.uid
        state.status = "Waiting for microphone access"
        publish()
        driver.authorize { [weak self] allowed in
            DispatchQueue.main.async {
                guard let self, token == self.generation, self.state.pendingUID == selected.uid else { return }
                guard allowed else {
                    self.finish("Microphone permission denied")
                    return
                }
                self.begin(selected, token: token)
            }
        }
    }

    public func stop() {
        dispatchPrecondition(condition: .onQueue(.main))
        finish("USB stopped")
    }

    private func begin(_ device: QuAudioDevice, token: Int) {
        state.pendingUID = nil
        state.devices = driver.devices()
        guard state.devices.contains(device) else {
            finish("Qu-32 disconnected")
            return
        }
        let window = MeterWindow()
        do {
            stream = try driver.open(device, window: window)
        } catch {
            finish("USB unavailable: \(error.localizedDescription)")
            return
        }
        state.activeUID = device.uid
        state.status = "Waiting for 32 USB tracks"
        lastPacket = ProcessInfo.processInfo.systemUptime
        lastDeviceCheck = lastPacket

        // Only one analysis job may run at once, even if the UI stalls.
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now(), repeating: .milliseconds(50), leeway: .milliseconds(5))
        timer.setEventHandler { [weak self] in
            guard let self, self.generation == token, !self.measuring else { return }
            self.measuring = true
            self.analysis.async { [weak self] in
                let levels = window.consume()
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.generation == token else { return }
                    self.measuring = false
                    self.update(levels)
                }
            }
        }
        self.timer = timer
        timer.resume()
        publish()
    }

    private func update(_ meters: [TrackMeter]) {
        let now = ProcessInfo.processInfo.systemUptime
        if now - lastDeviceCheck >= 1 {
            lastDeviceCheck = now
            state.devices = driver.devices()
            guard state.devices.contains(where: { $0.uid == state.activeUID }) else {
                finish("Qu-32 disconnected")
                return
            }
        }
        if !meters.isEmpty {
            lastPacket = now
            state.status = "32 tracks · 48 kHz"
            state.meters = meters
            state.summaries = history.update(meters,at:now)
        } else if now - lastPacket > 1.5 {
            finish("USB audio stopped. Check connection.")
            return
        } else if now - lastPacket > 0.3 {
            state.status = "USB signal unavailable"
            history.reset()
            state.summaries = []
            state.meters = []
        } else {
            return
        }
        publish()
    }

    private func reset() {
        generation &+= 1
        timer?.cancel()
        timer = nil
        stream?.close()
        stream = nil
        measuring = false
        state.pendingUID = nil
        state.activeUID = nil
        history.reset()
        state.summaries = []
        state.meters = []
    }

    private func publish() { onUpdate?(state) }
    private func finish(_ message: String) {
        reset()
        state.status = message
        publish()
    }
}

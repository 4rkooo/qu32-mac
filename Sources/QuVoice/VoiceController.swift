import Combine
import CoreAudio
import Foundation

public struct VoiceDevice: Identifiable, Equatable {
    public let uid: String
    public let name: String
    public var id: String { uid }

    @_spi(Testing)
    public init?(uid: String, name: String, channels: Int, transport: UInt32) {
        // Restrict choices to physical mono or stereo inputs. Never select the system
        // default, a DAW loopback, or the interface carrying the musical performance.
        let transports = [kAudioDeviceTransportTypeBuiltIn, kAudioDeviceTransportTypeUSB,
                          kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE]
        let identity = (name + " " + uid).lowercased()
        let unsafe = ["loopback", "loop back", "blackhole", "soundflower", "virtual",
                      "aggregate", "mixer", "qu-32", "qu 32", "qu32", "qu_32", "allen & heath"]
        guard !uid.isEmpty, !name.isEmpty, (1...2).contains(channels), transports.contains(transport),
              !unsafe.contains(where: identity.contains) else { return nil }
        self.uid = uid
        self.name = name
    }
}

@_spi(Testing)
public enum VoiceEvent {
    case listening
    case final(String)
    case failed(String)
}

@_spi(Testing)
public protocol VoiceStream: AnyObject {
    func start()
    func finish()
    func cancel()
}

@_spi(Testing)
public protocol VoiceDriver {
    var offlineAvailable: Bool { get }
    func devices() -> [VoiceDevice]
    func requestSpeech(_ completion: @escaping (Bool) -> Void)
    func requestMicrophone(_ completion: @escaping (Bool) -> Void)
    func makeStream(uid: String, receive: @escaping (VoiceEvent) -> Void) -> VoiceStream
}

/// All state and driver replies are serialized on the main queue. A single press
/// owns its grants, capture, and final transcript. No transcript is held for retry.
public final class VoiceController: ObservableObject {
    @Published public private(set) var devices: [VoiceDevice] = []
    @Published public private(set) var selectedUID = ""
    @Published public private(set) var status = "Select a command microphone"
    public var isBusy: Bool { phase != .idle }
    public var isListening: Bool { phase == .listening }
    public var onFinal: ((String) -> Void)?

    private enum Phase { case idle, speechAccess, micAccess, starting, listening, finishing }
    @Published private var phase = Phase.idle
    private let driver: VoiceDriver
    private let timeout: TimeInterval
    private var deadline: Timer?
    private var stream: VoiceStream?
    private var generation = UUID()

    @_spi(Testing)
    public init(driver: VoiceDriver, timeout: TimeInterval = 12) {
        self.driver = driver
        self.timeout = timeout
    }

    deinit {
        deadline?.invalidate()
        stream?.cancel()
    }

    public func refresh() {
        dispatchPrecondition(condition: .onQueue(.main))
        devices = driver.devices()
        if !selectedUID.isEmpty && !devices.contains(where: { $0.uid == selectedUID }) {
            selectedUID = ""
            stop("Command mic disconnected. Select a mic.")
        } else if !isBusy {
            status = devices.isEmpty ? "No supported mic found. Try typing." :
                     selectedUID.isEmpty ? "Select a command microphone" : "Hold to talk"
        }
    }

    public func select(uid: String) {
        dispatchPrecondition(condition: .onQueue(.main))
        guard uid != selectedUID else { return }
        cancel()
        selectedUID = devices.contains { $0.uid == uid } ? uid : ""
        status = selectedUID.isEmpty ? "Select a command microphone" : "Hold to talk"
    }

    public func begin() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard !isBusy else { return }
        refresh()
        guard !selectedUID.isEmpty else { return }
        guard driver.offlineAvailable else {
            status = "English offline recognition unavailable. Use typing."
            return
        }
        let token = generation
        phase = .speechAccess
        status = "Checking speech access…"
        armTimer(seconds: timeout)
        driver.requestSpeech { [weak self] allowed in
            guard let self, token == self.generation, self.phase == .speechAccess else { return }
            guard allowed else { self.stop("Speech access denied. Check System Settings."); return }
            self.phase = .micAccess
            self.status = "Checking microphone access…"
            self.driver.requestMicrophone { [weak self] allowed in
                guard let self, token == self.generation, self.phase == .micAccess else { return }
                guard allowed else { self.stop("Microphone access denied. Check System Settings."); return }
                self.refresh()
                guard token == self.generation else { return }
                guard self.driver.offlineAvailable else {
                    self.stop("English offline recognition unavailable. Use typing.")
                    return
                }
                self.phase = .starting
                self.status = "Starting microphone…"
                self.stream = self.driver.makeStream(uid: self.selectedUID) { [weak self] event in
                    guard let self, token == self.generation else { return }
                    self.receive(event)
                }
                self.stream?.start()
            }
        }
    }

    public func end() {
        dispatchPrecondition(condition: .onQueue(.main))
        switch phase {
        case .listening:
            phase = .finishing
            status = "Transcribing on this Mac…"
            armTimer(seconds: min(6, timeout))
            stream?.finish()
        case .speechAccess, .micAccess, .starting:
            stop("Released before ready. Hold again to speak.")
        case .idle, .finishing: break
        }
    }

    public func cancel() {
        dispatchPrecondition(condition: .onQueue(.main))
        if isBusy { stop("Voice cancelled") }
    }

    private func receive(_ event: VoiceEvent) {
        dispatchPrecondition(condition: .onQueue(.main))
        switch event {
        case .listening:
            guard phase == .starting else { return }
            phase = .listening
            status = "Listening… Release to send."
        case .failed(let message):
            stop(message)
        case .final(let raw):
            guard phase == .finishing else {
                stop("Speech ended early. Try again.")
                return
            }
            refresh()
            guard !selectedUID.isEmpty else { return }
            let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { stop("No speech detected."); return }
            stop("Hold to talk")
            onFinal?(text)
        }
    }

    private func armTimer(seconds: TimeInterval) {
        deadline?.invalidate()
        let timer = Timer(timeInterval: seconds, repeats: false) { [weak self] _ in
            self?.stop("Voice timed out. Try again.")
        }
        deadline = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func stop(_ message: String) {
        generation = UUID()
        deadline?.invalidate()
        deadline = nil
        stream?.cancel()
        stream = nil
        phase = .idle
        status = message
    }
}

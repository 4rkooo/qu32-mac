import AVFoundation
import Speech

public extension VoiceController {
    convenience init() { self.init(driver: MacVoice()) }

    @_spi(Testing)
    static func offlineRequest() -> SFSpeechAudioBufferRecognitionRequest {
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = false
        request.taskHint = .dictation
        request.contextualStrings = ["Main Keys", "Mix 2", "Main LR", "drummer", "livestream", "decibels"]
        return request
    }
}

private extension VoiceDevice {
    init?(_ device: AVCaptureDevice) {
        guard device.isConnected, !device.isSuspended, device.hasMediaType(.audio),
              let format = CMAudioFormatDescriptionGetStreamBasicDescription(device.activeFormat.formatDescription)
        else { return nil }
        self.init(uid: device.uniqueID, name: device.localizedName,
                  channels: Int(format.pointee.mChannelsPerFrame),
                  transport: UInt32(bitPattern: device.transportType))
    }
}

private final class MacVoice: VoiceDriver {
    // Share the capture queue between presses so one session stops before another starts.
    private let queue = DispatchQueue(label: "QuVoice.capture", qos: .userInitiated)
    private lazy var recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))

    var offlineAvailable: Bool { recognizer?.supportsOnDeviceRecognition == true }

    func devices() -> [VoiceDevice] {
        let types: [AVCaptureDevice.DeviceType]
        if #available(macOS 14.0, *) { types = [.microphone, .external] }
        else { types = [.builtInMicrophone, .externalUnknown] }
        let list = AVCaptureDevice.DiscoverySession(deviceTypes: types, mediaType: .audio,
                                                    position: .unspecified)
        return list.devices.compactMap(VoiceDevice.init)
    }

    func requestSpeech(_ completion: @escaping (Bool) -> Void) {
        let status = SFSpeechRecognizer.authorizationStatus()
        guard status == .notDetermined else { completion(status == .authorized); return }
        SFSpeechRecognizer.requestAuthorization { result in
            DispatchQueue.main.async { completion(result == .authorized) }
        }
    }

    func requestMicrophone(_ completion: @escaping (Bool) -> Void) {
        let status = AVCaptureDevice.authorizationStatus(for: .audio)
        guard status == .notDetermined else { completion(status == .authorized); return }
        AVCaptureDevice.requestAccess(for: .audio) { allowed in
            DispatchQueue.main.async { completion(allowed) }
        }
    }

    func makeStream(uid: String, receive: @escaping (VoiceEvent) -> Void) -> VoiceStream {
        MacStream(uid: uid, recognizer: recognizer, queue: queue, receive: receive)
    }
}

/// Capture session setup and teardown run on a dedicated queue. Only audio from
/// the one checked input is appended, with no default-device tap or audio output.
private final class MacStream: NSObject, VoiceStream, AVCaptureAudioDataOutputSampleBufferDelegate {
    private let uid: String
    private let recognizer: SFSpeechRecognizer?
    private let queue: DispatchQueue
    private let receive: (VoiceEvent) -> Void
    private let request = VoiceController.offlineRequest()
    private var task: SFSpeechRecognitionTask?  // main queue
    private var session: AVCaptureSession?      // capture queue
    private var observers: [NSObjectProtocol] = []
    private let samples = DispatchQueue(label: "QuVoice.samples", qos: .userInitiated)
    private let gate = NSLock()
    private var accepting = true
    private var announced = false

    init(uid: String, recognizer: SFSpeechRecognizer?, queue: DispatchQueue, receive: @escaping (VoiceEvent) -> Void) {
        self.uid = uid
        self.recognizer = recognizer
        self.queue = queue
        self.receive = receive
    }

    func start() {
        guard let recognizer, recognizer.supportsOnDeviceRecognition, recognizer.isAvailable,
              request.requiresOnDeviceRecognition else {
            receive(.failed("On-device English unavailable. Try typing."))
            return
        }
        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            if error != nil { self?.report(.failed("Couldn’t recognize speech locally. Try again.")) }
            else if let result, result.isFinal { self?.report(.final(result.bestTranscription.formattedString)) }
        }
        queue.async { self.openInput() }
    }

    private func report(_ event: VoiceEvent) {
        DispatchQueue.main.async { [weak self] in self?.receive(event) }
    }

    private func openInput() {
        guard gate.withLock({ accepting }) else { return }
        guard let device = AVCaptureDevice(uniqueID: uid), VoiceDevice(device)?.uid == uid,
              let input = try? AVCaptureDeviceInput(device: device) else {
            report(.failed("Selected microphone unavailable. Refresh and retry."))
            return
        }
        let session = AVCaptureSession()
        let output = AVCaptureAudioDataOutput()
        let format = request.nativeAudioFormat
        guard format.sampleRate > 0, format.channelCount == 1, session.canAddInput(input) else {
            report(.failed("Unsupported microphone format. Try another mic."))
            return
        }
        session.addInput(input)
        guard session.canAddOutput(output) else {
            report(.failed("Microphone unavailable. Try another mic."))
            return
        }
        output.audioSettings = format.settings
        output.setSampleBufferDelegate(self, queue: samples)
        session.addOutput(output)
        self.session = session
        observe(.AVCaptureDeviceWasDisconnected, device)
        observe(.AVCaptureSessionRuntimeError, session)
        observe(.AVCaptureSessionWasInterrupted, session)
        guard gate.withLock({ accepting }) else { return }
        session.startRunning()
        if !session.isRunning { report(.failed("Microphone failed to start.")) }
    }

    private func observe(_ name: Notification.Name, _ object: AnyObject) {
        observers.append(NotificationCenter.default.addObserver(forName: name, object: object, queue: nil) {
            [weak self] _ in self?.report(.failed("Microphone interrupted. Refresh and retry."))
        })
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        gate.withLock {
            guard accepting, CMSampleBufferDataIsReady(sampleBuffer) else { return }
            request.appendAudioSampleBuffer(sampleBuffer)
            if !announced {
                announced = true
                report(.listening)
            }
        }
    }

    func finish() {
        // Close the gate synchronously before requesting the final transcript.
        gate.withLock { accepting = false }
        request.endAudio()
        queue.async { self.closeInput() }
    }

    func cancel() {
        gate.withLock { accepting = false }
        task?.cancel()
        task = nil
        queue.async { self.closeInput() }
    }

    private func closeInput() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
        session?.stopRunning()
        session = nil
    }
}

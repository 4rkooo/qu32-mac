import Foundation
import CoreAudio
import Speech
@_spi(Testing) import QuVoice

private var count = 0
private var failures = 0
private func check(_ ok: Bool, _ description: String) {
    count += 1
    if !ok {
        print("FAIL • \(description)")
        failures += 1
    }
}
private func device(_ uid: String = "mic", _ name: String = "Desk mic",
                    _ channels: Int = 1, _ transport: UInt32 = kAudioDeviceTransportTypeUSB) -> VoiceDevice? {
    VoiceDevice(uid: uid, name: name, channels: channels, transport: transport)
}
private final class FakeVoice: VoiceDriver {
    var inputs: [VoiceDevice] = [device()!, device("other", "Other mic")!]
    var offlineAvailable = true
    var refreshes = 0
    var speech: [((Bool) -> Void)] = []
    var microphone: [((Bool) -> Void)] = []
    var streams: [FakeStream] = []
    func devices() -> [VoiceDevice] { refreshes += 1; return inputs }
    func requestSpeech(_ completion: @escaping (Bool) -> Void) { speech.append(completion) }
    func requestMicrophone(_ completion: @escaping (Bool) -> Void) { microphone.append(completion) }
    func makeStream(uid: String, receive: @escaping (VoiceEvent) -> Void) -> VoiceStream {
        let stream = FakeStream(uid, receive)
        streams.append(stream)
        return stream
    }
}
private final class FakeStream: VoiceStream {
    let uid: String
    let send: (VoiceEvent) -> Void
    var starts = 0
    var finishes = 0
    var stops = 0
    init(_ uid: String, _ send: @escaping (VoiceEvent) -> Void) {
        self.uid = uid
        self.send = send
    }
    func start() { starts += 1 }
    func finish() { finishes += 1 }
    func cancel() { stops += 1 }
}
private func ready(_ driver: FakeVoice, timeout: TimeInterval = 12) -> VoiceController {
    let voice = VoiceController(driver: driver, timeout: timeout)
    voice.refresh()
    voice.select(uid: "mic")
    return voice
}
private func press(_ voice: VoiceController, _ driver: FakeVoice) -> FakeStream? {
    voice.begin()
    driver.speech.last?(true)
    driver.microphone.last?(true)
    driver.streams.last?.send(.listening)
    return driver.streams.last
}
check(device() != nil, "Explicit physical USB microphone accepted")
check(device("built-in", "MacBook Microphone", 1, kAudioDeviceTransportTypeBuiltIn) != nil, "Built-in mic accepted")
check(device("", "Microphone") == nil, "Empty UID rejected")
check(device("mix", "QU-32", 2) == nil && device("desk", "Allen & Heath Qu 32", 1) == nil, "Mixer inputs rejected")
check(device("other", "Loopback Audio") == nil, "Loopback audio rejected")
check(device("mic", "Virtual Mic", 1, kAudioDeviceTransportTypeVirtual) == nil, "Virtual input rejected")
check(device("mic", "Mic", 2, kAudioDeviceTransportTypeAggregate) == nil, "Aggregate input rejected")
check(device("mic", "Mic", 3) == nil && device("mic", "Mic", 0) == nil, "Only mono or stereo mics accepted")

do {
    let driver = FakeVoice()
    let voice = VoiceController(driver: driver)
    check(!voice.isBusy && !voice.isListening && driver.refreshes == 0, "Startup does not probe hardware")
    voice.refresh()
    check(voice.selectedUID.isEmpty && voice.devices.count == 2, "Discovery does not select a default")
    voice.begin()
    voice.select(uid: "missing")
    voice.begin()
    check(driver.speech.isEmpty && driver.microphone.isEmpty, "No access requests without a valid choice")
    voice.select(uid: "mic")
    driver.offlineAvailable = false
    voice.begin()
    check(!voice.isBusy && voice.status.contains("offline") && driver.speech.isEmpty, "No cloud fallback")
    driver.offlineAvailable = true
    voice.begin()
    voice.begin()
    check(voice.isBusy && driver.speech.count == 1 && driver.microphone.isEmpty, "Single permission request per hold")
    driver.speech.last?(false)
    check(!voice.isBusy && driver.microphone.isEmpty, "Speech permission denial cannot open the microphone")
    voice.begin()
    driver.speech.last?(true)
    driver.microphone.last?(false)
    check(!voice.isBusy && driver.streams.isEmpty, "Mic permission denial never starts audio")
}
do {
    let driver = FakeVoice()
    let voice = ready(driver)
    voice.begin()
    voice.end()
    driver.speech.last?(true)
    check(!voice.isBusy && driver.microphone.isEmpty, "Release discards late speech authorization")
    voice.begin()
    driver.speech.last?(true)
    voice.cancel()
    driver.microphone.last?(true)
    check(!voice.isBusy && driver.streams.isEmpty, "Stop discards late microphone authorization")
    voice.begin()
    driver.speech.last?(true)
    driver.inputs = []
    driver.microphone.last?(true)
    check(!voice.isBusy && voice.selectedUID.isEmpty && driver.streams.isEmpty, "Unplug during authorization")
}
do {
    let driver = FakeVoice()
    let voice = ready(driver)
    var messages = [String]()
    voice.onFinal = { messages.append($0) }
    let first = press(voice, driver)
    check(voice.isListening && voice.isBusy && first?.uid == "mic" && first?.starts == 1, "Use only the selected UID")
    voice.end()
    voice.end()
    voice.begin()
    check(!voice.isListening && voice.isBusy && first?.finishes == 1 && driver.streams.count == 1, "Release ends once before finalization")
    first?.send(.final("  More keys in mix two  "))
    first?.send(.final("Mute band"))
    check(!voice.isBusy && first?.stops == 1 && messages == ["More keys in mix two"], "One final per release")
    let second = press(voice, driver)
    voice.end()
    voice.cancel()
    let third = press(voice, driver)
    voice.end()
    second?.send(.final("Mute band"))
    check(messages.count == 1 && voice.isBusy, "Late final from cancelled press cannot win")
    third?.send(.final(" "))
    check(messages.count == 1 && !voice.isBusy, "No empty submission")
    let early = press(voice, driver)
    early?.send(.final("Mute kick"))
    voice.end()
    check(messages.count == 1 && !voice.isBusy, "No truncated command before release")
    let lost = press(voice, driver)
    driver.inputs.removeFirst()
    voice.refresh()
    lost?.send(.final("Mute band"))
    check(!voice.isBusy && lost?.stops == 1 && voice.selectedUID.isEmpty && messages.count == 1, "Unplug cancels instead of switching input")
}
do {
    let driver = FakeVoice()
    let voice = ready(driver)
    var count = 0
    voice.onFinal = { _ in count += 1 }
    let original = press(voice, driver)
    voice.select(uid: "other")
    original?.send(.final("Mute band"))
    check(voice.selectedUID == "other" && !voice.isBusy && count == 0, "Changing UIDs cancels the session")
    let stream = press(voice, driver)
    stream?.send(.failed("Input unavailable"))
    check(!voice.isBusy && voice.status == "Input unavailable" && stream?.stops == 1, "Runtime error stops capture")
    let pending = press(voice, driver)
    voice.end()
    driver.inputs = []
    pending?.send(.final("Mute keys"))
    check(count == 0 && !voice.isBusy, "Recheck selected input on final")
}
do {
    let driver = FakeVoice()
    let voice = ready(driver, timeout: 0.02)
    let stream = press(voice, driver)
    RunLoop.main.run(until: Date().addingTimeInterval(0.08))
    check(!voice.isBusy && stream?.stops == 1, "Timeout stops an abandoned hold")
}
do {
    // Construct a request without connecting to Speech, opening a mic or asking for permissions.
    let request = VoiceController.offlineRequest()
    check(request.requiresOnDeviceRecognition, "Speech may never fall back to the network")
    check(!request.shouldReportPartialResults, "Only terminal transcripts")
    check(request.taskHint == .dictation, "Natural English utterances")
    let driver = FakeVoice()
    let voice = ready(driver)
    voice.begin()
    driver.speech.last?(true)
    driver.offlineAvailable = false
    driver.microphone.last?(true)
    check(driver.streams.isEmpty && !voice.isBusy, "Local capability lost during access requests")
    driver.offlineAvailable = true
    voice.begin()
    driver.speech.last?(true)
    driver.microphone.last?(true)
    voice.end()
    driver.streams.last?.send(.listening)
    check(!voice.isBusy && driver.streams.last?.stops == 1, "Release cancels delayed start")
}
if failures > 0 { print("QuVoice failed \(failures) of \(count) checks"); exit(1) }
print("QuVoice passed \(count) checks using fakes")

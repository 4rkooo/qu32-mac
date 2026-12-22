import SwiftUI
import DeskKit
import QuAudio
import MixCore
import CoreAudio
@_spi(Testing) import QuVoice

private struct NoCapture: VoiceDriver {
    let offlineAvailable = true
    func devices() -> [VoiceDevice] { [] }
    func requestSpeech(_ completion: @escaping (Bool) -> Void) { fatalError("Unexpected access") }
    func requestMicrophone(_ completion: @escaping (Bool) -> Void) { fatalError("Unexpected access") }
    func makeStream(uid: String, receive: @escaping (VoiceEvent) -> Void) -> VoiceStream {
        fatalError("Render must never open a microphone")
    }
}

/// Exercise the real analyzer and meter grid with a known, synthetic input.
private final class SyntheticUSB: AudioInputDriver, AudioInputStream {
    private var timer: Timer?

    func devices() -> [QuAudioDevice] {
        [QuAudioDevice(uid: "synthetic", name: "Qu-32 • Synthetic test signal",
                       channels: 32, sampleRate: 48_000, isUSB: true)!]
    }

    func authorize(_ completion: @escaping (Bool) -> Void) { completion(true) }

    func open(_ input: QuAudioDevice, window: MeterWindow) throws -> AudioInputStream {
        let samples = (0..<512).flatMap { frame -> [Float] in
            (0..<32).map { ch in
                let amplitude = pow(10.0, -Double((ch * 13) % 45 + 2) / 20)
                return Float(amplitude * sin(Double(frame) * .pi / 16))
            }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 0.02, repeats: true) { _ in
            samples.withUnsafeBufferPointer { _ = window.append(interleaved: $0) }
        }
        return self
    }

    func close() { timer?.invalidate(); timer = nil }
}

@main
struct WindowPreview {
    @MainActor static func main() throws {
        // Only synthetic data. No connection, device discovery or microphone permission.
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        app.appearance = NSAppearance(named: .darkAqua)
        let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let model = WindowModel(inputDriver: SyntheticUSB(), voice:VoiceController(driver:NoCapture()))
        let window = DeskWindow(model: model)
        func capture(_ name: String, _ width: CGFloat, _ height: CGFloat) throws {
            let size = NSSize(width: width, height: height)
            window.setContentSize(size)
            let view = window.contentView!
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
            view.layoutSubtreeIfNeeded()
            let rect = view.bounds
            precondition(abs(rect.width-width)<1 && abs(rect.height-height)<1)
            guard let image = view.bitmapImageRepForCachingDisplay(in: rect) else { fatalError("Cannot allocate bitmap") }
            view.cacheDisplay(in: rect, to: image)
            let data = image.representation(using: .png, properties: [:])!
            precondition(data.count > 7000, "Unexpected blank image")
            try data.write(to: output.appendingPathComponent(name + ".png"))
            print("Captured",name, image.pixelsWide, image.pixelsHigh)
        }
        try capture("Room", 1110, 690)
        model.ask("Give the drummer a little more Main Keys")
        precondition(model.strip(4).db == -9.5)
        try capture("Mixer", 1110, 690)
        window.toggleWidth()
        precondition(window.contentView!.frame.width < 800)
        try capture("Side window", 510, 670)
        window.toggleWidth()
        precondition(window.contentView!.frame.width >= 800)
        model.show(.processing)
        var input = model.processing
        input.highPassEnabled = true
        input[.low].gain = 2
        input[.lowMid].gain = -4
        input[.highMid].gain = 3
        input[.high].gain = 1.5
        model.updateProcessing(input)
        try capture("EQ",1110,700)
        model.ask("Lower Main Keys input gain by 5 dB")
        precondition(model.startAtInput && model.processing.preampGain == 30)
        try capture("Preamp",490,600)
        var church = ChurchProfile(name: "Sunday rehearsal")
        church.inputs[4] = ProfileEntry(nickname:"Grand Piano", observedName:"Main Keys",usbTrack:14)
        church.mixes[2] = ProfileEntry(nickname:"Stage Left", observedName:"Drummer")
        try model.apply(profile:church)
        model.show(.profile)
        try capture("Profile",1110,700)
        try capture("ProfileCompact",490,600)
        model.show(.groups)
        try capture("Groups",1110,700)
        try capture("GroupsCompact",490,600)
        model.show(.history)
        try capture("History",510,650)
        model.show(.voice)
        try capture("Voice",945,680)
        model.pick(mode: .monitor)
        try capture("Read only", 510, 640)
        model.show(.path)
        try capture("Path", 510, 650)
        model.show(.check)
        try capture("Check", 1110, 700)
        model.pick(mode: .usb)
        model.startAudio()
        try capture("USB meters", 1110, 720)
        precondition(model.audio.meters.count == 32)
        precondition(abs(model.audio.meters[0].peakDB + 2) < 0.01)
        model.pick(mode: .rehearsal)
        precondition(model.audio.activeUID == "synthetic")
        model.stopAudio()
        precondition(model.audio.meters.isEmpty)
        precondition(model.strip(4).db == -9.5)
    }
}

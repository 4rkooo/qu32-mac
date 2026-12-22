import Foundation
import CoreAudio
import QuAudio

private var failures = 0
private var checks = 0
private func check(_ test: @autoclosure () -> Bool, _ description: String) {
    checks += 1
    if !test() {
        failures += 1
        print("FAIL: \(description)")
    }
}
private func close(_ actual: Double, _ expected: Double) -> Bool {
    abs(actual - expected) < 0.001
}

private func testMetering() {
    let meter = MeterWindow(capacityFrames: 4)
    check(meter.consume().isEmpty, "before the first buffer there are no measured tracks")
    var samples = [Float](repeating: 0, count: 32 * 4)
    for frame in 0..<4 {
        samples[frame * 32] = -0.5
        samples[frame * 32 + 16] = 0.25
        samples[frame * 32 + 31] = frame == 3 ? -1 : 0
    }
    func submit(_ data: [Float]) -> Bool {
        data.withUnsafeBufferPointer { meter.append(interleaved: $0) }
    }
    check(!submit([0]), "reject incomplete interleaved frames")
    check(!submit([]), "reject empty packets")
    check(submit(Array(samples.prefix(32))), "accept first short packet")
    check(submit(Array(samples.dropFirst(32))), "accept a second packet of a different size")
    check(!submit([Float](repeating: 0, count: 32)), "bounded callback storage never overwrites a full window")
    let result = meter.consume()
    check(result.count == 32, "all 32 USB tracks, including 25-32, have independent meters")
    if result.count == 32 {
        check(close(result[0].peakDB, -6.0206), "peak uses absolute amplitude")
        check(close(result[0].rmsDB, -6.0206), "constant signal has matching peak and RMS")
        check(close(result[16].peakDB, -12.0412), "USB track 17 is a physical stream index")
        check(result[17].peakDB == -120 && result[17].rmsDB == -120, "silent track floor is finite")
        check(close(result[31].peakDB, 0), "track 32 transient reaches full scale")
        check(close(result[31].rmsDB, -6.0206), "RMS correctly weights unequally sized packets")
    }
    check(meter.consume().isEmpty, "no old window reported twice")
    samples = .init(repeating: 0, count: 32)
    samples[0] = .nan
    samples[1] = .infinity
    samples[2] = 1.25
    check(submit(samples), "fresh window accepts a new packet")
    let fresh = meter.consume()
    check(fresh.allSatisfy { $0.peakDB.isFinite && $0.rmsDB.isFinite }, "invalid samples never produce invalid UI values")
    if fresh.count == 32 {
        check(fresh[2].peakDB > 0, "keep above-full-scale values for overload indication")
        check(fresh[31].peakDB == -120, "no stale peak after previous full-scale signal")
    }
}

private func testStreamConfiguration() {
    // Reproduce the variable-length AudioBufferList returned by the input scope.
    func count(_ channels: [UInt32], declared: UInt32? = nil, truncate: Int = 0) -> Int? {
        func buffer(_ channels: UInt32) -> AudioBuffer {
            AudioBuffer(mNumberChannels: channels, mDataByteSize: 0, mData: nil)
        }
        let list = AudioBufferList(mNumberBuffers: declared ?? UInt32(channels.count),
                                   mBuffers: buffer(channels.first ?? 0))
        var bytes = withUnsafeBytes(of: list) { Data($0) }
        for n in channels.dropFirst() {
            withUnsafeBytes(of: buffer(n)) { bytes.append(contentsOf: $0) }
        }
        bytes.removeLast(truncate)
        return bytes.withUnsafeBytes { CoreInputDriver.inputChannelCount(in: $0) }
    }
    check(count([32]) == 32, "one interleaved input buffer")
    check(count([8, 16, 8]) == 32, "sum all input streams")
    check(count(Array(repeating: 1, count: 32)) == 32, "32 single-channel buffers")
    check(count([16, 15]) == 31, "an incomplete input bank does not qualify as 32 tracks")
    check(count([32, 1]) == 33, "extra inputs must not be ignored")
    check(count([]) == nil && count([32, 0]) == nil, "reject empty configurations and empty streams")
    check(count([32], declared: .max) == nil, "a corrupt buffer count cannot escape the allocation")
    check(count([16, 16], truncate: 1) == nil, "reject a truncated final buffer")
    check(count([32], truncate: MemoryLayout<AudioBufferList>.size) == nil, "reject missing header")
    check(count([.max, 1]) == nil, "reject an overflowing channel count")
}

private func testInputs() {
    func device(_ name: String, _ channels: Int = 32, rate: Double = 48_000, usb: Bool = true) -> QuAudioDevice? {
        QuAudioDevice(uid: "test-uid", name: name, channels: channels, sampleRate: rate, isUSB: usb)
    }
    check(device("Qu-32") != nil, "the original Qu-32 USB stream qualifies")
    check(device("Allen & Heath QU32 USB Audio") != nil, "manufacturer prefix accepted")
    check(device("Qu-32", 2) == nil, "reject a two-channel microphone")
    check(device("Qu-32", rate: 44_100) == nil, "do not change the device sample rate")
    check(device("Qu-32", usb: false) == nil, "aggregate or virtual devices are not a Qu USB device")
    check(device("Qu-320") == nil, "reject partial name matches")
    check(device("Studio USB") == nil, "reject unrelated 32-channel interfaces")
    check(!QuAudioDevice.matches("Qu-32", uid: ""), "must have a device identity")

    let driver = FakeAudioDriver()
    let monitor = QuAudioMonitor(driver: driver)
    var report = AudioSnapshot()
    var updates = 0
    monitor.onUpdate = {
        check(Thread.isMainThread, "UI delivery on main thread")
        report = $0
        updates += 1
    }
    func waitFor(_ predicate: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(1.0)
        while !predicate() && Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.01))
        }
        return predicate()
    }
    monitor.refresh()
    check(waitFor { updates > 0 && report.devices.count == 1 }, "list eligible USB inputs without starting")
    monitor.start(uid: "not-present")
    check(waitFor { updates >= 2 } && report.activeUID == nil && driver.opens == 0, "never switch an unknown UID to a default device")
    monitor.start(uid: "test-uid")
    check(waitFor { driver.reply != nil }, "explicit start requests permission")
    check(report.pendingUID == "test-uid" && report.activeUID == nil, "waiting is distinct from active capture")
    let waitingStatus = report.status
    monitor.refresh()
    check(report.status == waitingStatus && report.pendingUID == "test-uid", "a device refresh preserves authorization in progress")
    monitor.stop()
    check(report.pendingUID == nil, "Stop clears pending selection")
    driver.reply?(true)
    var delivered = false
    DispatchQueue.main.async { delivered = true }
    check(waitFor { delivered } && report.status == "USB stopped" && report.activeUID == nil && driver.opens == 0, "late authorization cannot resurrect a stopped input")
    monitor.start(uid: "test-uid")
    driver.available = false
    monitor.refresh()
    check(report.status == "Qu-32 disconnected" && report.pendingUID == nil, "device loss cancels pending authorization")
    driver.available = true
    driver.reply?(true)
    delivered = false
    DispatchQueue.main.async { delivered = true }
    check(waitFor { delivered } && driver.opens == 0, "reconnecting before a late grant requires a new Start")
    driver.reply = nil
    monitor.start(uid: "test-uid")
    check(waitFor { driver.reply != nil }, "can retry after cancellation")
    driver.reply?(false)
    check(waitFor { report.status.contains("permission denied") } && driver.opens == 0, "permission denial never opens input")
    check(report.pendingUID == nil, "denial clears pending selection")
    driver.reply = nil
    monitor.start(uid: "test-uid")
    check(waitFor { driver.reply != nil }, "can retry after denial")
    driver.reply?(true)
    check(waitFor { report.activeUID == "test-uid" && report.meters.count == 32 } && driver.opens == 1, "capture binds only to selected UID")
    check(report.pendingUID == nil, "active capture no longer awaits permission")
    driver.available = false
    monitor.refresh()
    check(waitFor { report.activeUID == nil && report.meters.isEmpty && report.devices.isEmpty } && driver.closed, "loss of device clears old readings and stops capture")
}

private final class FakeAudioDriver: AudioInputDriver {
    var available = true
    var reply: ((Bool) -> Void)?
    var opens = 0
    var closed = false
    func devices() -> [QuAudioDevice] {
        guard available, let input = QuAudioDevice(uid: "test-uid", name: "Qu-32", channels: 32, sampleRate: 48_000, isUSB: true) else { return [] }
        return [input]
    }
    func authorize(_ completion: @escaping (Bool) -> Void) { reply = completion }
    func open(_ input: QuAudioDevice, window: MeterWindow) throws -> AudioInputStream {
        opens += 1
        [Float](repeating: 0.25, count: 32).withUnsafeBufferPointer { _ = window.append(interleaved: $0) }
        return FakeStream { self.closed = true }
    }
}

private final class FakeStream: AudioInputStream {
    let stop: () -> Void
    init(_ stop: @escaping () -> Void) { self.stop = stop }
    func close() { stop() }
}

private func testSignalHistory() {
    let source = MeterWindow(capacityFrames:2)
    func sample(_ magnitude: Float) -> [TrackMeter] {
        var samples = [Float](repeating:0, count:64)
        samples[1] = magnitude
        samples.withUnsafeBufferPointer { _ = source.append(interleaved:$0) }
        return source.consume()
    }
    let silence = sample(0)
    let transient = sample(1)
    var meter = SignalHistory()
    check(meter.update([], at:0).isEmpty, "no stale data on empty packet")
    let first = meter.update(transient,at:0)
    check(first.count == 32 && first[0].active == false && first[0].crest == nil, "silence has no crest")
    check(first[1].active && close(first[1].crest ?? 0,3.0103), "crest in dB")
    check(first[1].peakHold == 0 && !first[1].repeatedPeaks, "single peak")
    let quiet = sample(0.01)
    let second = meter.update(quiet,at:0.1)
    check(second[1].peakHold == 0 && second[1].active && !second[1].repeatedPeaks,"hold independent of current levels")
    _ = meter.update(transient,at:0.2)
    let third = meter.update(transient,at:0.3)
    check(third[1].repeatedPeaks && !third[2].repeatedPeaks, "three hot windows in a second on one track")
    for i in 4...15 { _ = meter.update(quiet,at:Double(i)*0.1) }
    let short = meter.update(quiet,at:1.6)
    check(!short[1].repeatedPeaks && short[1].peakHold == 0, "hot warning expires before hold")
    for i in 17...110 { _ = meter.update(quiet,at:Double(i)*0.1) }
    check(close(meter.update(quiet,at:11.1)[1].peakHold,-40), "hold expires after ten seconds")
    _ = meter.update(transient,at:11.2)
    check(meter.update(silence,at:12.1)[1].peakHold <= -119, "audio gap expires all history")
    _ = meter.update(transient,at:12.2)
    meter.reset()
    check(meter.update(quiet,at:12.3)[1].peakHold < -39,"manual clear")
    check(meter.update(Array(quiet.dropLast()),at:12.4).isEmpty,"invalid width resets")
}

testSignalHistory()
testMetering()
testStreamConfiguration()
testInputs()
if failures > 0 { exit(1) }
print("QuAudio passed \(checks) checks with synthetic inputs.")

let inputFormat = CoreInputDriver.clientFormat
precondition(inputFormat.mSampleRate == 48_000 && inputFormat.mChannelsPerFrame == 32)
precondition(inputFormat.mBytesPerFrame == 128 && inputFormat.mBitsPerChannel == 32)

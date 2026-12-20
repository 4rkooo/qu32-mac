import Foundation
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

testMetering()
if failures > 0 { exit(1) }
print("QuAudio passed \(checks) checks with synthetic inputs.")

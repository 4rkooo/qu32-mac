import Foundation
import os

/// A USB track, not necessarily the mixer channel with the same number.
public struct TrackMeter: Equatable {
    public let peakDB: Double
    public let rmsDB: Double

    init(peak: Float, meanSquare: Double) {
        peakDB = 20 * log10(max(1e-6, Double(peak)))
        rmsDB = 10 * log10(max(1e-12, meanSquare))
    }
}

/// Double-buffered, bounded handoff. The input thread never waits on the
/// analysis worker or queues unbounded copies of the incoming audio.
public final class MeterWindow {
    public static let trackCount = 32

    private final class Slab {
        let data: UnsafeMutablePointer<Float>
        var count = 0
        init(_ capacity: Int) {
            data = .allocate(capacity: capacity)
            data.initialize(repeating: 0, count: capacity)
        }
        deinit { data.deallocate() }
    }

    private let capacity: Int
    private let exchange = OSAllocatedUnfairLock()
    private let reader = NSLock()
    private var writing: Slab
    private var reading: Slab

    public init(capacityFrames: Int = 12_288) {
        precondition(capacityFrames > 0)
        capacity = capacityFrames * Self.trackCount
        writing = Slab(capacity)
        reading = Slab(capacity)
    }

    /// One packet of packed Float32 frames. A false result drops this packet.
    @discardableResult
    public func append(interleaved data: UnsafeBufferPointer<Float>) -> Bool {
        guard let source = data.baseAddress, !data.isEmpty,
              data.count.isMultiple(of: Self.trackCount) else { return false }
        guard exchange.lockIfAvailable() else { return false }
        defer { exchange.unlock() }
        guard data.count <= capacity - writing.count else { return false }
        writing.data.advanced(by: writing.count).update(from: source, count: data.count)
        writing.count += data.count
        return true
    }

    /// Run off the audio thread. No samples is distinct from 32 silent tracks.
    public func consume() -> [TrackMeter] {
        reader.lock()
        defer { reader.unlock() }
        exchange.withLock { swap(&writing, &reading) }
        guard reading.count > 0 else { return [] }
        defer {
            reading.data.update(repeating: 0, count: reading.count)
            reading.count = 0
        }

        let frames = reading.count / Self.trackCount
        var peaks = [Float](repeating: 0, count: Self.trackCount)
        var energy = [Double](repeating: 0, count: Self.trackCount)
        for frame in 0..<frames {
            let row = reading.data.advanced(by: frame * Self.trackCount)
            for track in 0..<Self.trackCount {
                let sample = row[track]
                guard sample.isFinite else { continue }
                peaks[track] = max(peaks[track], abs(sample))
                energy[track] += Double(sample) * Double(sample)
            }
        }

        return (0..<Self.trackCount).map { track in
            TrackMeter(peak: peaks[track], meanSquare: energy[track] / Double(frames))
        }
    }
}

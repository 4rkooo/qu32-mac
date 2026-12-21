extension QuSnapshot {
    mutating func clearMeters() {
        meters.removeAll(keepingCapacity: true)
        postCompressorMeters.removeAll(keepingCapacity: true)
        gainReductionMeters.removeAll(keepingCapacity: true)
        masterMeters.removeAll(keepingCapacity: true)
    }

    /// Decode only the fields needed for the read-only mixer. Each block of
    /// seven bytes is prefixed by their top bits, most significant bit first.
    mutating func readMeters(_ packed: ArraySlice<UInt8>) {
        clearMeters()
        // Through the end of Main LR. Later group, matrix, monitor and FX
        // blocks aren't needed here and may vary across firmware.
        let required = 520 * 2
        guard packed.count >= required + (required + 6) / 7 else { return }

        func byte(_ offset: Int) -> Int {
            let block = packed.startIndex + (offset / 7) * 8
            let position = offset % 7
            let highBit = Int(packed[block] >> (6 - position)) & 1
            return (highBit << 7) | Int(packed[block + position + 1])
        }

        func db(_ index: Int) -> Double {
            let biased = byte(2 * index) << 8 | byte(2 * index + 1)
            return Double(biased - 0x8000) / 256
        }

        for input in 1...32 {
            // 3 × 20 stereo input readings, then 20 unused readings between
            // mono inputs 24 and 25 (Qu-32, not the Qu-16 / Qu-24 layout).
            let offset = (input - 1) * 10 + (input > 24 ? 80 : 0)
            meters[input] = db(offset)
            postCompressorMeters[input] = db(offset + 2)
            gainReductionMeters[input] = db(offset + 8)
        }

        for mix in 1...4 { masterMeters[mix] = db(405 + (mix - 1) * 10) }
        for (index, mix) in [5, 7, 9, 0].enumerated() {
            let left = 445 + index * 20
            masterMeters[mix] = max(db(left), db(left + 10))
        }
    }
}

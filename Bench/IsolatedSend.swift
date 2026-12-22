import QuLink

struct SendRequest {
    let id: String
    let input: Int
    let mix: Int
    let step: Int
    /// Explicit synthetic routing assertion. MIDI flags alone cannot establish isolation.
    let isolated: Bool
}

/// One in-memory experiment. No device, clock, transport or retry path.
final class IsolatedSend {
    enum State { case ready, planned, waiting, verified, uncertain }
    private(set) var state = State.ready
    private var stream = QuStream()
    var snapshot: QuSnapshot { stream.snapshot }
    private var plannedID = ""
    private var packet: [UInt8] = []
    private var expected = QuSnapshot()
    private var received: [UInt8] = []
    private var remaining = 1000

    init(_ fixture: [UInt8]) {
        stream.receive(fixture)
    }

    func plan(_ request: SendRequest) -> Bool {
        let ch = request.input, mix = request.mix
        let start = snapshot
        guard state == .ready, !request.id.isEmpty, request.isolated,
              (1...32).contains(ch), (1...4).contains(mix),
              request.step == 1 || request.step == -1,
              start.isSynced, start.error == nil,
              let midi = start.midiChannel, (1...16).contains(midi),
              start.mutes[ch] == false, start.masterMutes[mix] == false,
              let path = start.paths[ch], path.usbSource == false, path.source != nil,
              path.preFader[mix] == true, path.assigned[mix] == true,
              (1...4).allSatisfy({ path.dca[$0] == false && path.muteGroups[$0] == false }),
              start.rawFaders[ch] != nil, start.masters[0] != nil, start.masters[mix]?.isFinite == true,
              [1, 2, 3, 4, 5, 7, 9].allSatisfy({ path.sendCodes[$0] != nil }),
              let raw = path.sendCodes[mix], let level = start.sends[mix]?[ch], level.isFinite
        else { return false }

        let next = Int(raw) + request.step
        guard (1...127).contains(next) else { return false }
        let status = UInt8(0xb0 + midi - 1)
        // Qu MIDI v1.9, pp. 5–6. Address a mono input, VA = send, VX = mix index.
        let bytes: [UInt8] = [status, 0x63, UInt8(0x20 + ch - 1), status, 0x62, 0x20,
                              status, 0x06, UInt8(next), status, 0x26, UInt8(mix - 1)]
        // Decode a copy. dB interpolation may veto a step but never chooses a raw code.
        var preview = stream
        preview.receive(bytes)
        let result = preview.snapshot
        guard result.paths[ch]?.sendCodes[mix] == UInt8(next),
              let after = result.sends[mix]?[ch], abs(after - level) <= 0.5,
              (after - level) * Double(request.step) > 0,
              result.rawFaders == start.rawFaders, result.masters == start.masters
        else { return false }
        var sends = start.sends
        sends[mix]?[ch] = after
        guard sends == result.sends else { return false }

        packet = bytes
        expected = result
        plannedID = request.id
        state = .planned
        return true
    }

    /// Return a test value once. The caller independently supplies a simulated echo.
    func execute(id: String) -> [UInt8]? {
        guard state == .planned, id == plannedID else { return nil }
        state = .waiting
        remaining = 1000
        return packet
    }

    func receive(_ bytes: [UInt8]) {
        guard !bytes.isEmpty else { return }
        stream.receive(bytes)
        switch state {
        case .planned:
            // Any intervening report invalidates the revision, even if values return to baseline.
            state = .uncertain
        case .waiting:
            received += bytes
            guard packet.starts(with: received) else { state = .uncertain; return }
            if packet.count == received.count {
                state = snapshot == expected ? .verified : .uncertain
            }
        case .ready, .verified, .uncertain: break
        }
    }

    func advance(milliseconds: Int) {
        guard milliseconds > 0, state == .ready || state == .waiting || state == .planned else { return }
        remaining -= milliseconds
        if remaining <= 0 { state = .uncertain }
    }
}

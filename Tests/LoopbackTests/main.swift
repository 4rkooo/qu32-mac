import Foundation
import Network
import QuLink

// The only peer in this test binds 127.0.0.1 on an OS-assigned port. The test
// client has no host argument, and the production start(host:) must reject it.
private func fail(_ reason: String) -> Never {
    print("Loopback failed • \(reason)")
    exit(1)
}

private var checks = 0
private func expect(_ label: String, timeout: TimeInterval = 3, _ ready: () -> Bool) {
    let deadline = ProcessInfo.processInfo.systemUptime + timeout
    while !ready() {
        guard ProcessInfo.processInfo.systemUptime < deadline else { fail(label) }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
    }
    checks += 1
}

// Independent read-only oracle. Verify every byte, accounting for TCP splitting,
// coalescing and heartbeat bytes between requests. No MIDI level or mute writes.
private func frame(_ channel: UInt8, _ payload: [UInt8]) -> [UInt8] {
    [0xf0, 0, 0, 0x1a, 0x50, 0x11, 1, 0, channel] + payload + [0xf7]
}
private let stateRead = frame(0x7f, [0x10, 0])
private func subscriptions(_ channel: UInt8) -> [UInt8] {
    let inputs = (0x20...0x3f).flatMap { frame(channel, [1, UInt8($0)]) }
    let masters = (0x60...0x67).flatMap { frame(channel, [1, UInt8($0)]) }
    return inputs + masters + frame(channel, [0x12, 1])
}

private final class LocalDesk {
    private let listener: NWListener
    private var peer: NWConnection?
    private var bytes = [UInt8]()
    private(set) var heartbeats = 0
    private(set) var closed = false
    var expected = stateRead
    var receivedAll: Bool { bytes == expected }

    init() throws {
        let parameters = NWParameters.tcp
        parameters.requiredInterfaceType = .loopback
        parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)
        listener = try NWListener(using: parameters)
    }

    func start() -> NWEndpoint.Port {
        var ready = false
        listener.stateUpdateHandler = { state in
            switch state {
            case .ready: ready = true
            case .failed(let error): fail("localhost listener failed: \(error)")
            default: break
            }
        }
        listener.newConnectionHandler = { [weak self] connection in
            guard let self, self.peer == nil,
                  case let .hostPort(.ipv4(ip), _) = connection.endpoint,
                  ip.rawValue == IPv4Address.loopback.rawValue else {
                connection.cancel()
                fail("unexpected peer")
            }
            self.peer = connection
            connection.start(queue: .main)
            self.read()
        }
        listener.start(queue: .main)
        expect("localhost listener ready") { ready }
        guard let port = listener.port, port.rawValue > 0 else { fail("missing ephemeral port") }
        return port
    }

    private func read() {
        peer?.receive(minimumIncompleteLength: 1, maximumLength: 31) { [weak self] data, _, done, error in
            guard let self else { return }
            if let error { fail("server read: \(error)") }
            for byte in data ?? Data() {
                if byte == 0xfe && self.bytes.last == 0xf7 {
                    self.heartbeats += 1
                } else {
                    let index = self.bytes.count
                    guard index < self.expected.count, byte == self.expected[index] else {
                        fail("unexpected outgoing byte at offset \(index)")
                    }
                    self.bytes.append(byte)
                }
            }
            if done { self.closed = true }
            else { self.read() }
        }
    }

    func send(_ bytes: [UInt8]) {
        guard let peer else { fail("no client") }
        peer.send(content: Data(bytes), completion: .contentProcessed { error in
            if let error { fail("server send: \(error)") }
        })
    }

    func end() {
        peer?.send(content: nil, contentContext: .finalMessage, isComplete: true,
                   completion: .contentProcessed { error in
                       if let error { fail("end of stream: \(error)") }
                   })
    }

    func stop() {
        peer?.cancel()
        listener.cancel()
    }
}

private func runSession() throws {
    let desk = try LocalDesk()
    let client = QuLinkClient()
    defer { client.stop(); desk.stop() }
    var live = QuSnapshot()
    client.onSnapshot = { live = $0 }
    client.start(host: "127.0.0.1")
    expect("normal client rejects loopback") { live.error != nil && !live.isConnecting }
    client.connectToLoopback(port: desk.start())
    expect("get system state") { desk.receivedAll && live.isConnecting }

    let identity = frame(3, [0x11, 3, 1, 99])
    desk.send(Array(identity.prefix(8)))
    expect("heartbeat during split identity") { desk.heartbeats > 0 && live.firmware == nil }
    let level: [UInt8] = [0xb3, 99, 0x23, 98, 0x17, 6, 0x3f, 38, 7]
    let send: [UInt8] = [0xb3, 99, 0x23, 98, 0x20, 6, 0x62, 38, 1]
    desk.send(Array(identity.dropFirst(8)) + level + send)
    expect("initial fader and monitor send, awaiting End Sync") {
        live.firmware == "1.99" && live.faders[4] == -10 && live.sends[2]?[4] == 0 &&
        live.paths[4]?.sendCodes[2] == 0x62 && !live.isSynced
    }
    desk.expected += subscriptions(3)
    desk.send(frame(3, [0x14]))
    expect("all 40 names and meter subscription") { desk.receivedAll && live.isSynced }

    // The first packed word is 0x7c80 (−3.5 dB). The remaining taps are synthetic silence.
    var packed = [UInt8](repeating: 0, count: 1724)
    packed[0] = 0x20
    packed[1] = 0x7c
    let meters = frame(3, [0x13] + packed)
    let names = frame(3, [2, 0x23] + Array("Piano".utf8)) + frame(3, [2, 0x61] + Array("Drummer".utf8))
    desk.send(names + meters.prefix(810))
    expect("partial report does not invent readings") {
        live.names[4] == "Piano" && live.masterNames[2] == "Drummer" && live.meters.isEmpty
    }
    desk.send([0xfe] + meters.dropFirst(810))
    expect("fragmented meter report") { live.meters[1] == -3.5 && live.meters.count == 32 }
    desk.send([0xb3, 99, 0x23, 98, 0x17, 6, 0x62, 38, 7, 0x93, 0x23, 0x40])
    expect("physical edit is visible without an echo") {
        live.faders[4] == 0 && live.mutes[4] == true && live.sends[2]?[4] == 0 && desk.receivedAll
    }
    expect("meter expiry preserves synced controls") {
        live.isSynced && live.faders[4] == 0 && live.meters.isEmpty && live.masterMeters.isEmpty &&
        live.postCompressorMeters.isEmpty && live.gainReductionMeters.isEmpty
    }
    desk.expected += stateRead
    desk.send([0xc3, 1])
    expect("scene change invalidates old desk") {
        desk.receivedAll && live.isConnecting && !live.isSynced && live.faders.isEmpty &&
        live.sends.isEmpty && live.names.isEmpty && live.paths.isEmpty && live.mutes.isEmpty
    }
    desk.expected += subscriptions(1)
    desk.send(frame(1, [0x11, 3, 1, 99]) + frame(1, [0x14]) + frame(1, [2, 0x20] + Array("Kick".utf8)))
    expect("resync on a new MIDI channel") {
        desk.receivedAll && live.isSynced && live.midiChannel == 2 && live.names == [1: "Kick"]
    }
    desk.end()
    expect("disconnect clears all data and closes client") {
        desk.closed && !live.isSynced && live.error != nil && live.names.isEmpty && live.midiChannel == nil
    }
    expect("only expected requests and heartbeats") { desk.receivedAll && desk.heartbeats > 0 }
}

private func runFailures() throws {
    let client = QuLinkClient()
    let other = try LocalDesk()
    let silent = try LocalDesk()
    defer { client.stop(); other.stop(); silent.stop() }
    var live = QuSnapshot()
    client.onSnapshot = { live = $0 }
    client.connectToLoopback(port: other.start())
    expect("ask unidentified desk for state only") { other.receivedAll }
    other.send(frame(0, [0x11, 2, 1, 99]) + frame(0, [0x14]))
    expect("wrong model closes without subscribing") {
        other.closed && other.receivedAll && live.error?.contains("not a Qu-32") == true && !live.isSynced
    }

    client.connectToLoopback(port: silent.start())
    expect("same client reconnects without stale error") { silent.receivedAll && live.error == nil }
    silent.expected += subscriptions(0)
    silent.send(frame(0, [0x11, 3, 1, 99]) + frame(0, [0x14]) + [0x90, 0x20, 0x40])
    expect("synced before losing contact") { silent.receivedAll && live.isSynced && live.mutes[1] == true }
    // Deliberately hold TCP open but stop sending, as on a lost network path.
    expect("silence invalidates live state without a TCP close from the desk", timeout: 7) {
        silent.closed && silent.receivedAll && silent.heartbeats > 0 && !live.isSynced &&
        live.mutes.isEmpty && live.error?.contains("No response") == true
    }
}

do {
    try runSession()
    try runFailures()
    print("QuLink TCP passed \(checks) checks on loopback • no mix writes")
} catch { fail(error.localizedDescription) }

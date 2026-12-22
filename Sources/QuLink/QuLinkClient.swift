import Foundation
import Network

/// Single-owner monitor. There is no public send API. Only the decoder can
/// request a read after sync. All state transitions happen on the main queue.
public final class QuLinkClient {
    public var onSnapshot: ((QuSnapshot) -> Void)?
    private var socket: NWConnection?
    private var timer: DispatchSourceTimer?
    private var decoder = QuStream()
    private var began = 0.0
    private var lastRead = 0.0
    private var lastMeter = 0.0
    private var lastPublish = 0.0
    private var pending = false
    private var now: Double { ProcessInfo.processInfo.systemUptime }
    public init() {}
    deinit { timer?.cancel(); socket?.cancel() }

    public func start(host: String) {
        dispatchPrecondition(condition: .onQueue(.main))
        reset()
        let address = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let ip = IPv4Address(address), Self.isLocal(Array(ip.rawValue)) else {
            finish("Enter the Qu-32’s private IPv4 address.")
            return
        }
        connect(NWConnection(host: .ipv4(ip), port: 51325, using: .tcp))
    }

    #if QU_TESTING
    /// Only the TCP integration harness can select a port, and only on loopback.
    public func connectToLoopback(port: NWEndpoint.Port) {
        dispatchPrecondition(condition: .onQueue(.main))
        reset()
        let parameters = NWParameters.tcp
        parameters.requiredInterfaceType = .loopback
        connect(NWConnection(host: .ipv4(.loopback), port: port, using: parameters))
    }
    #endif

    private func connect(_ connection: NWConnection) {
        socket = connection
        began = now
        lastRead = began
        onSnapshot?(decoder.snapshot)
        connection.stateUpdateHandler = { [weak self, weak connection] state in
            guard let self, let connection, self.socket === connection else { return }
            switch state {
            case .ready:
                // Waiting for the OS network prompt is not desk inactivity.
                // The overall sync deadline is still measured from connect.
                self.lastRead = self.now
                self.request(QuStream.stateRequest)
                self.read(connection)
            case .failed(let error):
                self.finish(error.localizedDescription)
            case .cancelled:
                self.finish("Connection closed.")
            default: break
            }
        }
        let clock = DispatchSource.makeTimerSource(queue: .main)
        clock.schedule(deadline: .now() + .milliseconds(300), repeating: .milliseconds(300))
        clock.setEventHandler { [weak self, weak connection] in
            guard let self, let connection, self.socket === connection else { return }
            let now = self.now
            let ready = connection.state == .ready
            if let error = Self.timeoutError(synced: self.decoder.snapshot.isSynced, ready: ready,
                                             elapsed: now - self.began, idle: now - self.lastRead) {
                self.finish(error)
                return
            }
            if ready { self.request(QuStream.activeSense) }
            if self.pending || (now - self.lastMeter > 1 && !self.decoder.snapshot.meters.isEmpty) {
                self.publish()
            }
        }
        timer = clock
        clock.resume()
        connection.start(queue: .main)
    }

    public func stop() { finish(nil) }

    @_spi(Testing)
    public static func timeoutError(synced: Bool, ready: Bool, elapsed: TimeInterval, idle: TimeInterval) -> String? {
        if !synced && elapsed > 10 {
            return "Sync timed out. Check the IP and other MIDI controllers."
        }
        // Once a desk is visible its readings must expire even if TCP is waiting.
        if (ready || synced) && idle > 4 {
            return "No response from the desk. Reconnect to refresh."
        }
        return nil
    }

    private static func isLocal(_ ip: [UInt8]) -> Bool {
        ip.count == 4 && (ip[0] == 10 || (ip[0] == 172 && (16...31).contains(ip[1])) ||
            (ip[0] == 192 && ip[1] == 168) || (ip[0] == 169 && ip[1] == 254))
    }

    private func request(_ bytes: [UInt8]) {
        guard let socket else { return }
        socket.send(content: Data(bytes), completion: .contentProcessed { [weak self, weak socket] error in
            guard let self, let socket, self.socket === socket, let error else { return }
            self.finish(error.localizedDescription)
        })
    }

    private func read(_ connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self, weak connection] data, _, done, error in
            guard let self, let connection, self.socket === connection else { return }
            if let error { self.finish(error.localizedDescription); return }
            if done { self.finish("The mixer closed the connection."); return }
            if let data, !data.isEmpty {
                self.lastRead = self.now
                let synced = self.decoder.snapshot.isSynced
                let meters = self.decoder.meterSequence
                let requests = self.decoder.receive(Array(data))
                if let error = self.decoder.snapshot.error { self.finish(error); return }
                if self.decoder.meterSequence != meters { self.lastMeter = self.now }
                if synced && !self.decoder.snapshot.isSynced { self.began = self.now }
                for bytes in requests { self.request(bytes) }
                self.pending = true
                if self.now - self.lastPublish >= 0.05 || synced != self.decoder.snapshot.isSynced {
                    self.publish()
                }
            }
            if self.socket === connection { self.read(connection) }
        }
    }

    private func publish() {
        var state = decoder.snapshot
        if now - lastMeter > 1 { state.clearMeters() }
        lastPublish = now
        pending = false
        onSnapshot?(state)
    }

    private func reset() {
        timer?.cancel()
        timer = nil
        socket?.cancel()
        socket = nil
        decoder = QuStream()
        pending = false
        lastMeter = 0
        lastPublish = 0
    }

    private func finish(_ message: String?) {
        reset()
        var state = QuSnapshot()
        state.error = message
        onSnapshot?(state)
    }
}

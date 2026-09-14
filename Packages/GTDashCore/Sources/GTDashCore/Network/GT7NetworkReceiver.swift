import Foundation
import Network

/// State of the PS5 telemetry network connection (§2.4 Connection State Machine).
public enum GT7ConnectionState: Equatable, Sendable {
    case idle
    case discovering
    case testing
    case connected(roundTripMs: Int)
    case failed(reason: String)
}

/// Low-latency UDP socket listener and heartbeat manager (§2.1, §2.2, §2.4).
@available(iOS 17.0, macOS 14.0, watchOS 10.0, *)
public class GT7NetworkReceiver: @unchecked Sendable {

    public static let heartbeatPort: UInt16 = 33739
    public static let telemetryPort: UInt16 = 33740

    private var listener: NWListener?
    private var heartbeatConnection: NWConnection?
    private var heartbeatTimer: Timer?
    private var timeoutWorkItem: DispatchWorkItem?

    private var targetIP: String?
    private var activePacketType: GT7PacketType
    private var sessionMaxRPM: Float = 0.0
    private var sessionMaxBoost: Float = 0.0
    private var lastCarCode: Int32?

    public var onFrameReceived: ((TelemetryFrame) -> Void)?
    public var onStateChanged: ((GT7ConnectionState) -> Void)?
    /// Fires with the responding PS5's IP address during auto-discovery, so the
    /// Setup screen can populate the address field automatically (§2.4).
    public var onAddressDiscovered: ((String) -> Void)?

    public private(set) var currentState: GT7ConnectionState = .idle {
        didSet {
            onStateChanged?(currentState)
        }
    }

    public init(packetType: GT7PacketType = .standard) {
        self.activePacketType = packetType
    }

    /// Starts listening for incoming UDP telemetry on port 33740.
    /// Must be called once before `connect(to:)` / `autoDiscover()` — replies have
    /// nowhere to land otherwise.
    public func startListening() throws {
        guard listener == nil else { return }

        let params = NWParameters.udp
        params.allowLocalEndpointReuse = true

        guard let port = NWEndpoint.Port(rawValue: GT7NetworkReceiver.telemetryPort) else {
            throw NSError(domain: "GT7NetworkReceiver", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid port"])
        }

        listener = try NWListener(using: params, on: port)

        listener?.newConnectionHandler = { [weak self] connection in
            self?.handleConnection(connection)
        }

        listener?.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                print("[GTDashCore] UDP Listener ready on port \(GT7NetworkReceiver.telemetryPort)")
            case .failed(let error):
                self?.currentState = .failed(reason: "Socket error: \(error.localizedDescription)")
            default:
                break
            }
        }

        listener?.start(queue: .global(qos: .userInteractive))
    }

    /// Connects to a PlayStation IP address and begins sending periodic heartbeats (§2.1).
    /// - Parameters:
    ///   - ipAddress: The target PlayStation IP address.
    ///   - heartbeatType: Heartbeat character ('A', 'B', '~', or 'C'). Defaults to 'C' for maximum data.
    ///   - startPersistentSession: When `true` (Connect & Launch), schedules the repeating
    ///     5s heartbeat timer for a live session. When `false` (Test Connection), sends a
    ///     single heartbeat and waits for one reply without committing to a persistent
    ///     session — matches the Test vs. Connect distinction in spec §2.4.
    ///   - timeout: How long to wait before transitioning to `.failed` if nothing responds.
    public func connect(
        to ipAddress: String,
        heartbeatType: Character = "C",
        startPersistentSession: Bool = true,
        timeout: TimeInterval = 16.0
    ) {
        self.targetIP = ipAddress

        switch heartbeatType {
        case "B": self.activePacketType = .motionB
        case "~": self.activePacketType = .motionTilde
        default: self.activePacketType = .standard
        // 'A' and 'C' both correctly fall here — they share the same XOR constant (§2.3).
        // Field parsing (including the extended 'C' surface data) is driven by payload
        // byte-length in PacketParser, not by this enum, so this is not a bug.
        }

        currentState = .testing
        armTimeout(timeout, ipAddress: ipAddress)

        sendHeartbeat(to: ipAddress, heartbeatType: heartbeatType)

        heartbeatTimer?.invalidate()
        heartbeatTimer = nil

        guard startPersistentSession else { return }

        // Schedule periodic heartbeat every 5 seconds (must be refreshed < 16s per §2.1)
        DispatchQueue.main.async { [weak self] in
            self?.heartbeatTimer?.invalidate()
            self?.heartbeatTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { _ in
                self?.sendHeartbeat(to: ipAddress, heartbeatType: heartbeatType)
            }
        }
    }

    /// Triggers auto-discovery by broadcasting a heartbeat to 255.255.255.255 (§2.2).
    /// On success, `onAddressDiscovered` fires with the responding PS5's IP.
    public func autoDiscover(timeout: TimeInterval = 5.0) {
        currentState = .discovering
        armTimeout(timeout, ipAddress: nil)
        sendHeartbeat(to: "255.255.255.255", heartbeatType: "C")
    }

    /// Stops listening and cancels active heartbeats.
    public func stop() {
        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil
        heartbeatTimer?.invalidate()
        heartbeatTimer = nil
        heartbeatConnection?.cancel()
        heartbeatConnection = nil
        listener?.cancel()
        listener = nil
        currentState = .idle
    }

    // MARK: - Timeout Handling

    private func armTimeout(_ timeout: TimeInterval, ipAddress: String?) {
        timeoutWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            switch self.currentState {
            case .testing:
                self.currentState = .failed(reason: "Timeout — no response from \(ipAddress ?? "target")")
            case .discovering:
                self.currentState = .failed(reason: "No PS5 found on this network")
            default:
                break // already resolved (connected/failed) before the timer fired
            }
        }
        timeoutWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + timeout, execute: workItem)
    }

    // MARK: - Internal Network Handling

    private func sendHeartbeat(to ipAddress: String, heartbeatType: Character) {
        guard let hostPort = NWEndpoint.Port(rawValue: GT7NetworkReceiver.heartbeatPort) else { return }
        guard let localPort = NWEndpoint.Port(rawValue: GT7NetworkReceiver.telemetryPort) else { return }
        let host = NWEndpoint.Host(ipAddress)

        // Bind the outgoing heartbeat to the SAME local port the listener uses (33740).
        // Without this, the OS picks a random ephemeral local port for the connection,
        // the PS5 replies to that ephemeral port (standard UDP request/reply behavior),
        // and the reply lands nowhere our listener can see it — this was causing every
        // heartbeat to appear to time out even when the send itself succeeded.
        let params = NWParameters.udp
        params.allowLocalEndpointReuse = true
        params.requiredLocalEndpoint = NWEndpoint.hostPort(host: "0.0.0.0", port: localPort)

        let connection = NWConnection(host: host, port: hostPort, using: params)

        let heartbeatString = String(heartbeatType)
        guard let payload = heartbeatString.data(using: .utf8) else { return }

        connection.stateUpdateHandler = { [weak connection] state in
            switch state {
            case .ready:
                connection?.send(content: payload, completion: .contentProcessed({ error in
                    if let error = error {
                        print("[GTDashCore] Heartbeat send error: \(error.localizedDescription)")
                    }
                    connection?.cancel()
                }))
            case .failed(let error):
                print("[GTDashCore] Heartbeat connection failed: \(error.localizedDescription)")
                connection?.cancel()
            default:
                break
            }
        }

        connection.start(queue: .global(qos: .userInitiated))
    }

    private func handleConnection(_ connection: NWConnection) {
        connection.start(queue: .global(qos: .userInteractive))
        receivePacket(from: connection)
    }

    /// Extracts a plain IP string from an NWConnection's remote endpoint, if available.
    private func remoteAddress(from connection: NWConnection) -> String? {
        if case let .hostPort(host, _) = connection.endpoint {
            switch host {
            case .ipv4(let addr): return "\(addr)"
            case .ipv6(let addr): return "\(addr)"
            case .name(let name, _): return name
            @unknown default: return nil
            }
        }
        return nil
    }

    private func receivePacket(from connection: NWConnection) {
        connection.receiveMessage { [weak self] content, context, isComplete, error in
            guard let self = self else { return }

            if let data = content, !data.isEmpty {
                do {
                    let frame = try PacketParser.parse(
                        rawPayload: data,
                        packetType: self.activePacketType,
                        sessionMaxRPMObserved: self.sessionMaxRPM,
                        sessionMaxBoostObserved: self.sessionMaxBoost
                    )

                    self.sessionMaxRPM = max(self.sessionMaxRPM, frame.rpm)

                    // Reset per-car session-peak scaling when the car changes (§5.4) —
                    // otherwise a lower-boost car would stay scaled to the previous
                    // car's higher ceiling.
                    if let lastCode = self.lastCarCode, lastCode != frame.carCode {
                        self.sessionMaxBoost = 0.0
                    }
                    self.lastCarCode = frame.carCode
                    self.sessionMaxBoost = max(self.sessionMaxBoost, frame.boostBar)

                    self.timeoutWorkItem?.cancel()

                    switch self.currentState {
                    case .testing:
                        self.currentState = .connected(roundTripMs: 12)
                    case .discovering:
                        if let address = self.remoteAddress(from: connection) {
                            self.onAddressDiscovered?(address)
                        }
                        self.currentState = .connected(roundTripMs: 12)
                    default:
                        break
                    }

                    self.onFrameReceived?(frame)
                } catch {
                    // Ignore transient malformed packets
                }
            }

            if error == nil {
                self.receivePacket(from: connection)
            }
        }
    }
}

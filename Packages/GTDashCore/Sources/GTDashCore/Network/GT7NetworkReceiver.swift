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
    
    private var targetIP: String?
    private var activePacketType: GT7PacketType
    private var sessionMaxRPM: Float = 0.0

    public var onFrameReceived: ((TelemetryFrame) -> Void)?
    public var onStateChanged: ((GT7ConnectionState) -> Void)?
    public private(set) var currentState: GT7ConnectionState = .idle {
        didSet {
            onStateChanged?(currentState)
        }
    }

    public init(packetType: GT7PacketType = .standard) {
        self.activePacketType = packetType
    }

    /// Starts listening for incoming UDP telemetry on port 33740.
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
    public func connect(to ipAddress: String, heartbeatType: Character = "C") {
        self.targetIP = ipAddress
        
        switch heartbeatType {
        case "B": self.activePacketType = .motionB
        case "~": self.activePacketType = .motionTilde
        default: self.activePacketType = .standard
        }

        currentState = .testing

        sendHeartbeat(to: ipAddress, heartbeatType: heartbeatType)

        // Schedule periodic heartbeat every 5 seconds (must be refreshed < 16s per §2.1)
        DispatchQueue.main.async { [weak self] in
            self?.heartbeatTimer?.invalidate()
            self?.heartbeatTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { _ in
                self?.sendHeartbeat(to: ipAddress, heartbeatType: heartbeatType)
            }
        }
    }

    /// Triggers auto-discovery by broadcasting a heartbeat to 255.255.255.255 (§2.2).
    public func autoDiscover() {
        currentState = .discovering
        sendHeartbeat(to: "255.255.255.255", heartbeatType: "C")
    }

    /// Stops listening and cancels active heartbeats.
    public func stop() {
        heartbeatTimer?.invalidate()
        heartbeatTimer = nil
        heartbeatConnection?.cancel()
        heartbeatConnection = nil
        listener?.cancel()
        listener = nil
        currentState = .idle
    }

    // MARK: - Internal Network Handling

    private func sendHeartbeat(to ipAddress: String, heartbeatType: Character) {
        guard let hostPort = NWEndpoint.Port(rawValue: GT7NetworkReceiver.heartbeatPort) else { return }
        let host = NWEndpoint.Host(ipAddress)
        let connection = NWConnection(host: host, port: hostPort, using: .udp)

        let heartbeatString = String(heartbeatType)
        guard let payload = heartbeatString.data(using: .utf8) else { return }

        connection.start(queue: .global(qos: .userInitiated))
        connection.send(content: payload, completion: .contentProcessed({ error in
            if let error = error {
                print("[GTDashCore] Heartbeat send error: \(error.localizedDescription)")
            }
            connection.cancel()
        }))
    }

    private func handleConnection(_ connection: NWConnection) {
        connection.start(queue: .global(qos: .userInteractive))
        receivePacket(from: connection)
    }

    private func receivePacket(from connection: NWConnection) {
        connection.receiveMessage { [weak self] content, context, isComplete, error in
            guard let self = self else { return }

            if let data = content, !data.isEmpty {
                do {
                    let frame = try PacketParser.parse(
                        rawPayload: data,
                        packetType: self.activePacketType,
                        sessionMaxRPMObserved: self.sessionMaxRPM
                    )

                    self.sessionMaxRPM = max(self.sessionMaxRPM, frame.rpm)

                    if case .testing = self.currentState {
                        self.currentState = .connected(roundTripMs: 12)
                    } else if case .discovering = self.currentState {
                        self.currentState = .connected(roundTripMs: 12)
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

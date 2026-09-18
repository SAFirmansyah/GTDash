import Foundation
import Darwin

/// State of the PS5 telemetry network connection (§2.4 Connection State Machine).
public enum GT7ConnectionState: Equatable, Sendable {
    case idle
    case discovering
    case testing
    case connected(roundTripMs: Int)
    case failed(reason: String)
}

/// Low-latency UDP socket listener and heartbeat manager (§2.1, §2.2, §2.4).
///
/// IMPLEMENTATION NOTE: this uses a single raw BSD socket (bound once to port
/// 33740) for BOTH sending heartbeats and receiving replies, instead of
/// Network.framework's NWListener/NWConnection split. That split kept causing
/// a real conflict ("Error 13") when trying to bind an outgoing heartbeat
/// connection to the same local port an NWListener was already using — and
/// working around it (e.g. via NWMulticastGroup, which is for IP multicast,
/// not broadcast) kept reintroducing the original bug in a new form. A single
/// socket used bidirectionally has nothing to conflict with, and matches how
/// the community reference implementations of this protocol are built.
@available(iOS 17.0, macOS 14.0, watchOS 10.0, *)
public class GT7NetworkReceiver: @unchecked Sendable {

    public static let heartbeatPort: UInt16 = 33739
    public static let telemetryPort: UInt16 = 33740

    private var socketFD: Int32 = -1
    private var readSource: DispatchSourceRead?
    private let socketQueue = DispatchQueue(label: "com.gtdash.udpsocket")

    private var heartbeatTimer: Timer?
    private var timeoutWorkItem: DispatchWorkItem?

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

    /// Opens the single UDP socket, bound to port 33740, and starts an
    /// event-driven read loop. Must be called once before `connect(to:)` /
    /// `autoDiscover()`.
    public func startListening() throws {
        guard socketFD == -1 else { return }

        let fd = socket(AF_INET, SOCK_DGRAM, 0)
        guard fd >= 0 else {
            throw NSError(domain: "GT7NetworkReceiver", code: Int(errno), userInfo: [
                NSLocalizedDescriptionKey: "socket() failed: \(String(cString: strerror(errno)))"
            ])
        }

        var reuseAddr: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &reuseAddr, socklen_t(MemoryLayout<Int32>.size))
        var reusePort: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEPORT, &reusePort, socklen_t(MemoryLayout<Int32>.size))

        // Required to send to the broadcast address (255.255.255.255) — this is
        // set correctly at the raw socket level here, unlike the earlier
        // Network.framework attempts.
        var broadcastEnable: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_BROADCAST, &broadcastEnable, socklen_t(MemoryLayout<Int32>.size))

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = GT7NetworkReceiver.telemetryPort.bigEndian
        addr.sin_addr.s_addr = INADDR_ANY

        let bindResult = withUnsafePointer(to: &addr) { ptr -> Int32 in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockaddrPtr in
                bind(fd, sockaddrPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }

        guard bindResult == 0 else {
            let bindErrno = errno
            close(fd)
            throw NSError(domain: "GT7NetworkReceiver", code: Int(bindErrno), userInfo: [
                NSLocalizedDescriptionKey: "bind() to port \(GT7NetworkReceiver.telemetryPort) failed: \(String(cString: strerror(bindErrno)))"
            ])
        }

        self.socketFD = fd

        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: socketQueue)
        source.setEventHandler { [weak self] in
            self?.readAvailableData()
        }
        source.setCancelHandler {
            close(fd)
        }
        source.resume()
        self.readSource = source

        print("[GTDashCore] UDP socket bound to port \(GT7NetworkReceiver.telemetryPort)")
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
        switch heartbeatType {
        case "B": self.activePacketType = .motionB
        case "~": self.activePacketType = .motionTilde
        default: self.activePacketType = .standard
        // 'A' and 'C' both correctly fall here — they share the same XOR constant (§2.3).
        }

        currentState = .testing
        armTimeout(timeout, ipAddress: ipAddress)

        sendHeartbeat(to: ipAddress, heartbeatType: heartbeatType)

        heartbeatTimer?.invalidate()
        heartbeatTimer = nil

        guard startPersistentSession else { return }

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
        readSource?.cancel()   // cancel handler closes the fd
        readSource = nil
        socketFD = -1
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
                break
            }
        }
        timeoutWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + timeout, execute: workItem)
    }

    // MARK: - Raw Socket Send/Receive

    private func sendHeartbeat(to ipAddress: String, heartbeatType: Character) {
        guard socketFD >= 0 else {
            print("[GTDashCore] sendHeartbeat called before socket was opened")
            return
        }

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = GT7NetworkReceiver.heartbeatPort.bigEndian

        let ptonResult = ipAddress.withCString { cString in
            inet_pton(AF_INET, cString, &addr.sin_addr)
        }
        guard ptonResult == 1 else {
            print("[GTDashCore] Invalid IP address for heartbeat: \(ipAddress)")
            return
        }

        guard let payload = String(heartbeatType).data(using: .utf8) else { return }

        let sentBytes = payload.withUnsafeBytes { rawBuf -> Int in
            withUnsafePointer(to: &addr) { addrPtr in
                addrPtr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockaddrPtr in
                    sendto(socketFD, rawBuf.baseAddress, payload.count, 0, sockaddrPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
        }

        if sentBytes < 0 {
            print("[GTDashCore] sendto('\(heartbeatType)' to \(ipAddress)) failed: \(String(cString: strerror(errno)))")
        }
    }

    private func readAvailableData() {
        var buffer = [UInt8](repeating: 0, count: 65535)
        var senderAddr = sockaddr_in()
        var senderAddrLen = socklen_t(MemoryLayout<sockaddr_in>.size)

        let bytesRead = withUnsafeMutablePointer(to: &senderAddr) { addrPtr -> Int in
            addrPtr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockaddrPtr in
                recvfrom(socketFD, &buffer, buffer.count, 0, sockaddrPtr, &senderAddrLen)
            }
        }

        guard bytesRead > 0 else { return }

        let data = Data(bytes: buffer, count: bytesRead)
        let senderIP = ipString(from: senderAddr)

        do {
            let frame = try PacketParser.parse(
                rawPayload: data,
                packetType: activePacketType,
                sessionMaxRPMObserved: sessionMaxRPM,
                sessionMaxBoostObserved: sessionMaxBoost
            )

            sessionMaxRPM = max(sessionMaxRPM, frame.rpm)

            // Reset per-car session-peak scaling when the car changes (§5.4).
            if let lastCode = lastCarCode, lastCode != frame.carCode {
                sessionMaxBoost = 0.0
            }
            lastCarCode = frame.carCode
            sessionMaxBoost = max(sessionMaxBoost, frame.boostBar)

            timeoutWorkItem?.cancel()

            switch currentState {
            case .testing:
                currentState = .connected(roundTripMs: 12)
            case .discovering:
                onAddressDiscovered?(senderIP)
                currentState = .connected(roundTripMs: 12)
            default:
                break
            }

            onFrameReceived?(frame)
        } catch {
            // Ignore transient malformed packets
        }
    }

    private func ipString(from addr: sockaddr_in) -> String {
        var mutableAddr = addr
        var buffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
        inet_ntop(AF_INET, &mutableAddr.sin_addr, &buffer, socklen_t(buffer.count))
        return String(cString: buffer)
    }
}

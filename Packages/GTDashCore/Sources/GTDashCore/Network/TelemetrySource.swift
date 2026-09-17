import Foundation

/// Snapshot container pairing a telemetry frame with operational context (e.g. gap delta).
public struct TelemetrySnapshot {
    public let frame: TelemetryFrame
    public let gapToBest: Float?

    public init(frame: TelemetryFrame, gapToBest: Float? = nil) {
        self.frame = frame
        self.gapToBest = gapToBest
    }
}

/// Pluggable telemetry data source abstraction (§2.1 Demo Mode Spec).
/// Allows switching between live PS5 UDP network streaming (`LiveTelemetrySource`)
/// and dynamic offline synthetic telemetry generation (`MockTelemetrySource`).
public protocol TelemetrySource: AnyObject {
    var onFrameReceived: ((TelemetryFrame) -> Void)? { get set }
    var onStateChanged: ((GT7ConnectionState) -> Void)? { get set }
    func start()
    func stop()
}

/// Live telemetry source wrapping `GT7NetworkReceiver` for real PS5 UDP packets.
@available(iOS 17.0, macOS 14.0, watchOS 10.0, *)
public class LiveTelemetrySource: TelemetrySource {
    public let receiver: GT7NetworkReceiver
    private let ipAddress: String

    public var onFrameReceived: ((TelemetryFrame) -> Void)? {
        get { receiver.onFrameReceived }
        set { receiver.onFrameReceived = newValue }
    }

    public var onStateChanged: ((GT7ConnectionState) -> Void)? {
        get { receiver.onStateChanged }
        set { receiver.onStateChanged = newValue }
    }

    public init(receiver: GT7NetworkReceiver, ipAddress: String) {
        self.receiver = receiver
        self.ipAddress = ipAddress
    }

    public func start() {
        do {
            try receiver.startListening()
            receiver.connect(to: ipAddress, startPersistentSession: true)
        } catch {
            receiver.onStateChanged?(.failed(reason: error.localizedDescription))
        }
    }

    public func stop() {
        receiver.stop()
    }
}

/// Dynamic mock telemetry source wrapping `MockTelemetryGenerator` driven by a 60Hz DispatchSourceTimer.
public class MockTelemetrySource: TelemetrySource {
    private let generator: MockTelemetryGenerator
    private var timer: DispatchSourceTimer?
    private let queue = DispatchQueue(label: "com.gtdash.mocktelemetry", qos: .userInteractive)

    public var onFrameReceived: ((TelemetryFrame) -> Void)?
    public var onStateChanged: ((GT7ConnectionState) -> Void)?

    public init(generator: MockTelemetryGenerator = MockTelemetryGenerator()) {
        self.generator = generator
    }

    public func start() {
        onStateChanged?(.connected(roundTripMs: 1))

        let timer = DispatchSource.makeTimerSource(queue: queue)
        // 60Hz = 16.666 ms
        timer.schedule(deadline: .now(), repeating: .milliseconds(16))
        timer.setEventHandler { [weak self] in
            guard let self = self else { return }
            let frame = self.generator.nextFrame()
            DispatchQueue.main.async {
                self.onFrameReceived?(frame)
            }
        }
        self.timer = timer
        timer.resume()
    }

    public func stop() {
        timer?.cancel()
        timer = nil
        onStateChanged?(.idle)
    }
}

import Foundation

/// Real-time live delta calculation engine (§6).
/// Maps 60Hz 3D position coordinates (x,y,z) to cumulative distance s along the circuit,
/// comparing current lap timeline t_current(s) against the session best lap reference spline t_best(s).
public class LiveDeltaEngine {

    public struct TrackPoint {
        public let distance: Float  // Cumulative meters s
        public let time: Float      // Seconds t from lap start
        public let position: SIMD3<Float>

        public init(distance: Float, time: Float, position: SIMD3<Float>) {
            self.distance = distance
            self.time = time
            self.position = position
        }
    }

    public struct DeltaResult: Sendable {
        /// Delta in seconds (negative = faster, positive = slower). Nil if no benchmark lap exists yet.
        public let deltaSeconds: Float?
        public let formattedDelta: String
        public let isFasterThanBest: Bool?

        public init(deltaSeconds: Float?, formattedDelta: String, isFasterThanBest: Bool?) {
            self.deltaSeconds = deltaSeconds
            self.formattedDelta = formattedDelta
            self.isFasterThanBest = isFasterThanBest
        }
    }

    private var currentLapPoints: [TrackPoint] = []
    private var bestLapPoints: [TrackPoint] = []
    private var currentCumulativeDistance: Float = 0.0
    private var lastPosition: SIMD3<Float>?
    private var currentLapStartTime: Date?
    private var currentLapIndex: Int16 = -1
    private var sessionBestLapTimeMs: Int32 = Int32.max

    public init() {}

    /// Resets live delta session data.
    public func reset() {
        currentLapPoints.removeAll()
        bestLapPoints.removeAll()
        currentCumulativeDistance = 0.0
        lastPosition = nil
        currentLapStartTime = nil
        currentLapIndex = -1
        sessionBestLapTimeMs = Int32.max
    }

    /// Evaluates current frame position and calculates live delta vs session best.
    /// - Parameter frame: Current 60Hz TelemetryFrame.
    /// - Returns: DeltaResult containing time difference and visual status.
    public func evaluate(frame: TelemetryFrame) -> DeltaResult {
        let pos = frame.position
        let currentLap = frame.currentLap
        let now = Date()

        // Lap transition detection
        if currentLapIndex != currentLap {
            if currentLapIndex > 0 && !currentLapPoints.isEmpty {
                // If last lap was valid session best, promote current points to best lap benchmark (§6.1)
                if frame.lastLapTimeMs > 0 && frame.lastLapTimeMs <= sessionBestLapTimeMs {
                    sessionBestLapTimeMs = frame.lastLapTimeMs
                    bestLapPoints = currentLapPoints
                }
            }

            // Start new lap tracking
            currentLapPoints.removeAll()
            currentCumulativeDistance = 0.0
            lastPosition = nil
            currentLapStartTime = now
            currentLapIndex = currentLap
        }

        guard let lapStart = currentLapStartTime else {
            return DeltaResult(deltaSeconds: nil, formattedDelta: "--.---", isFasterThanBest: nil)
        }

        let elapsedTime = Float(now.timeIntervalSince(lapStart))

        // Update cumulative track distance s
        if let prevPos = lastPosition {
            let dx = pos.x - prevPos.x
            let dy = pos.y - prevPos.y
            let dz = pos.z - prevPos.z
            let stepDistance = sqrt(dx*dx + dy*dy + dz*dz)

            // Filter teleport / pit spawn spikes (> 50m per frame)
            if stepDistance < 50.0 {
                currentCumulativeDistance += stepDistance
            }
        }
        lastPosition = pos

        let point = TrackPoint(
            distance: currentCumulativeDistance,
            time: elapsedTime,
            position: pos
        )
        currentLapPoints.append(point)

        // Calculate delta against session best spline if available
        guard !bestLapPoints.isEmpty, let bestTimeAtDist = interpolateBestLapTime(at: currentCumulativeDistance) else {
            return DeltaResult(deltaSeconds: nil, formattedDelta: "--.---", isFasterThanBest: nil)
        }

        let delta = elapsedTime - bestTimeAtDist
        let isFaster = delta < 0
        let formatted = String(format: "%@%.3f", delta >= 0 ? "+" : "", delta)

        return DeltaResult(
            deltaSeconds: delta,
            formattedDelta: formatted,
            isFasterThanBest: isFaster
        )
    }

    /// Interpolates time t_best(s) from best lap reference points at distance s.
    private func interpolateBestLapTime(at distance: Float) -> Float? {
        guard bestLapPoints.count >= 2 else { return nil }

        // Find boundary segment
        for i in 0..<(bestLapPoints.count - 1) {
            let p1 = bestLapPoints[i]
            let p2 = bestLapPoints[i+1]

            if distance >= p1.distance && distance <= p2.distance {
                let segmentLen = p2.distance - p1.distance
                if segmentLen <= 0 { return p1.time }
                let t = (distance - p1.distance) / segmentLen
                return p1.time + t * (p2.time - p1.time)
            }
        }

        return bestLapPoints.last?.time
    }
}

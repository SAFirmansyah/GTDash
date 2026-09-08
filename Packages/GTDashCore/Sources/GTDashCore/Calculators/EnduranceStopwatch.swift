import Foundation

/// Pausable elapsed time stopwatch for Endurance Mode (§5.3).
/// Automatically freezes elapsed timing when telemetry reports paused or loading state.
public class EnduranceStopwatch {
    
    private var totalElapsedSeconds: TimeInterval = 0
    private var lastFrameTime: Date?
    private var isRunning: Bool = false

    public init() {}

    /// Resets the stopwatch to zero.
    public func reset() {
        totalElapsedSeconds = 0
        lastFrameTime = nil
        isRunning = false
    }

    /// Updates stopwatch state based on current frame.
    /// - Parameter frame: Latest 60Hz TelemetryFrame.
    /// - Returns: Current formatted elapsed time and total seconds.
    public func update(with frame: TelemetryFrame) -> EnduranceTimeState {
        let now = Date()
        
        // Pause handling per §5.3
        let shouldPause = frame.paused || frame.isLoadingOrProcessing || !frame.isCarOnTrack

        if let lastTime = lastFrameTime, !shouldPause {
            let delta = now.timeIntervalSince(lastTime)
            // Clamp huge deltas from app backgrounding or frame drops (max 0.1s per frame)
            if delta > 0 && delta < 0.5 {
                totalElapsedSeconds += delta
            }
        }
        
        lastFrameTime = now
        isRunning = !shouldPause

        let hours = Int(totalElapsedSeconds) / 3600
        let minutes = (Int(totalElapsedSeconds) % 3600) / 60
        let seconds = Int(totalElapsedSeconds) % 60
        
        let formattedString: String
        if hours > 0 {
            formattedString = String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        } else {
            formattedString = String(format: "%02d:%02d", minutes, seconds)
        }

        return EnduranceTimeState(
            totalElapsedSeconds: totalElapsedSeconds,
            formattedTimeString: formattedString,
            isPaused: shouldPause
        )
    }
}

public struct EnduranceTimeState: Sendable {
    public let totalElapsedSeconds: TimeInterval
    public let formattedTimeString: String
    public let isPaused: Bool
}

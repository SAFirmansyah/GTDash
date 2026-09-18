import Foundation

/// A sanitized, strongly-typed snapshot of the telemetry at a specific frame (60Hz).
/// This model separates the raw UDP binary format from the app's business logic and UI.
public struct TelemetryFrame {
    // MARK: - Sequence & Lifecycle
    public let packetId: Int32

    // MARK: - Engine & Transmission
    public let rpm: Float
    public let minAlertRPM: Int16
    public let maxAlertRPM: Int16
    /// Actual current gear. 0 = Reverse, 1-8 = 1st–8th, 15 = Neutral.
    public let currentGear: Int
    // Note: suggestedGear was removed from the UI per spec §5.
    // It is still available in GT7Packet if needed in the future.

    // MARK: - RPM Bar Scaling (§5)
    /// The highest RPM observed this session. Used as fallback scaling ceiling for the RPM bar
    /// if maxAlertRPM is unavailable or zero.
    public let sessionMaxRPMObserved: Float

    // MARK: - Boost Pressure (§5.4)
    /// Raw boost value converted to bar: `RawValue - 1.0`. Negative = vacuum, positive = boost.
    public let boostBar: Float
    /// The highest positive boost (bar) observed this session for the current car.
    /// Used as the +100% scaling ceiling, since there's no native max-boost field (§5.4).
    public let sessionMaxBoostObserved: Float
    /// Normalized 0–100% for display, per the confirmed UI decision: positive boost range
    /// only — the vacuum/negative side isn't shown on this screen (UI spec §5, resolved
    /// open question #2). Clamped to [0, 100].
    public var boostPercentage: Float {
        guard boostBar > 0, sessionMaxBoostObserved > 0 else { return 0 }
        return min((boostBar / sessionMaxBoostObserved) * 100.0, 100.0)
    }

    // MARK: - Car Identity
    /// Car identifier from the packet (offset 0x124). Used to detect car changes so that
    /// per-car session-peak values (e.g. sessionMaxBoostObserved) can be reset correctly —
    /// otherwise switching to a lower-boost car would leave the gauge scaled to the
    /// previous car's higher ceiling.
    public let carCode: Int32

    // MARK: - Speed & Motion
    public let speedKmh: Float
    public let speedMph: Float
    /// World-space XYZ position of the car. Used by the Live Delta spline engine (§6).
    public let position: SIMD3<Float>

    // MARK: - Fuel
    public let currentFuelLiters: Float
    public let fuelCapacityLiters: Float
    /// Computed fuel percentage for display. Raw liter values are not shown in the UI per spec §5.
    public var fuelPercentage: Float {
        guard fuelCapacityLiters > 0 else { return 0 }
        return (currentFuelLiters / fuelCapacityLiters) * 100.0
    }

    // MARK: - Laps & Timing
    public let currentLap: Int16
    /// Total race laps. -1 means this is an endurance/time-based race (§5.3).
    public let lapsInRace: Int16
    public let bestLapTimeMs: Int32
    public let lastLapTimeMs: Int32
    /// Simulated in-game time-of-day clock in milliseconds (offset 0x80).
    /// Tracks the day/night cycle — not real elapsed time. See §5.3 caveat re: Variable Time Speed Ratio.
    public let dayTimeProgressionMs: Int32

    /// Auto-detected race mode based on lapsInRace per §5.3.
    /// Returns true when lapsInRace == -1 (endurance/unlimited) — the Left Zone shows
    /// Elapsed Time + In-Game Clock instead of Race Laps.
    public var isEnduranceMode: Bool {
        return lapsInRace == -1
    }

    // MARK: - Race Status
    public let currentPosition: Int16
    public let totalCars: Int16

    // MARK: - Driver Inputs
    public let throttlePercentage: Float // 0.0 to 100.0
    public let brakePercentage: Float    // 0.0 to 100.0

    // MARK: - Tyres & Wheels
    public let tyreTempFL: Float
    public let tyreTempFR: Float
    public let tyreTempRL: Float
    public let tyreTempRR: Float
    /// Wheel rotations per second (FL, FR, RL, RR).
    public let wheelRPS: SIMD4<Float>

    // MARK: - Simulator Flags (offset 0x8E)
    /// Car is currently on the track surface (Bit 0).
    public let isCarOnTrack: Bool
    /// True when the game is paused (Bit 1). The Elapsed Time stopwatch must freeze when this is true (§5.3).
    public let paused: Bool
    /// True when the game is loading or processing a scene change (Bit 2).
    public let isLoadingOrProcessing: Bool
    /// Traction Control System is actively intervening (Bit 11). Drives the TCS badge in the Top Bar (§5.2).
    public let tcsActive: Bool
    /// Ground-truth rev limiter signal (Bit 5). Drives the Shift LED Bar full-strip flash per §5.2.
    /// Do NOT infer this from RPM crossing maxAlertRPM — that is a shift-point suggestion, not the hard limiter.
    public let revLimiterActive: Bool
    /// Any lights on (Bit 7).
    public let lightsActive: Bool
    /// Low beam specifically active (Bit 9).
    public let lowBeamActive: Bool
    /// High beam specifically active (Bit 8).
    public let highBeamActive: Bool
    /// Handbrake is engaged (Bit 6).
    public let handbrakeActive: Bool
    /// ASM (Active Stability Management) is intervening (Bit 10).
    public let asmActive: Bool

    // MARK: - Extended Motion (Packets B & ~)
    public let wheelRotationRadians: SIMD4<Float>?
    public let sway: Float?
    public let heave: Float?
    public let surge: Float?

    // MARK: - Extended Surface (Packet C)
    public let surfaceType: (fl: UInt8, fr: UInt8, rl: UInt8, rr: UInt8)?
}

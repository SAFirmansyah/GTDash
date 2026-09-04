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
    public let currentGear: Int // 0 = Reverse, 1-8 = Gears, 15 = Neutral
    public let suggestedGear: Int // 15 = none
    
    // MARK: - Speed & Motion
    public let speedKmh: Float
    public let speedMph: Float
    public let position: SIMD3<Float>
    
    // MARK: - Fuel
    public let currentFuelLiters: Float
    public let fuelCapacityLiters: Float
    public var fuelPercentage: Float {
        guard fuelCapacityLiters > 0 else { return 0 }
        return (currentFuelLiters / fuelCapacityLiters) * 100.0
    }
    
    // MARK: - Laps & Timing
    public let currentLap: Int16
    public let lapsInRace: Int16 // -1 means endurance/time-based
    public let bestLapTimeMs: Int32
    public let lastLapTimeMs: Int32
    public let dayTimeProgressionMs: Int32
    
    // MARK: - Race Status
    public let currentPosition: Int16
    public let totalCars: Int16
    
    // MARK: - Driver Inputs
    public let throttlePercentage: Float // 0.0 to 100.0
    public let brakePercentage: Float    // 0.0 to 100.0
    
    // MARK: - Tyres & Suspension
    public let tyreTempFL: Float
    public let tyreTempFR: Float
    public let tyreTempRL: Float
    public let tyreTempRR: Float
    
    public let wheelRPS: SIMD4<Float>
    
    // MARK: - Simulator Flags
    public let tcsActive: Bool
    public let revLimiterActive: Bool
    public let lightsActive: Bool
    public let lowBeamActive: Bool
    public let highBeamActive: Bool
    public let handbrakeActive: Bool
    public let paused: Bool
}

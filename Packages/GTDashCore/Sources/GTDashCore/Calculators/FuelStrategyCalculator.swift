import Foundation

/// Real-time fuel strategy calculator (§5 & §9 Phase 2).
/// Tracks per-lap fuel consumption, running averages, and remaining lap projections.
public class FuelStrategyCalculator {

    private var fuelAtLapStart: Float?
    private var lapFuelConsumptions: [Float] = []
    private var lastObservedLap: Int16 = -1

    public init() {}

    /// Reset state at session or race restart.
    public func reset() {
        fuelAtLapStart = nil
        lapFuelConsumptions.removeAll()
        lastObservedLap = -1
    }

    /// Process incoming telemetry frame and update fuel strategy data.
    /// - Parameter frame: Current 60Hz TelemetryFrame.
    /// - Returns: Calculated fuel strategy metrics.
    public func update(with frame: TelemetryFrame) -> FuelStrategyMetrics {
        let currentFuel = frame.currentFuelLiters
        let currentLap = frame.currentLap

        // Lap transition check
        if lastObservedLap != currentLap {
            if let startFuel = fuelAtLapStart, currentLap > lastObservedLap {
                let consumed = max(0, startFuel - currentFuel)
                if consumed > 0 {
                    lapFuelConsumptions.append(consumed)
                }
            }
            fuelAtLapStart = currentFuel
            lastObservedLap = currentLap
        }

        let avgFuelPerLap: Float
        if !lapFuelConsumptions.isEmpty {
            avgFuelPerLap = lapFuelConsumptions.reduce(0, +) / Float(lapFuelConsumptions.count)
        } else {
            avgFuelPerLap = 0.0
        }

        let lapsRemaining: Float
        if avgFuelPerLap > 0 {
            lapsRemaining = currentFuel / avgFuelPerLap
        } else {
            lapsRemaining = 0.0
        }

        let isLowFuelWarning = avgFuelPerLap > 0 && lapsRemaining < 1.5

        return FuelStrategyMetrics(
            fuelPercentage: frame.fuelPercentage,
            currentFuelLiters: currentFuel,
            fuelCapacityLiters: frame.fuelCapacityLiters,
            averageFuelPerLapLiters: avgFuelPerLap,
            estimatedLapsRemaining: lapsRemaining,
            isLowFuelWarning: isLowFuelWarning
        )
    }
}

/// Strategy metrics produced by FuelStrategyCalculator.
public struct FuelStrategyMetrics: Sendable {
    /// Current fuel percentage (0-100%).
    public let fuelPercentage: Float
    public let currentFuelLiters: Float
    public let fuelCapacityLiters: Float
    /// Running average liters consumed per lap.
    public let averageFuelPerLapLiters: Float
    /// Estimated laps remaining based on average consumption.
    public let estimatedLapsRemaining: Float
    /// True when estimated laps remaining is below 1.5 laps.
    public let isLowFuelWarning: Bool
}

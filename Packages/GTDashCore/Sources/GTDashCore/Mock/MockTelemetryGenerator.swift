import Foundation

/// Generates realistic synthetic 60Hz telemetry data for offline testing and previewing (§9 Phase 1).
public class MockTelemetryGenerator {

    private var packetId: Int32 = 1000
    private var speedMs: Float = 30.0 // ~108 km/h
    private var rpm: Float = 3000.0
    private var gear: Int = 3
    private var fuelLiters: Float = 55.0
    private var currentLap: Int16 = 1
    private var isAccelerating: Bool = true
    private var timeInLapSeconds: Float = 0.0

    public init() {}

    /// Generates the next synthetic 60Hz TelemetryFrame snapshot.
    public func nextFrame() -> TelemetryFrame {
        packetId += 1
        timeInLapSeconds += (1.0 / 60.0)

        let minAlertRPM: Int16 = 6000
        let maxAlertRPM: Int16 = 7800

        // Physics & Gear shift simulation
        if isAccelerating {
            speedMs += 0.4
            rpm += 80.0
            fuelLiters = max(0, fuelLiters - 0.0005)

            if rpm >= Float(maxAlertRPM) {
                if gear < 6 {
                    gear += 1
                    rpm = Float(minAlertRPM) - 500.0
                } else {
                    isAccelerating = false
                }
            }
        } else {
            speedMs -= 0.6
            rpm -= 120.0

            if speedMs <= 15.0 {
                gear = 2
                isAccelerating = true
                rpm = 3500.0
            }
        }

        // Lap completion simulation (every ~90s)
        if timeInLapSeconds >= 90.0 {
            currentLap += 1
            timeInLapSeconds = 0.0
        }

        let speedKmh = speedMs * 3.6
        let speedMph = speedMs * 2.23694
        let revLimiterActive = rpm >= Float(maxAlertRPM)

        return TelemetryFrame(
            packetId: packetId,
            rpm: rpm,
            minAlertRPM: minAlertRPM,
            maxAlertRPM: maxAlertRPM,
            currentGear: gear,
            sessionMaxRPMObserved: 8200.0,
            boostBar: 100.0,
            sessionMaxBoostObserved: 80.0,
            carCode: 112,
            speedKmh: speedKmh,
            speedMph: speedMph,
            position: SIMD3<Float>(100.0 + timeInLapSeconds * 5, 10.0, 50.0 + cos(timeInLapSeconds) * 20),
            currentFuelLiters: fuelLiters,
            fuelCapacityLiters: 65.0,
            currentLap: currentLap,
            lapsInRace: 15,
            bestLapTimeMs: 92450, // 1:32.450
            lastLapTimeMs: 93120, // 1:33.120
            dayTimeProgressionMs: Int32(14 * 3600 * 1000 + Int(timeInLapSeconds * 1000)),
            currentPosition: 3,
            totalCars: 16,
            throttlePercentage: isAccelerating ? 95.0 : 0.0,
            brakePercentage: isAccelerating ? 0.0 : 80.0,
            tyreTempFL: 84.5,
            tyreTempFR: 86.2,
            tyreTempRL: 82.0,
            tyreTempRR: 85.1,
            wheelRPS: SIMD4<Float>(speedMs / 0.33, speedMs / 0.33, speedMs / 0.33, speedMs / 0.33),
            isCarOnTrack: true,
            paused: false,
            isLoadingOrProcessing: false,
            tcsActive: isAccelerating && rpm > 7000,
            revLimiterActive: revLimiterActive,
            lightsActive: true,
            lowBeamActive: true,
            highBeamActive: false,
            handbrakeActive: false,
            asmActive: false,
            wheelRotationRadians: SIMD4<Float>(0, 0, 0, 0),
            sway: 0.05,
            heave: 0.02,
            surge: 0.1,
            surfaceType: (1, 1, 1, 1)
        )
    }
}

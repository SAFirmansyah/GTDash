import Foundation

/// Generates realistic synthetic 60Hz telemetry data for offline testing, previewing,
/// and Demo Mode (§9 Phase 1 / Demo Mode Spec §3).
public class MockTelemetryGenerator {

    // MARK: - Core state
    private var packetId: Int32 = 1000
    private var speedMs: Float = 30.0 // ~108 km/h
    private var rpm: Float = 3000.0
    private var gear: Int = 3
    private var fuelLiters: Float = 55.0
    private var currentLap: Int16 = 1
    private var isAccelerating: Bool = true
    private var timeInLapSeconds: Float = 0.0

    /// Never resets between laps — drives the in-game clock continuously,
    /// unlike timeInLapSeconds which is lap-scoped (Demo Mode Spec §3).
    private var totalElapsedSeconds: Float = 0.0

    // MARK: - Engine limits
    private let minAlertRPM: Int16 = 6000
    private let maxAlertRPM: Int16 = 7800
    /// Realistic idle floor — RPM must never go below this (fixes the negative-RPM bug).
    private let idleRPM: Float = 950.0

    // MARK: - Boost (§5.4) — now a smoothed, physically-motivated value instead of a constant
    private var boostBar: Float = -0.3
    private var sessionMaxBoost: Float = 0.1 // small nonzero default, avoids divide-by-zero in boostPercentage

    // MARK: - Tyres — independently drifting per wheel instead of static constants
    private var tyreTempFL: Float = 75.0
    private var tyreTempFR: Float = 75.0
    private var tyreTempRL: Float = 72.0
    private var tyreTempRR: Float = 72.0

    // MARK: - Lap timing — now updates on lap completion instead of staying fixed
    private var bestLapTimeMs: Int32 = 92_450  // 1:32.450
    private var lastLapTimeMs: Int32 = 93_120  // 1:33.120

    public init() {}

    /// Generates the next synthetic 60Hz TelemetryFrame snapshot.
    public func nextFrame() -> TelemetryFrame {
        packetId += 1
        let dt: Float = 1.0 / 60.0
        timeInLapSeconds += dt
        totalElapsedSeconds += dt

        updatePhysics(dt: dt)
        updateBoost()
        updateTyres(dt: dt)
        updateFuel()

        // Lap completion
        if timeInLapSeconds >= 360.0 {
            currentLap += 1
            timeInLapSeconds = 0.0
            recordLapCompletion()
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
            boostBar: boostBar,
            sessionMaxBoostObserved: sessionMaxBoost,
            carCode: 112,
            speedKmh: speedKmh,
            speedMph: speedMph,
            position: SIMD3<Float>(100.0 + timeInLapSeconds * 5, 10.0, 50.0 + cos(timeInLapSeconds) * 20),
            currentFuelLiters: fuelLiters,
            fuelCapacityLiters: 65.0,
            currentLap: currentLap,
            lapsInRace: 15,
            bestLapTimeMs: bestLapTimeMs,
            lastLapTimeMs: lastLapTimeMs,
            dayTimeProgressionMs: Int32(14 * 3600 * 1000) + Int32(totalElapsedSeconds * 1000),
            currentPosition: 3,
            totalCars: 16,
            throttlePercentage: isAccelerating ? 100.0 : 0.0,
            brakePercentage: isAccelerating ? 0.0 : 100.0,
            tyreTempFL: tyreTempFL,
            tyreTempFR: tyreTempFR,
            tyreTempRL: tyreTempRL,
            tyreTempRR: tyreTempRR,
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

    // MARK: - Physics: one continuous accelerate/brake cycle with a full gear ladder both ways

    private func updatePhysics(dt: Float) {
        if isAccelerating {
            speedMs += 0.4
            rpm += 80.0

            // Upshift when hitting redline, same as before — up to top gear.
            if rpm >= Float(maxAlertRPM) {
                if gear < 6 {
                    gear += 1
                    rpm = Float(minAlertRPM) - 500.0
                } else {
                    isAccelerating = false
                }
            }
        } else {
            speedMs = max(0, speedMs - 0.6)
            rpm -= 120.0

            // Downshift as RPM falls, mirroring the upshift logic — this is what
            // was missing before: gear now actually comes back down under braking,
            // with a realistic "blip" back up in RPM on each downshift, the way a
            // real gearbox behaves, instead of just decaying toward (and past) zero.
            let downshiftThreshold = Float(minAlertRPM) * 0.5
            if rpm <= downshiftThreshold && gear > 1 {
                gear -= 1
                rpm = min(Float(maxAlertRPM), rpm + 1500.0)
            }

            // Once fully slowed and in first gear, kick off the next acceleration
            // phase from a realistic low-gear, low-RPM starting point.
            if gear <= 1 && speedMs <= 5.0 {
                isAccelerating = true
                rpm = idleRPM + 500.0
            }
        }

        // Hard safety clamp — RPM must never go negative or past redline,
        // regardless of which branch above ran this frame.
        rpm = min(max(rpm, idleRPM), Float(maxAlertRPM))
    }

    // MARK: - Boost: smoothed toward a phase-dependent target instead of a fixed constant

    private func updateBoost() {
        let targetBoost: Float
        if isAccelerating {
            // Builds under load, more so at higher RPM/higher gear — roughly mimics
            // a turbo spooling up under sustained throttle.
            let loadFactor = min(1.0, (rpm - idleRPM) / (Float(maxAlertRPM) - idleRPM))
            targetBoost = loadFactor * 1.8 // up to +1.8 bar under full load
        } else {
            // Off-throttle/braking — boost falls toward vacuum, not zero.
            targetBoost = -0.6
        }

        // Exponential smoothing for a natural gauge sweep instead of a snap-to-target jump.
        boostBar += (targetBoost - boostBar) * 0.06
        sessionMaxBoost = max(sessionMaxBoost, boostBar)
    }

    // MARK: - Tyres: independent drift, biased by which end of the car is under load

    private func updateTyres(dt: Float) {
        // Braking loads the fronts more; accelerating loads the rears more —
        // simplistic, but enough to visibly demonstrate the color-coded thresholds
        // during a demo run rather than sitting static the whole time.
        let frontHeatInput: Float = isAccelerating ? 0.15 : 0.3
        let rearHeatInput: Float = isAccelerating ? 0.27 : 0.1
        let coolingRate: Float = 0.2

        tyreTempFL = driftTemp(tyreTempFL, heatInput: frontHeatInput, coolingRate: coolingRate)
        tyreTempFR = driftTemp(tyreTempFR, heatInput: frontHeatInput, coolingRate: coolingRate)
        tyreTempRL = driftTemp(tyreTempRL, heatInput: rearHeatInput, coolingRate: coolingRate)
        tyreTempRR = driftTemp(tyreTempRR, heatInput: rearHeatInput, coolingRate: coolingRate)
    }

    private func driftTemp(_ current: Float, heatInput: Float, coolingRate: Float) -> Float {
        let jitter = Float.random(in: -0.05...0.05)
        let next = current + heatInput - coolingRate + jitter
        return min(max(next, 60.0), 118.0) // realistic bounds, keeps color bands meaningful
    }

    // MARK: - Fuel: burns continuously (not just under acceleration), tuned to visibly
    // deplete over a several-minute demo so the Fuel tile and "should I box?" LLM
    // query both have something real to respond to.

    private func updateFuel() {
        let burnRate: Float = isAccelerating ? 0.0015 : 0.0003
        fuelLiters = max(0, fuelLiters - burnRate)
    }

    // MARK: - Lap timing: generates a new lap time on completion instead of staying fixed

    private func recordLapCompletion() {
        let variationMs = Int32.random(in: -800...3000) // mostly a bit slower than best, occasionally faster
        lastLapTimeMs = max(60_000, bestLapTimeMs + variationMs)
        if lastLapTimeMs < bestLapTimeMs {
            bestLapTimeMs = lastLapTimeMs
        }
    }
}

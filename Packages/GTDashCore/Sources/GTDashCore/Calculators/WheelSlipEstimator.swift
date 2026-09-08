import Foundation

/// Estimator for wheel slip ratio (wheelspin / lockup) per tire (§5.1).
/// Compares wheel rotational speed against vehicle ground speed.
public struct WheelSlipEstimator {
    
    public struct WheelSlipResult: Sendable {
        /// Slip ratio per wheel (FL, FR, RL, RR). Positive = wheelspin, Negative = lockup.
        public let slipRatios: SIMD4<Float>
        /// True if any wheel is experiencing significant wheelspin (slipRatio > 0.15).
        public let isWheelspinActive: Bool
        /// True if any wheel is experiencing significant lockup (slipRatio < -0.15).
        public let isLockupActive: Bool
    }

    /// Evaluates wheel slip ratio for all 4 wheels.
    /// - Parameters:
    ///   - wheelRPS: Rotations per second per wheel (FL, FR, RL, RR).
    ///   - vehicleSpeedMs: Ground speed of the vehicle in meters per second.
    ///   - tyreRadius: Radius of each tire in meters. Defaults to 0.33m if unpopulated.
    /// - Returns: WheelSlipResult containing per-wheel slip ratios and threshold flags.
    public static func evaluate(
        wheelRPS: SIMD4<Float>,
        vehicleSpeedMs: Float,
        tyreRadius: SIMD4<Float> = SIMD4<Float>(0.33, 0.33, 0.33, 0.33)
    ) -> WheelSlipResult {
        
        let minSpeedThreshold: Float = 1.0 // Ignore slip at static/very low speeds (< 3.6 km/h)
        
        guard vehicleSpeedMs > minSpeedThreshold else {
            return WheelSlipResult(
                slipRatios: SIMD4<Float>(0, 0, 0, 0),
                isWheelspinActive: false,
                isLockupActive: false
            )
        }

        var ratios = SIMD4<Float>(0, 0, 0, 0)
        var wheelspin = false
        var lockup = false

        for i in 0..<4 {
            let radius = tyreRadius[i] > 0 ? tyreRadius[i] : 0.33
            // Linear speed of the wheel surface = RPS * 2π * radius
            let wheelLinearSpeed = wheelRPS[i] * (2.0 * .pi) * radius
            let ratio = (wheelLinearSpeed - vehicleSpeedMs) / vehicleSpeedMs
            ratios[i] = ratio

            if ratio > 0.15 {
                wheelspin = true
            } else if ratio < -0.15 {
                lockup = true
            }
        }

        return WheelSlipResult(
            slipRatios: ratios,
            isWheelspinActive: wheelspin,
            isLockupActive: lockup
        )
    }
}

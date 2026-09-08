import XCTest
@testable import GTDashCore

final class GTDashCoreTests: XCTestCase {

    func testSalsa20XORConstants() {
        XCTAssertEqual(GT7Salsa20.xorConstant(for: .standard), 0xDEADBEAF)
        XCTAssertEqual(GT7Salsa20.xorConstant(for: .motionB), 0xDEADBEEF)
        XCTAssertEqual(GT7Salsa20.xorConstant(for: .motionTilde), 0x55FABB4F)
    }

    func testSimulatorFlagsParser() {
        // Bit 0 (carOnTrack), Bit 5 (revLimiterActive), Bit 7 (lightsActive), Bit 11 (tcsActive)
        let flagsMask: Int16 = (1 << 0) | (1 << 5) | (1 << 7) | (1 << 11)
        let parser = SimulatorFlagsParser(rawFlags: flagsMask)

        XCTAssertTrue(parser.isCarOnTrack)
        XCTAssertFalse(parser.isPaused)
        XCTAssertTrue(parser.revLimiterAlertActive)
        XCTAssertTrue(parser.lightsActive)
        XCTAssertFalse(parser.highBeamActive)
        XCTAssertTrue(parser.tcsActive)
    }

    func testHeartRateZoneClassifier() {
        XCTAssertEqual(HeartRateZoneClassifier.classify(bpm: 85), .zone1Calm)
        XCTAssertEqual(HeartRateZoneClassifier.classify(bpm: 115), .zone2Moderate)
        XCTAssertEqual(HeartRateZoneClassifier.classify(bpm: 140), .zone3Aerobic)
        XCTAssertEqual(HeartRateZoneClassifier.classify(bpm: 162), .zone4Threshold)
        XCTAssertEqual(HeartRateZoneClassifier.classify(bpm: 180), .zone5Maximum)
    }

    func testWheelSlipEstimator() {
        // Equal speed and wheel RPS -> zero slip
        let normalResult = WheelSlipEstimator.evaluate(
            wheelRPS: SIMD4<Float>(10, 10, 10, 10),
            vehicleSpeedMs: 20.73, // 10 * 2π * 0.33 = 20.73 m/s
            tyreRadius: SIMD4<Float>(0.33, 0.33, 0.33, 0.33)
        )
        XCTAssertFalse(normalResult.isWheelspinActive)
        XCTAssertFalse(normalResult.isLockupActive)

        // Excessive rear wheel RPS -> wheelspin
        let spinResult = WheelSlipEstimator.evaluate(
            wheelRPS: SIMD4<Float>(10, 10, 20, 20),
            vehicleSpeedMs: 20.73,
            tyreRadius: SIMD4<Float>(0.33, 0.33, 0.33, 0.33)
        )
        XCTAssertTrue(spinResult.isWheelspinActive)
    }

    func testMockTelemetryGenerator() {
        let generator = MockTelemetryGenerator()
        let frame = generator.nextFrame()

        XCTAssertGreaterThan(frame.rpm, 0)
        XCTAssertGreaterThan(frame.speedKmh, 0)
        XCTAssertEqual(frame.currentPosition, 3)
        XCTAssertEqual(frame.totalCars, 16)
        XCTAssertFalse(frame.isEnduranceMode)
    }

    func testFuelStrategyCalculator() {
        let calculator = FuelStrategyCalculator()
        let gen = MockTelemetryGenerator()
        
        let frame1 = gen.nextFrame()
        let metrics1 = calculator.update(with: frame1)
        XCTAssertEqual(metrics1.currentFuelLiters, 55.0)

        // Mock next frame
        let frame2 = gen.nextFrame()
        let metrics2 = calculator.update(with: frame2)
        XCTAssertGreaterThanOrEqual(metrics2.fuelPercentage, 0)
    }

    func testEnduranceStopwatch() {
        let stopwatch = EnduranceStopwatch()
        let gen = MockTelemetryGenerator()
        let frame = gen.nextFrame()

        let state = stopwatch.update(with: frame)
        XCTAssertFalse(state.isPaused)
        XCTAssertFalse(state.formattedTimeString.isEmpty)
    }
}

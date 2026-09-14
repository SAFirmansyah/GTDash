import Foundation

/// Defines the raw data structure of a decrypted GT7 telemetry packet.
/// Note: C-style struct memory alignment can be tricky in Swift, so we define
/// a clean struct and use a parser to extract values safely from offsets.
public struct GT7Packet {
    public let magic: Int32            // 0x00

    // Position & Velocity
    public let position: SIMD3<Float>  // 0x04 (X, Y, Z)
    public let velocity: SIMD3<Float>  // 0x10 (X, Y, Z)
    public let rotation: SIMD3<Float>  // 0x1C (Pitch, Yaw, Roll)
    public let relativeOrientationToNorth: Float // 0x28
    public let angularVelocity: SIMD3<Float> // 0x2C (X, Y, Z)

    public let bodyHeight: Float       // 0x38
    public let engineRPM: Float        // 0x3C

    // IV / Nonce base
    public let iv: Int32               // 0x40

    // Fuel & Speed
    public let fuelLevel: Float        // 0x44
    public let fuelCapacity: Float     // 0x48
    public let speed: Float            // 0x4C (m/s)

    public let boost: Float            // 0x50 (offset by +1)
    public let oilPressure: Float      // 0x54
    public let waterTemperature: Float // 0x58
    public let oilTemperature: Float   // 0x5C

    // Tyre Temperatures
    public let tyreTempFL: Float       // 0x60
    public let tyreTempFR: Float       // 0x64
    public let tyreTempRL: Float       // 0x68
    public let tyreTempRR: Float       // 0x6C

    public let packetId: Int32         // 0x70

    // Laps
    public let lapCount: Int16         // 0x74
    public let lapsInRace: Int16       // 0x76 (-1 for Time/Endurance races)

    // Timing (ms)
    public let bestLapTimeMs: Int32      // 0x78
    public let lastLapTimeMs: Int32      // 0x7C
    public let dayTimeProgression: Int32 // 0x80

    // Position
    public let preRaceStartPositionOrQualiPos: Int16 // 0x84
    public let numCarsAtPreRace: Int16 // 0x86

    // RPM Alerts
    public let minAlertRPM: Int16      // 0x88
    public let maxAlertRPM: Int16      // 0x8A

    // Engine / Gear
    public let calculatedMaxSpeed: Int16 // 0x8C
    public let simulatorFlags: Int16     // 0x8E

    public let currentGear: UInt8        // 0x90 (Bits 0-3)
    /// Available in the packet but removed from UI per spec §5. Retained here for potential future use.
    public let suggestedGear: UInt8      // 0x90 (Bits 4-7)

    // Inputs
    public let throttle: UInt8           // 0x91 (0-255)
    public let brake: UInt8              // 0x92 (0-255)
    public let empty_0x93: UInt8         // 0x93

    // Suspension, Wheels
    public let roadPlaneX: SIMD3<Float>  // 0x94
    public let roadPlaneY: SIMD3<Float>  // 0xA0
    public let roadPlaneZ: SIMD3<Float>  // 0xAC
    public let roadPlaneDistance: Float  // 0xB8

    public let wheelRPS: SIMD4<Float>    // 0xBC (FL, FR, RL, RR)
    public let tyreRadius: SIMD4<Float>  // 0xCC (FL, FR, RL, RR)
    public let suspensionHeight: SIMD4<Float> // 0xDC (FL, FR, RL, RR)

    // Powertrain details
    // 0xEC - 0x124 skipped for brevity, includes gear ratios, clutch

    /// Car identifier (maps to a car database, e.g. ddm999's cars.csv). Confirmed at 0x124
    /// via Nenkai's SimulatorPacketG7S0.cs reference source — lands exactly at the byte
    /// boundary before wheelRotationRadians (0x128 = 296, the confirmed base packet size).
    public let carCode: Int32              // 0x124

    // --- Extended Motion (Packets B and ~) ---
    public let wheelRotationRadians: SIMD4<Float>? // 0x128
    // Filler 0x138 (Direction related)
    public let sway: Float?                        // 0x13C
    public let heave: Float?                       // 0x140
    public let surge: Float?                       // 0x144

    // --- Extended Surface (Packet C) ---
    public let surfaceType: (UInt8, UInt8, UInt8, UInt8)? // 0x158 (FL, FR, RL, RR) [T, C, D]
}

import Foundation

/// Parses the 16-bit SimulatorFlags bitfield (offset 0x8E) into distinct boolean properties.
public struct SimulatorFlagsParser {
    
    // Extracted from community specifications and internal tracking
    private enum FlagBit: Int16 {
        case carOnTrack = 0         // Bit 0
        case paused = 1             // Bit 1
        case loadingOrProcessing = 2// Bit 2
        case inGear = 3             // Bit 3
        case hasTurbo = 4           // Bit 4
        case revLimiterAlertActive = 5 // Bit 5
        case handBrakeActive = 6    // Bit 6
        case lightsActive = 7       // Bit 7
        case highBeamActive = 8     // Bit 8
        case lowBeamActive = 9      // Bit 9
        case asmActive = 10         // Bit 10
        case tcsActive = 11         // Bit 11
        // Bits 12-15 are unconfirmed/unknown
    }
    
    private let rawFlags: Int16
    
    public init(rawFlags: Int16) {
        self.rawFlags = rawFlags
    }
    
    private func checkBit(_ bit: FlagBit) -> Bool {
        return (rawFlags & (1 << bit.rawValue)) != 0
    }
    
    public var isCarOnTrack: Bool { checkBit(.carOnTrack) }
    public var isPaused: Bool { checkBit(.paused) }
    public var isLoadingOrProcessing: Bool { checkBit(.loadingOrProcessing) }
    public var isInGear: Bool { checkBit(.inGear) }
    public var hasTurbo: Bool { checkBit(.hasTurbo) }
    
    /// Ground-truth signal that the rev limiter is actively cutting power.
    public var revLimiterAlertActive: Bool { checkBit(.revLimiterAlertActive) }
    
    public var handBrakeActive: Bool { checkBit(.handBrakeActive) }
    public var lightsActive: Bool { checkBit(.lightsActive) }
    public var highBeamActive: Bool { checkBit(.highBeamActive) }
    public var lowBeamActive: Bool { checkBit(.lowBeamActive) }
    public var asmActive: Bool { checkBit(.asmActive) }
    
    /// Indicates whether Traction Control System is currently intervening.
    public var tcsActive: Bool { checkBit(.tcsActive) }
}

import Foundation

/// Supported biometrics heart rate sources (§3.1).
public enum HeartRateSourceType: String, Codable, Sendable {
    /// Standard BLE Heart Rate Service (GATT 0x180D / 0x2A37).
    case bleDirect = "BLE Strap"
    /// Active watchOS HKWorkoutSession + HKLiveWorkoutBuilder over WatchConnectivity (~1 Hz).
    case appleWatch = "Apple Watch"
    /// Background HealthKit passive sample queries written by third-party apps (Garmin/Whoop/Fitbit/etc).
    case healthKitPassive = "HealthKit Passive"
}

/// A unified biometric sample emitted by any HeartRateSource.
public struct HeartRateSample: Sendable {
    public let bpm: Int
    public let timestamp: Date
    public let source: HeartRateSourceType
    /// True when driven by HealthKit Passive Read or when sample is older than expected threshold.
    public let isStale: Bool

    public init(bpm: Int, timestamp: Date = Date(), source: HeartRateSourceType, isStale: Bool = false) {
        self.bpm = bpm
        self.timestamp = timestamp
        self.source = source
        self.isStale = isStale
    }
}

/// Driver exertion and stress zones (§3.5).
public enum HeartRateZone: Int, CaseIterable, Sendable {
    case zone1Calm = 1      // <100 BPM
    case zone2Moderate = 2  // 100-129 BPM
    case zone3Aerobic = 3   // 130-149 BPM
    case zone4Threshold = 4 // 150-169 BPM
    case zone5Maximum = 5   // >=170 BPM

    public var label: String {
        switch self {
        case .zone1Calm: return "Zone 1: Calm / Staging"
        case .zone2Moderate: return "Zone 2: Moderate / Focus"
        case .zone3Aerobic: return "Zone 3: Aerobic / Battle"
        case .zone4Threshold: return "Zone 4: Threshold / Pressure"
        case .zone5Maximum: return "Zone 5: Max Exertion"
        }
    }

    public var colorHex: String {
        switch self {
        case .zone1Calm: return "#40C4FF"     // Cyan
        case .zone2Moderate: return "#00E676"  // Electric Green
        case .zone3Aerobic: return "#FFB300"   // Amber
        case .zone4Threshold: return "#FF6D00" // Orange
        case .zone5Maximum: return "#FF1744"   // Flashing Crimson Red
        }
    }

    /// Calculates the pulse frequency period in seconds (60 / BPM) for micro-animations.
    public func pulsePeriod(bpm: Int) -> Double {
        guard bpm > 0 else { return 1.0 }
        return 60.0 / Double(bpm)
    }
}

/// Classifies a given BPM value into a HeartRateZone (§3.5).
public struct HeartRateZoneClassifier {
    public static func classify(bpm: Int) -> HeartRateZone {
        switch bpm {
        case ..<100:
            return .zone1Calm
        case 100..<130:
            return .zone2Moderate
        case 130..<150:
            return .zone3Aerobic
        case 150..<170:
            return .zone4Threshold
        default:
            return .zone5Maximum
        }
    }
}

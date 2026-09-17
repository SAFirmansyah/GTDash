import Foundation

/// Clean telemetry snapshot data model for AI Race Engineer prompt packing (§2).
public struct TelemetrySnapshot: Sendable {
    public let lap: Int
    public let lapsTotal: Int
    public let position: Int
    public let totalCars: Int
    public let fuelPct: Float
    public let fuelLapsLeft: Float
    public let tyreFL: Int
    public let tyreFR: Int
    public let tyreRL: Int
    public let tyreRR: Int
    public let gapToBest: Float?
    public let prevLapTimeMs: Int32?
    public let speedKmh: Float?
    public let currentGear: Int?

    public init(
        lap: Int = 18,
        lapsTotal: Int = 30,
        position: Int = 16,
        totalCars: Int = 20,
        fuelPct: Float = 49.0,
        fuelLapsLeft: Float = 4.5,
        tyreFL: Int = 94,
        tyreFR: Int = 88,
        tyreRL: Int = 81,
        tyreRR: Int = 79,
        gapToBest: Float? = 0.755,
        prevLapTimeMs: Int32? = 110807,
        speedKmh: Float? = 242.8,
        currentGear: Int? = 5
    ) {
        self.lap = lap
        self.lapsTotal = lapsTotal
        self.position = position
        self.totalCars = totalCars
        self.fuelPct = fuelPct
        self.fuelLapsLeft = fuelLapsLeft
        self.tyreFL = tyreFL
        self.tyreFR = tyreFR
        self.tyreRL = tyreRL
        self.tyreRR = tyreRR
        self.gapToBest = gapToBest
        self.prevLapTimeMs = prevLapTimeMs
        self.speedKmh = speedKmh
        self.currentGear = currentGear
    }

    /// Initializes a snapshot directly from a 60Hz TelemetryFrame and optional calculated strategy parameters.
    public init(frame: TelemetryFrame, fuelLapsLeft: Float = 4.5, gapToBest: Float? = nil) {
        self.lap = Int(frame.currentLap)
        self.lapsTotal = Int(frame.lapsInRace)
        self.position = Int(frame.currentPosition)
        self.totalCars = Int(frame.totalCars)
        self.fuelPct = frame.fuelPercentage
        self.fuelLapsLeft = fuelLapsLeft
        self.tyreFL = Int(frame.tyreTempFL)
        self.tyreFR = Int(frame.tyreTempFR)
        self.tyreRL = Int(frame.tyreTempRL)
        self.tyreRR = Int(frame.tyreTempRR)
        self.gapToBest = gapToBest
        self.prevLapTimeMs = frame.lastLapTimeMs > 0 ? frame.lastLapTimeMs : nil
        self.speedKmh = frame.speedKmh
        self.currentGear = frame.currentGear
    }
}

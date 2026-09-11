import SwiftUI
import GTDashCore

public struct SprintMode: View {
    public var frame: TelemetryFrame?
    public var deltaString: String
    public var deltaSeconds: Float?

    public init(
        frame: TelemetryFrame? = nil,
        deltaString: String = "+0,755",
        deltaSeconds: Float? = 0.755
    ) {
        self.frame = frame
        self.deltaString = deltaString
        self.deltaSeconds = deltaSeconds
    }

    // Helper properties for clean data extraction with fallback defaults
    private var rpm: Float { frame?.rpm ?? 6789 }
    private var minAlertRPM: Int16 { frame?.minAlertRPM ?? 6000 }
    private var maxAlertRPM: Int16 { frame?.maxAlertRPM ?? 7800 }
    private var revLimiterActive: Bool { frame?.revLimiterActive ?? false }
    
    private var pos: Int16 { frame?.currentPosition ?? 16 }
    private var currentLap: Int16 { frame?.currentLap ?? 18 }
    private var lapsInRace: Int16 { frame?.lapsInRace ?? 30 }
    
    private var throttlePct: Float { frame?.throttlePercentage ?? 85.0 }
    private var brakePct: Float { frame?.brakePercentage ?? 0.0 }
    private var boostPct: Float { 60.0 } // Boost positive range
    
    private var gear: Int { frame?.currentGear ?? 5 }
    private var speedKmh: Float { frame?.speedKmh ?? 242.8 }
    
    private var tcsActive: Bool { frame?.tcsActive ?? true }
    private var asmActive: Bool { frame?.asmActive ?? true }
    private var lightsActive: Bool { frame?.lightsActive ?? true }
    private var highBeamActive: Bool { frame?.highBeamActive ?? false }
    private var handbrakeActive: Bool { frame?.handbrakeActive ?? false }
    
    private var tyreFL: Float { frame?.tyreTempFL ?? 94 }
    private var tyreFR: Float { frame?.tyreTempFR ?? 88 }
    private var tyreRL: Float { frame?.tyreTempRL ?? 81 }
    private var tyreRR: Float { frame?.tyreTempRR ?? 79 }
    
    private var fuelLeftPct: Float { frame?.fuelPercentage ?? 49 }
    private var fuelPerLapPct: Float { 11.0 }
    private var lapsLeft: Float { 4.5 }
    
    private var bestLapStr: String {
        guard let ms = frame?.bestLapTimeMs, ms > 0 else { return "1:49,577" }
        let mins = ms / 60000
        let secs = (ms % 60000) / 1000
        let millis = ms % 1000
        return String(format: "%d:%02d,%03d", mins, secs, millis)
    }

    private var prevLapStr: String {
        guard let ms = frame?.lastLapTimeMs, ms > 0 else { return "1:50,807" }
        let mins = ms / 60000
        let secs = (ms % 60000) / 1000
        let millis = ms % 1000
        return String(format: "%d:%02d,%03d", mins, secs, millis)
    }

    private var clockStr: String {
        guard let ms = frame?.dayTimeProgressionMs, ms > 0 else { return "13:55" }
        let hours = (ms / (3600 * 1000)) % 24
        let mins = (ms / (60 * 1000)) % 60
        return String(format: "%02d:%02d", hours, mins)
    }

    public var body: some View {
        ZStack {
            GTColor.appBackground.ignoresSafeArea()

            VStack(spacing: 12) {
                // Top: Shift LED Strip
                Shift_LED(
                    rpm: rpm,
                    minAlertRPM: minAlertRPM,
                    maxAlertRPM: maxAlertRPM,
                    revLimiterActive: revLimiterActive
                )

                // Middle: Main 3-Column Layout
                HStack(alignment: .top, spacing: 16) {
                    
                    // LEFT COLUMN
                    VStack(spacing: 8) {
                        // Top 3 small tiles (POS, LAP#, LAPS)
                        HStack(spacing: 5) {
                            Position(position: pos)
                            Current_Lap(currentLap: currentLap)
                            Race_Laps(lapsInRace: lapsInRace)
                        }

                        // Bottom 3 tall columns (THR, CLOCK+BOOST, BRK)
                        HStack(alignment: .top, spacing: 5) {
                            Throttle(percentage: throttlePct)
                            
                            VStack(spacing: 10) {
                                InGame_Clock(timeString: clockStr)
                                Boost(percentage: boostPct)
                            }
                            
                            Brake(percentage: brakePct)
                        }
                    }

                    Spacer(minLength: 0)

                    // CENTER COLUMN
                    VStack(spacing: 4) {
                        HStack(alignment: .top) {
                            // Upper-left Stacked Indicators (TCS, ASM)
                            VStack(spacing: 8) {
                                Indicator_TCS(isActive: tcsActive)
                                Indicator_ASM(isActive: asmActive)
                            }
                            
                            Spacer()

                            // Center RPM
                            RPM(rpm: rpm)

                            Spacer()
                            
                            // Spacer balance for indicator width
                            Spacer().frame(width: 34)
                        }
                        
                        // Center Gear (170pt Big Digit)
                        Gear(currentGear: gear)
                            .frame(height: 140)

                        // Center Speed (40pt)
                        Speed(speedKmh: speedKmh)
                    }
                    .frame(maxWidth: 240)

                    Spacer(minLength: 0)

                    // RIGHT COLUMN
                    VStack(spacing: 8) {
                        HStack(alignment: .top, spacing: 8) {
                            Tyre_Temp(
                                tempFL: tyreFL,
                                tempFR: tyreFR,
                                tempRL: tyreRL,
                                tempRR: tyreRR
                            )

                            // Upper-right Stacked Indicators (Lights, Handbrake)
                            VStack(spacing: 8) {
                                Indicator_Lights(isActive: lightsActive, isHighBeam: highBeamActive)
                                Indicator_Handbrake(isActive: handbrakeActive)
                            }
                        }

                        Fuel_Sys(
                            fuelLeftPercentage: fuelLeftPct,
                            fuelPerLapPercentage: fuelPerLapPct,
                            lapsLeft: lapsLeft
                        )
                    }
                }
                .padding(.horizontal, 8)

                // Bottom Row (BEST LAP, DELTA, PREV LAP)
                HStack(spacing: 16) {
                    Lap_Best(timeString: bestLapStr)
                    Lap_Delta(deltaSeconds: deltaSeconds, deltaString: deltaString)
                    Lap_Prev(timeString: prevLapStr)
                }
            }
            .padding(.vertical, 8)
        }
    }
}

#Preview {
    SprintMode()
        .previewInterfaceOrientation(.landscapeLeft)
}

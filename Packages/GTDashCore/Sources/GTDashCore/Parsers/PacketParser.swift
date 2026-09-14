import Foundation

public enum PacketParseError: Error {
    case invalidLength
    case decryptionFailed
    case invalidMagicNumber
}

public struct PacketParser {

    // Magic: 0x47375330 ("G7S0")
    private static let validMagic: Int32 = 0x47375330

    /// Parses a raw encrypted UDP payload into a refined TelemetryFrame.
    /// - Parameters:
    ///   - rawPayload: The encrypted bytes received from the PS5 via UDP.
    ///   - packetType: The heartbeat type that was sent — determines which XOR constant to use (§2.3).
    ///     Note: 'A' and 'C' correctly share `.standard` here since both use the same XOR constant
    ///     (§2.3) — only 'B'/'~' differ. Field parsing itself is driven by payload byte-length, not
    ///     this enum, so this does not affect which extended fields get decoded.
    ///   - sessionMaxRPMObserved: The highest RPM seen so far this session. Used as the RPM bar
    ///     scaling fallback if maxAlertRPM is zero/unavailable (§5). The caller (TelemetryCoordinator)
    ///     is responsible for tracking and updating this value across frames.
    ///   - sessionMaxBoostObserved: The highest positive boost (bar) seen so far this session for the
    ///     current car. Used as the +100% scaling ceiling for the Boost gauge (§5.4), since there's no
    ///     native max-boost field. The caller is responsible for tracking/resetting this across frames
    ///     (reset on car change, per §5.4).
    public static func parse(
        rawPayload: Data,
        packetType: GT7PacketType = .standard,
        sessionMaxRPMObserved: Float = 0,
        sessionMaxBoostObserved: Float = 0
    ) throws -> TelemetryFrame {

        guard let decryptedData = GT7Salsa20.decrypt(data: rawPayload, packetType: packetType) else {
            throw PacketParseError.decryptionFailed
        }

        // Ensure we have at least the base length
        guard decryptedData.count >= 296 else {
            throw PacketParseError.invalidLength
        }

        // 1. Unmarshal into GT7Packet (using unsafe byte loading for safe Swift parsing)
        let packet = decryptedData.withUnsafeBytes { buffer -> GT7Packet in

            let magic = buffer.load(fromByteOffset: 0x00, as: Int32.self)

            // Basic fields
            let rpm = buffer.load(fromByteOffset: 0x3C, as: Float.self)
            let speed = buffer.load(fromByteOffset: 0x4C, as: Float.self)
            let fuelLevel = buffer.load(fromByteOffset: 0x44, as: Float.self)
            let fuelCapacity = buffer.load(fromByteOffset: 0x48, as: Float.self)
            let boostRaw = buffer.load(fromByteOffset: 0x50, as: Float.self)
            let packetId = buffer.load(fromByteOffset: 0x70, as: Int32.self)

            let lapCount = buffer.load(fromByteOffset: 0x74, as: Int16.self)
            let lapsInRace = buffer.load(fromByteOffset: 0x76, as: Int16.self)

            let bestLap = buffer.load(fromByteOffset: 0x78, as: Int32.self)
            let lastLap = buffer.load(fromByteOffset: 0x7C, as: Int32.self)
            let dayTime = buffer.load(fromByteOffset: 0x80, as: Int32.self)

            let currentPos = buffer.load(fromByteOffset: 0x84, as: Int16.self)
            let totalCars = buffer.load(fromByteOffset: 0x86, as: Int16.self)

            let minAlertRPM = buffer.load(fromByteOffset: 0x88, as: Int16.self)
            let maxAlertRPM = buffer.load(fromByteOffset: 0x8A, as: Int16.self)
            let rawFlags = buffer.load(fromByteOffset: 0x8E, as: Int16.self)

            let gearByte = buffer.load(fromByteOffset: 0x90, as: UInt8.self)
            let throttle = buffer.load(fromByteOffset: 0x91, as: UInt8.self)
            let brake = buffer.load(fromByteOffset: 0x92, as: UInt8.self)

            let tyreTempFL = buffer.load(fromByteOffset: 0x60, as: Float.self)
            let tyreTempFR = buffer.load(fromByteOffset: 0x64, as: Float.self)
            let tyreTempRL = buffer.load(fromByteOffset: 0x68, as: Float.self)
            let tyreTempRR = buffer.load(fromByteOffset: 0x6C, as: Float.self)

            let positionX = buffer.load(fromByteOffset: 0x04, as: Float.self)
            let positionY = buffer.load(fromByteOffset: 0x08, as: Float.self)
            let positionZ = buffer.load(fromByteOffset: 0x0C, as: Float.self)

            let rpsFL = buffer.load(fromByteOffset: 0xBC, as: Float.self)
            let rpsFR = buffer.load(fromByteOffset: 0xC0, as: Float.self)
            let rpsRL = buffer.load(fromByteOffset: 0xC4, as: Float.self)
            let rpsRR = buffer.load(fromByteOffset: 0xC8, as: Float.self)

            let carCode = buffer.load(fromByteOffset: 0x124, as: Int32.self)

            var wheelRotationRadians: SIMD4<Float>? = nil
            var sway: Float? = nil
            var heave: Float? = nil
            var surge: Float? = nil
            if buffer.count >= 316 {
                let rotFL = buffer.load(fromByteOffset: 0x128, as: Float.self)
                let rotFR = buffer.load(fromByteOffset: 0x12C, as: Float.self)
                let rotRL = buffer.load(fromByteOffset: 0x130, as: Float.self)
                let rotRR = buffer.load(fromByteOffset: 0x134, as: Float.self)
                wheelRotationRadians = SIMD4(rotFL, rotFR, rotRL, rotRR)
                sway = buffer.load(fromByteOffset: 0x13C, as: Float.self)
                heave = buffer.load(fromByteOffset: 0x140, as: Float.self)
                surge = buffer.load(fromByteOffset: 0x144, as: Float.self)
            }

            var surfaceType: (UInt8, UInt8, UInt8, UInt8)? = nil
            if buffer.count >= 368 {
                let sFL = buffer.load(fromByteOffset: 0x158, as: UInt8.self)
                let sFR = buffer.load(fromByteOffset: 0x159, as: UInt8.self)
                let sRL = buffer.load(fromByteOffset: 0x15A, as: UInt8.self)
                let sRR = buffer.load(fromByteOffset: 0x15B, as: UInt8.self)
                surfaceType = (sFL, sFR, sRL, sRR)
            }

            return GT7Packet(
                magic: magic,
                position: SIMD3(positionX, positionY, positionZ),
                velocity: SIMD3(0, 0, 0), // Not mapped fully here for brevity
                rotation: SIMD3(0, 0, 0),
                relativeOrientationToNorth: 0,
                angularVelocity: SIMD3(0, 0, 0),
                bodyHeight: 0,
                engineRPM: rpm,
                iv: 0,
                fuelLevel: fuelLevel,
                fuelCapacity: fuelCapacity,
                speed: speed,
                boost: boostRaw,
                oilPressure: 0,
                waterTemperature: 0,
                oilTemperature: 0,
                tyreTempFL: tyreTempFL,
                tyreTempFR: tyreTempFR,
                tyreTempRL: tyreTempRL,
                tyreTempRR: tyreTempRR,
                packetId: packetId,
                lapCount: lapCount,
                lapsInRace: lapsInRace,
                bestLapTimeMs: bestLap,
                lastLapTimeMs: lastLap,
                dayTimeProgression: dayTime,
                preRaceStartPositionOrQualiPos: currentPos,
                numCarsAtPreRace: totalCars,
                minAlertRPM: minAlertRPM,
                maxAlertRPM: maxAlertRPM,
                calculatedMaxSpeed: 0,
                simulatorFlags: rawFlags,
                currentGear: gearByte & 0x0F,
                suggestedGear: gearByte >> 4,
                throttle: throttle,
                brake: brake,
                empty_0x93: 0,
                roadPlaneX: SIMD3(0, 0, 0),
                roadPlaneY: SIMD3(0, 0, 0),
                roadPlaneZ: SIMD3(0, 0, 0),
                roadPlaneDistance: 0,
                wheelRPS: SIMD4(rpsFL, rpsFR, rpsRL, rpsRR),
                tyreRadius: SIMD4(0, 0, 0, 0),
                suspensionHeight: SIMD4(0, 0, 0, 0),
                carCode: carCode,
                wheelRotationRadians: wheelRotationRadians,
                sway: sway,
                heave: heave,
                surge: surge,
                surfaceType: surfaceType
            )
        }

        // 2. Validate Magic
        guard packet.magic == validMagic else {
            throw PacketParseError.invalidMagicNumber
        }

        // 3. Map into UI-friendly TelemetryFrame
        let flags = SimulatorFlagsParser(rawFlags: packet.simulatorFlags)

        let surfaceTypeTuple: (fl: UInt8, fr: UInt8, rl: UInt8, rr: UInt8)?
        if let st = packet.surfaceType {
            surfaceTypeTuple = (fl: st.0, fr: st.1, rl: st.2, rr: st.3)
        } else {
            surfaceTypeTuple = nil
        }

        // Boost: convert raw -> bar (§5.4: bar = raw - 1.0), then track the session-peak
        // positive value the same way sessionMaxRPMObserved is tracked for RPM.
        let boostBar = packet.boost - 1.0
        let updatedSessionMaxBoost = max(sessionMaxBoostObserved, boostBar)

        return TelemetryFrame(
            packetId: packet.packetId,
            rpm: packet.engineRPM,
            minAlertRPM: packet.minAlertRPM,
            maxAlertRPM: packet.maxAlertRPM,
            currentGear: Int(packet.currentGear),
            // suggestedGear intentionally omitted — removed from UI per spec §5.
            sessionMaxRPMObserved: max(sessionMaxRPMObserved, packet.engineRPM),
            boostBar: boostBar,
            sessionMaxBoostObserved: updatedSessionMaxBoost,
            carCode: packet.carCode,
            speedKmh: packet.speed * 3.6,
            speedMph: packet.speed * 2.23694,
            position: packet.position,
            currentFuelLiters: packet.fuelLevel,
            fuelCapacityLiters: packet.fuelCapacity,
            currentLap: packet.lapCount,
            lapsInRace: packet.lapsInRace,
            bestLapTimeMs: packet.bestLapTimeMs,
            lastLapTimeMs: packet.lastLapTimeMs,
            dayTimeProgressionMs: packet.dayTimeProgression,
            currentPosition: packet.preRaceStartPositionOrQualiPos,
            totalCars: packet.numCarsAtPreRace,
            throttlePercentage: (Float(packet.throttle) / 255.0) * 100.0,
            brakePercentage: (Float(packet.brake) / 255.0) * 100.0,
            tyreTempFL: packet.tyreTempFL,
            tyreTempFR: packet.tyreTempFR,
            tyreTempRL: packet.tyreTempRL,
            tyreTempRR: packet.tyreTempRR,
            wheelRPS: packet.wheelRPS,
            isCarOnTrack: flags.isCarOnTrack,
            paused: flags.isPaused,
            isLoadingOrProcessing: flags.isLoadingOrProcessing,
            tcsActive: flags.tcsActive,
            revLimiterActive: flags.revLimiterAlertActive,
            lightsActive: flags.lightsActive,
            lowBeamActive: flags.lowBeamActive,
            highBeamActive: flags.highBeamActive,
            handbrakeActive: flags.handBrakeActive,
            asmActive: flags.asmActive,
            wheelRotationRadians: packet.wheelRotationRadians,
            sway: packet.sway,
            heave: packet.heave,
            surge: packet.surge,
            surfaceType: surfaceTypeTuple
        )
    }
}

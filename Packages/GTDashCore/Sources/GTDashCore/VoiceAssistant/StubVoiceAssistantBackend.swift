//
//  StubVoiceAssistantBackend.swift
//  GTDashCore
//
//  Ships before the real fine-tuned model is wired up. Lets the entire voice
//  pipeline (mic → STT → Packer → backend → TTS) be built and tested end-to-end
//  now, with canned/rule-based responses standing in for the real model.
//  Swapping this for OnDeviceLLMBackend later is a one-file change.
//
//  Reads data via `context.frame.*` (TelemetryFrame's own properties) rather
//  than duplicating field names — matches the real TelemetrySnapshot design.
//

import Foundation

public struct StubVoiceAssistantBackend: VoiceAssistantBackend {

    public init() {}

    // MARK: - Reactive (driver asked something)

    public func respond(to question: String, context: TelemetrySnapshot) async -> String {
        let lowercased = question.lowercased()
        let frame = context.frame

        if lowercased.contains("fuel") {
            return "You have \(Int(frame.fuelPercentage)) percent fuel."
            // Note: lap-based fuel remaining ("X laps left") isn't on TelemetryFrame
            // directly — that's computed by FuelStrategyCalculator. Wire that in here
            // once available, rather than guessing a formula in this stub.
        }

        if lowercased.contains("tyre") || lowercased.contains("tire") {
            return "Tyres: front left \(Int(frame.tyreTempFL)), front right \(Int(frame.tyreTempFR)), " +
                   "rear left \(Int(frame.tyreTempRL)), rear right \(Int(frame.tyreTempRR))."
        }

        if lowercased.contains("position") || lowercased.contains("where am i") {
            return "You're P\(frame.currentPosition) of \(frame.totalCars)."
        }

        if lowercased.contains("gap") || lowercased.contains("delta") {
            if let gap = context.gapToBest {
                return "Gap to your best: \(String(format: "%.3f", gap)) seconds."
            }
            return "No delta available yet — set a lap time first."
        }

        if lowercased.contains("lap") {
            return "You're on lap \(frame.currentLap)."
        }

        // Fallback — makes it obvious during testing that the real model isn't wired up yet.
        return "I heard: \(question). The real model isn't wired up yet."
    }

    // MARK: - Proactive (app-initiated callout, e.g. end-of-lap)

    public func processProactiveTrigger(_ triggerName: String, context: TelemetrySnapshot) async -> String? {
        let frame = context.frame

        switch triggerName {
        case "end_of_lap":
            // Simple canned status check — the real backend's job is deciding
            // whether this is even worth saying (§2.6); the stub just always speaks,
            // to make the pipeline's proactive path easy to test end-to-end.
            if frame.fuelPercentage < 15 {
                return "Fuel's getting low, think about boxing soon."
            }
            if frame.tyreTempFL > 100 || frame.tyreTempFR > 100 || frame.tyreTempRL > 100 || frame.tyreTempRR > 100 {
                return "Tyres are running hot, ease off a little."
            }
            return "Pace and fuel both looking fine."
        default:
            // Unknown trigger — nothing canned to say. Returning nil matches the
            // "is this worth mentioning" gating shape the real backend will use.
            return nil
        }
    }
}
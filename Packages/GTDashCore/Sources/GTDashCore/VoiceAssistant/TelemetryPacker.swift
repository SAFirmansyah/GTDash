import Foundation

/// Packer that converts telemetry snapshots into exact topic-conditioned prompts (§2).
public struct TelemetryPacker {

    public enum Topic {
        case fuel
        case tyres
        case box
        case gap
        case position
        case laps
        case defaultFallback
    }

    /// Detects the relevant telemetry topic from a transcribed user question (§2.2).
    public static func detectTopic(from question: String) -> Topic {
        let q = question.lowercased()

        if q.contains("fuel") || q.contains("gas") || q.contains("tank") || q.contains("refuel") || q.contains("liters") {
            return .fuel
        }
        if q.contains("tyre") || q.contains("tire") || q.contains("temp") || q.contains("temperature") || q.contains("grip") || q.contains("wear") {
            return .tyres
        }
        if q.contains("box") || q.contains("pit") || q.contains("stop") || q.contains("strategy") {
            return .box
        }
        if q.contains("gap") || q.contains("delta") || q.contains("pace") || q.contains("best") || q.contains("faster") || q.contains("slower") {
            return .gap
        }
        if q.contains("pos") || q.contains("position") || q.contains("place") || q.contains("rank") || q.contains("p1") || q.contains("p2") || q.contains("p3") {
            return .position
        }
        if q.contains("remaining") || q.contains("how many laps") || q.contains("laps left") || q.contains("laps total") {
            return .laps
        }

        return .defaultFallback
    }

    /// Packs context for a reactive question asked by the driver (§2.4).
    public static func packReactive(question: String, context: TelemetrySnapshot) -> String {
        let topic = detectTopic(from: question)
        let fields = formatFields(for: topic, context: context)

        return """
        ### Context
        \(fields)

        ### Question
        \(question)
        """
    }

    /// Packs context for a proactive event trigger initiated by the app (§2.4).
    public static func packProactive(triggerName: String, context: TelemetrySnapshot) -> String {
        let topic: Topic
        switch triggerName.lowercased() {
        case "low_fuel", "box_this_lap": topic = .fuel
        case "tyre_overheating", "tyre_warning": topic = .tyres
        case "pace_update", "delta_best": topic = .gap
        default: topic = .defaultFallback
        }

        let fields = formatFields(for: topic, context: context)

        return """
        ### Trigger: \(triggerName)

        ### Context
        \(fields)
        """
    }

    /// Formats topic-scoped fields with strict precision rules (§2.3).
    private static func formatFields(for topic: Topic, context: TelemetrySnapshot) -> String {
        var lines: [String] = []

        switch topic {
        case .fuel:
            lines.append("fuel_pct: \(Int(context.fuelPct))")
            lines.append(String(format: "fuel_laps_left: %.1f", context.fuelLapsLeft))

        case .tyres:
            lines.append("tyre_fl: \(context.tyreFL)")
            lines.append("tyre_fr: \(context.tyreFR)")
            lines.append("tyre_rl: \(context.tyreRL)")
            lines.append("tyre_rr: \(context.tyreRR)")

        case .box:
            lines.append("lap: \(context.lap)")
            lines.append("laps_total: \(context.lapsTotal)")
            lines.append(String(format: "fuel_laps_left: %.1f", context.fuelLapsLeft))

        case .gap:
            if let gap = context.gapToBest {
                lines.append(String(format: "gap_to_best: %+.3f", gap))
            } else {
                lines.append("gap_to_best: 0.000")
            }

        case .position:
            lines.append("position: \(context.position)")
            lines.append("total_cars: \(context.totalCars)")

        case .laps:
            lines.append("lap: \(context.lap)")
            lines.append("laps_total: \(context.lapsTotal)")

        case .defaultFallback:
            lines.append("lap: \(context.lap)")
            lines.append("position: \(context.position)")
        }

        return lines.joined(separator: "\n")
    }
}

import Foundation

/// Protocol abstraction for LLM backends (Stub, OnDeviceLLM, etc.) per §8.4.
public protocol VoiceAssistantBackend: Sendable {
    /// Evaluates a reactive driver question given current telemetry context.
    func respond(to question: String, context: TelemetrySnapshot) async -> String

    /// Processes a proactive telemetry trigger callout.
    func processProactiveTrigger(_ triggerName: String, context: TelemetrySnapshot) async -> String?
}

/// Rule-based fallback backend implementation (§8.4).
public struct StubVoiceAssistantBackend: VoiceAssistantBackend {
    public init() {}

    public func respond(to question: String, context: TelemetrySnapshot) async -> String {
        let topic = TelemetryPacker.detectTopic(from: question)

        switch topic {
        case .fuel:
            return String(format: "You have %d percent fuel remaining, approximately %.1f laps of running left.", Int(context.fuelPct), context.fuelLapsLeft)

        case .tyres:
            return String(format: "Front tyres are at %d and %d degrees. Rears at %d and %d. Pressures are stable.", context.tyreFL, context.tyreFR, context.tyreRL, context.tyreRR)

        case .box:
            if context.fuelLapsLeft < 2.0 {
                return String(format: "Box this lap. Fuel is critical with only %.1f laps remaining.", context.fuelLapsLeft)
            } else {
                return String(format: "Stay out. We have %.1f laps of fuel left, strategy targets lap %d.", context.fuelLapsLeft, max(1, context.lap + Int(context.fuelLapsLeft) - 1))
            }

        case .gap:
            if let gap = context.gapToBest {
                if gap < 0 {
                    return String(format: "Pace is strong. You are %.3f seconds faster than your session best.", abs(gap))
                } else {
                    return String(format: "You are currently %.3f seconds off your session best lap.", gap)
                }
            } else {
                return "No reference best lap set yet for this session."
            }

        case .position:
            return String(format: "You are currently in P%d out of %d cars on track.", context.position, context.totalCars)

        case .laps:
            return String(format: "Currently on lap %d of %d. %d laps remaining in the race.", context.lap, context.lapsTotal, max(0, context.lapsTotal - context.lap))

        case .defaultFallback:
            return String(format: "Copy that. Currently running P%d on lap %d.", context.position, context.lap)
        }
    }

    public func processProactiveTrigger(_ triggerName: String, context: TelemetrySnapshot) async -> String? {
        switch triggerName.lowercased() {
        case "low_fuel":
            return String(format: "Warning: Low fuel alert. %.1f laps remaining.", context.fuelLapsLeft)
        case "box_this_lap":
            return "Box this lap. Preparing fresh tyres and fuel."
        case "tyre_overheating":
            return String(format: "Tyre temps rising. Front left is at %d degrees. Manage inputs.", context.tyreFL)
        default:
            return nil
        }
    }
}

import Foundation

/// Protocol for AI Voice Assistant backends (§3.2).
/// Follows the build-now, swap-later pattern established by HeartRateSource.
public protocol VoiceAssistantBackend: Sendable {
    /// Generates a spoken response for a driver's question grounded in the current telemetry snapshot.
    func respond(to question: String, context: TelemetrySnapshot) async -> String

    /// Generates a spoken callout for an app-initiated proactive trigger event (§2.4).
    func processProactiveTrigger(_ triggerName: String, context: TelemetrySnapshot) async -> String?
}

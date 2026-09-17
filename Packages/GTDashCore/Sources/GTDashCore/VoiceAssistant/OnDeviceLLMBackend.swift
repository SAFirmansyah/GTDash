import Foundation
import MLXLLM
import MLXLMCommon

/// On-device LLM implementation using in-process MLX Swift inference (§3.3 & §3.4).
///
/// Runs entirely on-device — no localhost server, no network call. The earlier
/// HTTP-based version only worked in Simulator (talking to a Mac-side
/// `mlx_lm.server` process); nothing like that exists on a real iPhone, so that
/// path would have silently fallen back to the stub on every real-device request.
@available(iOS 17.0, macOS 14.0, watchOS 10.0, *)
public actor OnDeviceLLMBackend: VoiceAssistantBackend {

    /// Where the fine-tuned, MLX-converted model comes from.
    public enum ModelSource: Sendable {
        /// A model folder bundled directly into the app (Bundle.main).
        case bundled(resourceName: String)
        /// A model folder at an explicit file URL — e.g. downloaded post-install
        /// into the Documents directory, if the model turns out too large to bundle.
        case fileURL(URL)
    }

    private let modelSource: ModelSource
    private let fallbackBackend = StubVoiceAssistantBackend()

    /// Loaded lazily on first use, not at init — a driver who never taps the mic
    /// should never pay the model's load-time/memory cost. `nil` until loaded.
    private var modelContainer: ModelContainer?

    /// System prompts verbatim matching fine-tuning training (§3.3). Must stay
    /// byte-for-byte identical to what the model was actually trained on.
    public static let reactiveSystemPrompt = "You are a concise GT7 race engineer. Answer the driver in one short, natural sentence grounded strictly in telemetry."
    public static let proactiveSystemPrompt = "You are a concise GT7 race engineer. Provide a brief one-sentence tactical radio update."

    public init(modelSource: ModelSource = .bundled(resourceName: "race-engineer-qwen3-merged")) {
        self.modelSource = modelSource
    }

    /// Primary reactive Q&A pipeline (§3.3 & §3.4).
    public func respond(to question: String, context: TelemetrySnapshot) async -> String {
        let packedPrompt = TelemetryPacker.packReactive(question: question, context: context)

        guard let rawReply = await generateInference(prompt: packedPrompt, systemPrompt: Self.reactiveSystemPrompt) else {
            return await fallbackBackend.respond(to: question, context: context)
        }

        if validatePlausibility(reply: rawReply, context: context) {
            return rawReply.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            print("[OnDeviceLLMBackend] Safety net failed validation. Falling back to deterministic reply.")
            return await fallbackBackend.respond(to: question, context: context)
        }
    }

    /// Proactive event trigger pipeline (§2.4 & §2.6).
    public func processProactiveTrigger(_ triggerName: String, context: TelemetrySnapshot) async -> String? {
        let packedPrompt = TelemetryPacker.packProactive(triggerName: triggerName, context: context)

        guard let rawReply = await generateInference(prompt: packedPrompt, systemPrompt: Self.proactiveSystemPrompt) else {
            return await fallbackBackend.processProactiveTrigger(triggerName, context: context)
        }

        return rawReply.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - In-Process MLX Inference

        /// Resolves and loads the model container on first use, then reuses it for
        /// every subsequent call — this is the expensive part, done exactly once.
        private func ensureLoaded() async throws -> ModelContainer {
            if let existing = modelContainer {
                return existing
            }

            let modelURL: URL
            switch modelSource {
            case .bundled(let resourceName):
                // Look for the folder in the main app bundle
                guard let url = Bundle.main.url(forResource: resourceName, withExtension: nil) else {
                    throw OnDeviceLLMError.modelNotFound(resourceName)
                }
                modelURL = url
            case .fileURL(let url):
                modelURL = url
            }

            // 1. Wrap the local URL into a ModelConfiguration
            let configuration = ModelConfiguration(directory: modelURL)
            
            // 2. Pass the configuration to the factory
            let container = try await LLMModelFactory.shared.loadContainer(configuration: configuration)
            
            self.modelContainer = container
            return container
        }

    private func generateInference(prompt: String, systemPrompt: String) async -> String? {
        do {
            let container = try await ensureLoaded()

            let chat: [Chat.Message] = [
                .system(systemPrompt),
                .user(prompt),
            ]

            let result = try await container.perform { context in
                let input = try await context.processor.prepare(input: .init(chat: chat))
                return try MLXLMCommon.generate(
                    input: input,
                    parameters: GenerateParameters(maxTokens: 60, temperature: 0.3),
                    context: context
                )
            }

            return result.output

        } catch {
            print("[OnDeviceLLMBackend] Inference error: \(error.localizedDescription)")
            return nil
        }
    }

    // MARK: - Post-Generation Safety Net (§3.4)

    private func validatePlausibility(reply: String, context: TelemetrySnapshot) -> Bool {
        let regex = try? NSRegularExpression(pattern: "\\d+(?:\\.\\d+)?")
        let matches = regex?.matches(in: reply, range: NSRange(reply.startIndex..., in: reply)) ?? []

        let extractedNumbers = matches.compactMap { match -> Double? in
            if let range = Range(match.range, in: reply) {
                return Double(reply[range])
            }
            return nil
        }

        guard !extractedNumbers.isEmpty else {
            return true
        }

        // Reads through context.frame, matching the real TelemetrySnapshot shape
        // (frame + gapToBest), not a flat struct with its own duplicated fields.
        let frame = context.frame
        var validSnapshotNumbers: [Double] = [
            Double(frame.currentLap),
            Double(frame.lapsInRace),
            Double(frame.currentPosition),
            Double(frame.totalCars),
            Double(Int(frame.fuelPercentage)),
            Double(frame.tyreTempFL),
            Double(frame.tyreTempFR),
            Double(frame.tyreTempRL),
            Double(frame.tyreTempRR),
        ]

        // Only include gapToBest when it's genuinely available — defaulting a
        // missing value to 0 would let the model say "0" and always pass,
        // silently widening the safety net's blind spot exactly when there's
        // no ground truth to check against.
        if let gap = context.gapToBest {
            validSnapshotNumbers.append(Double(gap))
        }

        for num in extractedNumbers {
            let isPlausible = validSnapshotNumbers.contains { val in
                abs(val - num) <= 2.5 || (num > 0 && abs(val - num) / num <= 0.1)
            }
            if !isPlausible {
                print("[SafetyNet Warning] Extracted number \(num) not found in snapshot ground truth.")
                return false
            }
        }

        return true
    }
}

public enum OnDeviceLLMError: Error {
    case modelNotFound(String)
}

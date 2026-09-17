import Foundation

/// On-device LLM implementation connecting to fine-tuned model / local inference backend (§3.3 & §3.4).
@available(iOS 17.0, macOS 12.0, watchOS 8.0, *)
public actor OnDeviceLLMBackend: VoiceAssistantBackend {

    public enum EngineConfig: Sendable {
        /// Local REST endpoint (e.g., MLX-LM server at http://127.0.0.1:8080/v1/chat/completions)
        case endpoint(url: URL, modelName: String)
        /// Direct local model file path on disk
        case localModelFile(path: String)
    }

    private let config: EngineConfig
    private let fallbackBackend = StubVoiceAssistantBackend()
    private var isLoaded = false

    /// System prompts verbatim matching fine-tuning training (§3.3).
    public static let reactiveSystemPrompt = "You are a concise GT7 race engineer. Answer the driver in one short, natural sentence grounded strictly in telemetry."
    public static let proactiveSystemPrompt = "You are a concise GT7 race engineer. Provide a brief one-sentence tactical radio update."

    public init(config: EngineConfig = .endpoint(
        url: URL(string: "http://127.0.0.1:8080/v1/chat/completions")!,
        modelName: "mlx_model"
    )) {
        self.config = config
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

    // MARK: - Inference Engine

    private func generateInference(prompt: String, systemPrompt: String) async -> String? {
        switch config {
        case .endpoint(let url, let modelName):
            return await callHttpInferenceServer(url: url, modelName: modelName, prompt: prompt, systemPrompt: systemPrompt)

        case .localModelFile(let path):
            if let defaultUrl = URL(string: "http://127.0.0.1:8080/v1/chat/completions") {
                return await callHttpInferenceServer(url: defaultUrl, modelName: path, prompt: prompt, systemPrompt: systemPrompt)
            }
            return nil
        }
    }

    private func callHttpInferenceServer(url: URL, modelName: String, prompt: String, systemPrompt: String) async -> String? {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 3.0 // Low latency cap for live racing

        // Format payload to standard OpenAI Chat Completions for MLX-LM server
        let jsonPayload: [String: Any] = [
            "model": modelName,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": prompt]
            ],
            "temperature": 0.3,
            "max_tokens": 60,
            "stream": false
        ]

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: jsonPayload)
            let (data, response) = try await URLSession.shared.data(for: request)

            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                print("[OnDeviceLLMBackend] Server returned status code: \((response as? HTTPURLResponse)?.statusCode ?? 0)")
                return nil
            }

            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let choices = json["choices"] as? [[String: Any]],
               let firstMessage = choices.first?["message"] as? [String: Any],
               let content = firstMessage["content"] as? String {
                return content
            }
        } catch {
            print("[OnDeviceLLMBackend] HTTP Inference Error: \(error.localizedDescription)")
        }

        return nil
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

        let validSnapshotNumbers: [Double] = [
            Double(context.lap),
            Double(context.lapsTotal),
            Double(context.position),
            Double(context.totalCars),
            Double(Int(context.fuelPct)),
            Double(context.fuelLapsLeft),
            Double(context.tyreFL),
            Double(context.tyreFR),
            Double(context.tyreRL),
            Double(context.tyreRR),
            Double(context.gapToBest ?? 0)
        ]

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
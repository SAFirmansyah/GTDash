import Foundation

/// HTTP client implementation interfacing with locally served MLX LM server endpoint.
public struct OnDeviceLLMBackend: VoiceAssistantBackend {
    private let serverURL: URL

    public init(serverURL: URL = URL(string: "http://127.0.0.1:8080/v1/chat/completions")!) {
        self.serverURL = serverURL
    }

    public func respond(to question: String, context: TelemetrySnapshot) async -> String {
        let promptPayload = TelemetryPacker.packReactive(question: question, context: context)
        return await sendRequest(prompt: promptPayload)
    }

    public func processProactiveTrigger(_ triggerName: String, context: TelemetrySnapshot) async -> String? {
        let promptPayload = TelemetryPacker.packProactive(triggerName: triggerName, context: context)
        let reply = await sendRequest(prompt: promptPayload)
        return reply.isEmpty ? nil : reply
    }

    private func sendRequest(prompt: String) async -> String {
        var request = URLRequest(url: serverURL)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "messages": [
                ["role": "system", "content": "You are a concise, professional F1/GT3 race engineer."],
                ["role": "user", "content": prompt]
            ],
            "max_tokens": 64,
            "temperature": 0.3
        ]

        guard let jsonData = try? JSONSerialization.data(withJSONObject: body) else {
            return "Error formatting request."
        }
        request.httpBody = jsonData

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let httpResp = response as? HTTPURLResponse, (200...299).contains(httpResp.statusCode) else {
                return "Backend server error."
            }

            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let choices = json["choices"] as? [[String: Any]],
               let firstChoice = choices.first,
               let message = firstChoice["message"] as? [String: Any],
               let content = message["content"] as? String {
                return content.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        } catch {
            return "Unable to connect to race engineer model."
        }

        return "No response received."
    }
}

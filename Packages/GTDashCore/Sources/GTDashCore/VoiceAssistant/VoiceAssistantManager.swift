import Foundation
import Speech
import AVFoundation

/// Assistant execution state.
public enum VoiceAssistantState: Equatable, Sendable {
    case idle
    case listening
    case processing
    case speaking(text: String)
    case error(message: String)
}

/// Main coordinator managing STT, LLM inference, and TTS playback (§4 & §5).
@available(iOS 17.0, macOS 14.0, watchOS 10.0, *)
@MainActor
public class VoiceAssistantManager: ObservableObject {

    @Published public private(set) var state: VoiceAssistantState = .idle
    @Published public var lastTranscribedText: String = ""
    @Published public var lastSpokenReply: String = ""

    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let audioEngine = AVAudioEngine()
    private let speechSynthesizer = AVSpeechSynthesizer()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?

    public var backend: VoiceAssistantBackend

    public init(backend: VoiceAssistantBackend = StubVoiceAssistantBackend()) {
        self.backend = backend
    }

    /// Requests Microphone and Speech Recognition permissions (§6).
    public func requestPermissions() async -> Bool {
        let micGranted = await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }

        let speechGranted = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }

        return micGranted && speechGranted
    }

    /// Toggles mic recording (Tap-to-toggle interaction model per §4).
    public func toggleListening(currentTelemetry: TelemetrySnapshot) async {
        if state == .listening {
            await stopListeningAndSubmit(currentTelemetry: currentTelemetry)
        } else if state == .idle {
            startListening()
        }
    }

    /// Starts Speech-to-Text recording (§4).
    public func startListening() {
        guard state == .idle else { return }
        
        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            state = .error(message: "Speech recognizer unavailable")
            return
        }

        do {
            #if os(iOS) || os(watchOS) || os(tvOS)
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.playAndRecord, mode: .measurement, options: .defaultToSpeaker)
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
            #endif

            recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
            guard let request = recognitionRequest else { return }

            // Enforce on-device recognition for privacy & low latency (§4)
            request.requiresOnDeviceRecognition = true
            request.shouldReportPartialResults = true

            let inputNode = audioEngine.inputNode
            let recordingFormat = inputNode.outputFormat(forBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
                request.append(buffer)
            }

            audioEngine.prepare()
            try audioEngine.start()

            state = .listening
            lastTranscribedText = ""

            recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
                guard let self = self else { return }
                if let result = result {
                    Task { @MainActor in
                        self.lastTranscribedText = result.bestTranscription.formattedString
                    }
                }
                if error != nil {
                    Task { @MainActor in
                        self.stopAudioEngine()
                    }
                }
            }
        } catch {
            state = .error(message: "Audio Engine error: \(error.localizedDescription)")
            stopAudioEngine()
        }
    }

    /// Stops recording and submits query to LLM backend (§4).
    public func stopListeningAndSubmit(currentTelemetry: TelemetrySnapshot) async {
        stopAudioEngine()

        let question = lastTranscribedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else {
            state = .idle
            return
        }

        state = .processing

        let reply = await backend.respond(to: question, context: currentTelemetry)
        lastSpokenReply = reply

        speak(text: reply)
    }

    /// Triggers a proactive callout event (§2.4).
    public func triggerProactiveCallout(name: String, currentTelemetry: TelemetrySnapshot) async {
        guard state == .idle else { return }

        state = .processing
        if let reply = await backend.processProactiveTrigger(name, context: currentTelemetry) {
            lastSpokenReply = reply
            speak(text: reply)
        } else {
            state = .idle
        }
    }

    /// Speaks reply text via Text-to-Speech (§5).
    public func speak(text: String) {
        state = .speaking(text: text)

        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")

        speechSynthesizer.speak(utterance)

        // Reset state after estimated speaking duration
        let duration = Double(text.count) * 0.06 + 1.0
        Task {
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            if case .speaking = self.state {
                self.state = .idle
            }
        }
    }

    private func stopAudioEngine() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
    }
}

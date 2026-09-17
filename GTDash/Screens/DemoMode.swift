//
//  DemoMode.swift
//  GTDash
//
//  Created by Satria Adi Firmansyah on 16/09/26.
//

import SwiftUI
import GTDashCore

/// Dedicated Demo Mode Screen (§4 Demo Mode Spec).
/// Runs the full `SprintMode` dashboard and voice assistant pipeline against
/// synthetic dynamic 60Hz telemetry and `LiveDeltaEngine` without requiring a PS5 console.
public struct DemoMode: View {
    @Environment(\.dismiss) private var dismiss

    // MARK: - State Management
    @State private var currentFrame: TelemetryFrame? = nil
    @State private var mockGenerator = MockTelemetryGenerator()
    @State private var isLiveMockActive = true

    @State private var liveDeltaEngine = LiveDeltaEngine()
    @State private var deltaResult = LiveDeltaEngine.DeltaResult(
        deltaSeconds: nil,
        formattedDelta: "--.---",
        isFasterThanBest: nil
    )

    @StateObject private var voiceAssistant = VoiceAssistantManager(backend: OnDeviceLLMBackend())
    @State private var isShowingVoiceSheet = false

    // 60Hz timer publisher matching ContentView pattern
    let timer = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    // MARK: - Static Preview Initializer
    private var isStaticPreview: Bool

    public init(
        frame: TelemetryFrame? = nil,
        deltaResult: LiveDeltaEngine.DeltaResult = LiveDeltaEngine.DeltaResult(
            deltaSeconds: 0.755,
            formattedDelta: "+0,755",
            isFasterThanBest: false
        ),
        isStaticPreview: Bool = false
    ) {
        self._currentFrame = State(initialValue: frame)
        self._deltaResult = State(initialValue: deltaResult)
        self.isStaticPreview = isStaticPreview
    }

    public var body: some View {
        ZStack(alignment: .top) {
            // Main SprintMode Dashboard
            SprintMode(
                frame: currentFrame,
                deltaResult: deltaResult
            )
            .onReceive(timer) { _ in
                if isLiveMockActive && !isStaticPreview {
                    let newFrame = mockGenerator.nextFrame()
                    currentFrame = newFrame

                    let evaluatedResult = liveDeltaEngine.evaluate(frame: newFrame)
                    if let _ = evaluatedResult.deltaSeconds {
                        deltaResult = evaluatedResult
                    } else {
                        // Dynamic synthetic delta oscillation during demo mode showcase
                        let t = Float(newFrame.packetId) * 0.03
                        let simulatedDelta = sin(t) * 0.45 + cos(t * 0.7) * 0.25
                        let isFaster = simulatedDelta < 0
                        let formatted = String(format: "%@%.3f", simulatedDelta >= 0 ? "+" : "", simulatedDelta)
                        deltaResult = LiveDeltaEngine.DeltaResult(
                            deltaSeconds: simulatedDelta,
                            formattedDelta: formatted,
                            isFasterThanBest: isFaster
                        )
                    }
                }
            }

            // Overlay Controls & Indicators (Exit Button & DEMO Badge)
            HStack {
                // Exit Path (§4.4)
                Button {
                    isLiveMockActive = false
                    dismiss()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .bold))
                        Text("EXIT DEMO")
                            .font(GTFont.monoUnit(size: 11))
                    }
                    .foregroundColor(.white.opacity(0.85))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.6))
                            .overlay(
                                Capsule()
                                    .stroke(Color.gray.opacity(0.5), lineWidth: 1)
                            )
                    )
                }

                Spacer()

                // Voice Assistant Status / Mic Trigger (§2.2)
                Button {
                    Task {
                        if let frame = currentFrame {
                            let snapshot = TelemetrySnapshot(frame: frame, gapToBest: deltaResult.deltaSeconds)
                            await voiceAssistant.toggleListening(currentTelemetry: snapshot)
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: voiceAssistantIcon)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(voiceAssistantColor)
                        Text(voiceAssistantStatusText)
                            .font(GTFont.monoUnit(size: 10))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.7))
                            .overlay(
                                Capsule()
                                    .stroke(voiceAssistantColor.opacity(0.8), lineWidth: 1)
                            )
                    )
                }

                Spacer()

                // On-Screen "DEMO" Indicator Badge (§4.3)
                HStack(spacing: 5) {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 6, height: 6)
                    Text("DEMO MODE")
                        .font(GTFont.monoUnit(size: 10))
                        .foregroundColor(Color(hex: "#FF453A"))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.75))
                        .overlay(
                            Capsule()
                                .stroke(Color(hex: "#FF453A").opacity(0.6), lineWidth: 1)
                        )
                )
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)

            // Voice Assistant Spoken Reply Toast overlay if active
            if case .speaking(let replyText) = voiceAssistant.state {
                VStack {
                    Spacer()
                    HStack(spacing: 8) {
                        Image(systemName: "waveform")
                            .foregroundColor(.cyan)
                        Text(replyText)
                            .font(GTFont.monoUnit(size: 13))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color.black.opacity(0.85))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(Color.cyan.opacity(0.6), lineWidth: 1)
                            )
                    )
                    .padding(.bottom, 24)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .navigationBarBackButtonHidden(true)
        .onAppear {
            if !isStaticPreview {
                liveDeltaEngine.reset()
                isLiveMockActive = true
            }
        }
        .onDisappear {
            isLiveMockActive = false
        }
    }

    // MARK: - Voice Assistant Helpers

    private var voiceAssistantIcon: String {
        switch voiceAssistant.state {
        case .listening: return "mic.fill"
        case .processing: return "brain.head.profile"
        case .speaking: return "speaker.wave.2.fill"
        case .error: return "exclamationmark.triangle.fill"
        case .idle: return "mic"
        }
    }

    private var voiceAssistantColor: Color {
        switch voiceAssistant.state {
        case .listening: return .red
        case .processing: return .orange
        case .speaking: return .cyan
        case .error: return .yellow
        case .idle: return .gray
        }
    }

    private var voiceAssistantStatusText: String {
        switch voiceAssistant.state {
        case .listening: return "LISTENING…"
        case .processing: return "THINKING…"
        case .speaking: return "ASSISTANT"
        case .error(let msg): return "ERROR: \(msg)"
        case .idle: return "TAP MIC FOR AI"
        }
    }
}

#Preview(traits: .landscapeLeft) {
    DemoMode(isStaticPreview: true)
}

#Preview("Faster than best", traits: .landscapeLeft) {
    DemoMode(
        deltaResult: LiveDeltaEngine.DeltaResult(
            deltaSeconds: -0.245,
            formattedDelta: "-0,245",
            isFasterThanBest: true
        ),
        isStaticPreview: true
    )
}

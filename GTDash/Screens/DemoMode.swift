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

}

#Preview(traits: .landscapeLeft) {
    DemoMode(isStaticPreview: false)
}

#Preview("Faster than best", traits: .landscapeLeft) {
    DemoMode(
        deltaResult: LiveDeltaEngine.DeltaResult(
            deltaSeconds: -0.245,
            formattedDelta: "-0,245",
            isFasterThanBest: true
        ),
        isStaticPreview: false
    )
}

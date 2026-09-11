import SwiftUI
import GTDashCore

struct ContentView: View {
    @State private var telemetryFrame: TelemetryFrame? = nil
    @State private var mockGenerator = MockTelemetryGenerator()
    @State private var isLiveMockActive = true

    let timer = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    var body: some View {
        SprintMode(frame: telemetryFrame)
            .onReceive(timer) { _ in
                if isLiveMockActive {
                    telemetryFrame = mockGenerator.nextFrame()
                }
            }
    }
}

#Preview {
    ContentView()
        .previewInterfaceOrientation(.landscapeLeft)
}

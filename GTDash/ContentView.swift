import SwiftUI
import GTDashCore

struct ContentView: View {
    @State private var connectionState: GT7ConnectionState = .idle
    @State private var ipAddress: String = "192.168.1.50"
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: "gauge.with.dots.needle.bottom.50percent")
                    .font(.system(size: 64))
                    .foregroundStyle(.tint)
                
                Text("GTDash Racing Dashboard")
                    .font(.largeTitle.bold())
                
                Text("Gran Turismo 7 Telemetry HUD")
                    .foregroundStyle(.secondary)
                
                HStack {
                    TextField("PlayStation 5 IP Address", text: $ipAddress)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 250)
                    
                    Button("Connect") {
                        // Connect logic
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding()
            }
            .padding()
        }
    }
}

#Preview {
    ContentView()
}

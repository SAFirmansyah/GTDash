import SwiftUI

public struct Indicator_Lights: View {
    public var isActive: Bool
    public var isHighBeam: Bool

    public init(isActive: Bool = true, isHighBeam: Bool = false) {
        self.isActive = isActive
        self.isHighBeam = isHighBeam
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(GTColor.indicatorBackground)
            Image(systemName: isHighBeam ? "headlights.beam.high.fill" : "headlights.beam.low.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Color.white.opacity(isActive ? 1.0 : 0.1))
        }
        .frame(width: 34, height: 34)
    }
}

#Preview {
    HStack {
        Indicator_Lights(isActive: true)
        Indicator_Lights(isActive: false)
    }
    .padding()
    .background(Color.black)
}

import SwiftUI

public struct Indicator_Handbrake: View {
    public var isActive: Bool

    public init(isActive: Bool = false) {
        self.isActive = isActive
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(GTColor.indicatorBackground)
            Image(systemName: "exclamationmark.circle")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Color.white.opacity(isActive ? 1.0 : 0.1))
        }
        .frame(width: 34, height: 34)
    }
}

#Preview {
    HStack {
        Indicator_Handbrake(isActive: true)
        Indicator_Handbrake(isActive: false)
    }
    .padding()
    .background(Color.black)
}

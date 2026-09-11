import SwiftUI

public struct Indicator_ASM: View {
    public var isActive: Bool

    public init(isActive: Bool = false) {
        self.isActive = isActive
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(GTColor.indicatorBackground)
            Image(systemName: "steeringwheel")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Color.white.opacity(isActive ? 1.0 : 0.1))
        }
        .frame(width: 34, height: 34)
    }
}

#Preview {
    HStack {
        Indicator_ASM(isActive: true)
        Indicator_ASM(isActive: false)
    }
    .padding()
    .background(Color.black)
}

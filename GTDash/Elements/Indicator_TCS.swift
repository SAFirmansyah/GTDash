import SwiftUI

public struct Indicator_TCS: View {
    public var isActive: Bool

    public init(isActive: Bool = false) {
        self.isActive = isActive
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(GTColor.indicatorBackground)
            Image(systemName: "car.side.hill.down")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Color.white.opacity(isActive ? 1.0 : 0.1))
        }
        .frame(width: 34, height: 34)
    }
}

#Preview {
    HStack {
        Indicator_TCS(isActive: true)
        Indicator_TCS(isActive: false)
    }
    .padding()
    .background(Color.black)
}

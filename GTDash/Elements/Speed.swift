import SwiftUI

public struct Speed: View {
    public var speedKmh: Float

    public init(speedKmh: Float = 242.8) {
        self.speedKmh = speedKmh
    }

    public var body: some View {
        VStack(spacing: 2) {
            Text("SPEED")
                .font(GTFont.monoTitle(size: 12))
                .foregroundStyle(GTColor.textWhite)
            Text(String(format: "%.1f", speedKmh))
                .font(GTFont.monoContent(size: 40))
                .foregroundStyle(GTColor.textWhite)
        }
    }
}

#Preview {
    Speed()
        .padding()
        .background(Color.black)
}

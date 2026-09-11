import SwiftUI

public struct Brake: View {
    public var percentage: Float // 0.0 to 100.0

    public init(percentage: Float = 0.0) {
        self.percentage = percentage
    }

    public var body: some View {
        GeometryReader { geo in
            let fillHeight = CGFloat(max(0, min(100, percentage)) / 100.0) * geo.size.height
            
            ZStack(alignment: .bottom) {
                // Card Background
                LinearGradient(
                    gradient: Gradient(stops: [
                        .init(color: Color(hex: "303030"), location: 0.0),
                        .init(color: Color(hex: "101010"), location: 0.4),
                        .init(color: Color(hex: "101010"), location: 1.0)
                    ]),
                    startPoint: .top,
                    endPoint: .bottom
                )
                
                // Vertical Bar Fill
                Rectangle()
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [GTColor.brakeFill.opacity(0.8), GTColor.brakeFill]),
                            startPoint: .bottom,
                            endPoint: .top
                        )
                    )
                    .frame(height: fillHeight)
                
                // Overlay Title
                VStack {
                    Text("BRK")
                        .font(GTFont.monoTitle(size: 12))
                        .foregroundStyle(GTColor.textWhite)
                        .padding(.top, 10)
                    Spacer()
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .overlay(
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(Color.white.opacity(0.4), lineWidth: 1)
            )
        }
        .frame(width: 80, height: 200)
    }
}

#Preview {
    Brake(percentage: 80)
        .padding()
        .background(Color.black)
}

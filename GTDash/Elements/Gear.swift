import SwiftUI

public struct Gear: View {
    public var currentGear: Int // 0 = R, 15 = N, 1-8 = gear

    public init(currentGear: Int = 5) {
        self.currentGear = currentGear
    }

    private var gearString: String {
        switch currentGear {
        case 0: return "R"
        case 15: return "N"
        default: return "\(currentGear)"
        }
    }

    public var body: some View {
        VStack(spacing: -30) {
            Text("GEAR")
                .font(GTFont.monoTitle(size: 12))
                .foregroundStyle(GTColor.textWhite)
            Text(gearString)
                .font(GTFont.monoContent(size: 170))
                .foregroundStyle(GTColor.textWhite)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
        }
        .padding(.bottom, -40)
    }
}

#Preview {
    Gear()
        .padding()
        .background(Color.black)
}

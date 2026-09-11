import SwiftUI

public struct Lap_Prev: View {
    public var timeString: String

    public init(timeString: String = "1:50,807") {
        self.timeString = timeString
    }

    public var body: some View {
        VStack(spacing: 2) {
            Text("PREV LAP")
                .font(GTFont.monoTitle(size: 14))
                .foregroundStyle(GTColor.textWhite)
            Text(timeString)
                .font(GTFont.monoContent(size: 36))
                .foregroundStyle(GTColor.textWhite)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
        .frame(width: 250, height: 70)
        .dashCard(cornerRadius: 7)
    }
}

#Preview {
    Lap_Prev()
        .padding()
        .background(Color.black)
}

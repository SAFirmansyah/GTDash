import SwiftUI

public struct InGame_Clock: View {
    public var timeString: String

    public init(timeString: String = "13:55") {
        self.timeString = timeString
    }

    public var body: some View {
        VStack(spacing: 2) {
            Text("CLOCK")
                .font(GTFont.monoTitle(size: 12))
                .foregroundStyle(GTColor.textWhite)
            Text(timeString)
                .font(GTFont.monoContent(size: 20))
                .foregroundStyle(GTColor.textWhite)
        }
        .frame(width: 70, height: 50)
        .dashCard(cornerRadius: 7)
    }
}

#Preview {
    InGame_Clock()
        .padding()
        .background(Color.black)
}

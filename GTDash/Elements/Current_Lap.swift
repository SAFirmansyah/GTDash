import SwiftUI

public struct Current_Lap: View {
    public var currentLap: Int16

    public init(currentLap: Int16 = 18) {
        self.currentLap = currentLap
    }

    public var body: some View {
        VStack(spacing: 2) {
            Text("LAP#")
                .font(GTFont.monoTitle(size: 12))
                .foregroundStyle(GTColor.textWhite)
            Text("\(currentLap)")
                .font(GTFont.monoContent(size: 36))
                .foregroundStyle(GTColor.textWhite)
        }
        .frame(width: 80, height: 60)
        .dashCard(cornerRadius: 7)
    }
}

#Preview {
    Current_Lap()
        .padding()
        .background(Color.black)
}

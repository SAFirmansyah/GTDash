import SwiftUI

public struct Race_Laps: View {
    public var lapsInRace: Int16

    public init(lapsInRace: Int16 = 30) {
        self.lapsInRace = lapsInRace
    }

    public var body: some View {
        VStack(spacing: 2) {
            Text("LAPS")
                .font(GTFont.monoTitle(size: 12))
                .foregroundStyle(GTColor.textWhite)
            Text("\(lapsInRace)")
                .font(GTFont.monoContent(size: 36))
                .foregroundStyle(GTColor.textWhite)
        }
        .frame(width: 80, height: 60)
        .dashCard(cornerRadius: 7)
    }
}

#Preview {
    Race_Laps()
        .padding()
        .background(Color.black)
}

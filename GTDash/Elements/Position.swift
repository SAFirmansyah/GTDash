import SwiftUI

public struct Position: View {
    public var position: Int16

    public init(position: Int16 = 16) {
        self.position = position
    }

    public var body: some View {
        VStack(spacing: 2) {
            Text("POS")
                .font(GTFont.monoTitle(size: 12))
                .foregroundStyle(GTColor.textWhite)
            Text("\(position)")
                .font(GTFont.monoContent(size: 36))
                .foregroundStyle(GTColor.textWhite)
        }
        .frame(width: 80, height: 60)
        .dashCard(cornerRadius: 7)
    }
}

#Preview {
    Position()
        .padding()
        .background(Color.black)
}

import SwiftUI

public struct RPM: View {
    public var rpm: Float

    public init(rpm: Float = 6789) {
        self.rpm = rpm
    }

    public var body: some View {
        VStack(spacing: 2) {
            Text("RPM")
                .font(GTFont.monoTitle(size: 12))
                .foregroundStyle(GTColor.textWhite)
            Text("\(Int(rpm))")
                .font(GTFont.monoContent(size: 24))
                .foregroundStyle(GTColor.textWhite)
        }
        .padding(.bottom, -10)
    }
}

#Preview {
    RPM()
        .padding()
        .background(Color.black)
}

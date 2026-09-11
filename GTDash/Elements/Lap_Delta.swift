import SwiftUI

public struct Lap_Delta: View {
    public var deltaSeconds: Float?
    public var deltaString: String

    public init(deltaSeconds: Float? = 0.755, deltaString: String = "+0,755") {
        self.deltaSeconds = deltaSeconds
        self.deltaString = deltaString
    }

    private var deltaColor: Color {
        guard let delta = deltaSeconds else { return .white }
        return delta < 0 ? .green : .yellow
    }

    public var body: some View {
        VStack(spacing: 2) {
            Text("DELTA")
                .font(GTFont.monoTitle(size: 14))
                .foregroundStyle(.secondary)
            Text(deltaString)
                .font(GTFont.monoContent(size: 36))
                .foregroundStyle(deltaColor)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
        .frame(width: 250, height: 70)
        .dashCard(cornerRadius: 7)
    }
}

#Preview {
    HStack {
        Lap_Delta(deltaSeconds: 0.755, deltaString: "+0,755")
        Lap_Delta(deltaSeconds: -0.245, deltaString: "-0,245")
    }
    .padding()
    .background(Color.black)
}

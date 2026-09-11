import SwiftUI
import GTDashCore

public struct Lap_Delta: View {
    public var result: LiveDeltaEngine.DeltaResult

    public init(result: LiveDeltaEngine.DeltaResult = LiveDeltaEngine.DeltaResult(deltaSeconds: 0.755, formattedDelta: "+0,755", isFasterThanBest: false)) {
        self.result = result
    }

    private var deltaColor: Color {
        guard let isFaster = result.isFasterThanBest else { return .white }
        return isFaster ? .green : .yellow
    }

    public var body: some View {
        VStack(spacing: 2) {
            Text("DELTA")
                .font(GTFont.monoTitle(size: 14))
                .foregroundStyle(GTColor.textWhite)
            Text(result.formattedDelta)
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
        Lap_Delta(result: LiveDeltaEngine.DeltaResult(deltaSeconds: 0.755, formattedDelta: "+0,755", isFasterThanBest: false))
        Lap_Delta(result: LiveDeltaEngine.DeltaResult(deltaSeconds: -0.245, formattedDelta: "-0,245", isFasterThanBest: true))
    }
    .padding()
    .background(Color.black)
}

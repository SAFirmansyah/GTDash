import SwiftUI

public struct Fuel_Sys: View {
    public var fuelLeftPercentage: Float
    public var fuelPerLapPercentage: Float
    public var lapsLeft: Float

    public init(fuelLeftPercentage: Float = 49, fuelPerLapPercentage: Float = 11, lapsLeft: Float = 4.5) {
        self.fuelLeftPercentage = fuelLeftPercentage
        self.fuelPerLapPercentage = fuelPerLapPercentage
        self.lapsLeft = lapsLeft
    }

    public var body: some View {
        VStack(spacing: 4) {
            Text("FUEL")
                .font(GTFont.monoTitle(size: 12))
                .foregroundStyle(GTColor.textWhite)

            HStack(alignment: .bottom, spacing: 0) {
                // Column 1: FUEL LEFT
                VStack(spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 1) {
                        Text("\(Int(fuelLeftPercentage))")
                            .font(GTFont.monoContent(size: 36))
                        Text("%")
                            .font(GTFont.monoUnit(size: 12))
                    }
                    Text("FUEL LEFT")
                        .font(GTFont.monoSubtitle(size: 10))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)

                // Column 2: PER LAP
                VStack(spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 1) {
                        Text("\(Int(fuelPerLapPercentage))")
                            .font(GTFont.monoContent(size: 36))
                        Text("%")
                            .font(GTFont.monoUnit(size: 12))
                    }
                    Text("PER LAP")
                        .font(GTFont.monoSubtitle(size: 10))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)

                // Column 3: LAPS LEFT
                VStack(spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 1) {
                        Text(String(format: "%.1f", lapsLeft))
                            .font(GTFont.monoContent(size: 36))
                    }
                    Text("LAPS LEFT")
                        .font(GTFont.monoSubtitle(size: 10))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
            .foregroundStyle(GTColor.textWhite)
        }
        .padding(.horizontal, 8)
        .frame(width: 250, height: 80)
        .dashCard(cornerRadius: 7)
    }
}

#Preview {
    Fuel_Sys()
        .padding()
        .background(Color.black)
}

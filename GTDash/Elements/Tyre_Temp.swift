import SwiftUI

public struct Tyre_Temp: View {
    public var tyreTempFL: Float
    public var tyreTempFR: Float
    public var tyreTempRL: Float
    public var tyreTempRR: Float

    public init(tyreTempFL: Float = 94, tyreTempFR: Float = 88, tyreTempRL: Float = 81, tyreTempRR: Float = 79) {
        self.tyreTempFL = tyreTempFL
        self.tyreTempFR = tyreTempFR
        self.tyreTempRL = tyreTempRL
        self.tyreTempRR = tyreTempRR
    }

    public var body: some View {
        VStack(spacing: 8) {
            Text("TYRE")
                .font(GTFont.monoTitle(size: 12))
                .foregroundStyle(GTColor.textWhite)

            ZStack {
                // Chassis Axle Graphic
                ChassisGraphic()
                    .stroke(Color.white.opacity(0.4), lineWidth: 3)
                    .frame(width: 80, height: 90)

                // 2x2 Wheel Grid with Temp Labels
                VStack(spacing: 16) {
                    // Front Axle
                    HStack(spacing: 8) {
                        // FL Temp Text
                        HStack(spacing: 2) {
                            Text("\(Int(tyreTempFL))")
                                .font(GTFont.monoContent(size: 16))
                            Text("°C")
                                .font(GTFont.monoUnit(size: 16))
                        }
                        .foregroundStyle(GTColor.textWhite)

                        SingleTyreBox(label: "FL", temp: tyreTempFL)

                        Spacer().frame(width: 30)

                        SingleTyreBox(label: "FR", temp: tyreTempFR)

                        // FR Temp Text
                        HStack(spacing: 2) {
                            Text("\(Int(tyreTempFR))")
                                .font(GTFont.monoContent(size: 16))
                            Text("°C")
                                .font(GTFont.monoUnit(size: 16))
                        }
                        .foregroundStyle(GTColor.textWhite)
                    }

                    // Rear Axle
                    HStack(spacing: 8) {
                        // RL Temp Text
                        HStack(spacing: 2) {
                            Text("\(Int(tyreTempRL))")
                                .font(GTFont.monoContent(size: 16))
                            Text("°C")
                                .font(GTFont.monoUnit(size: 16))
                        }
                        .foregroundStyle(GTColor.textWhite)

                        SingleTyreBox(label: "RL", temp: tyreTempRL)

                        Spacer().frame(width: 30)

                        SingleTyreBox(label: "RR", temp: tyreTempRR)

                        // RR Temp Text
                        HStack(spacing: 2) {
                            Text("\(Int(tyreTempRR))")
                                .font(GTFont.monoContent(size: 16))
                            Text("°C")
                                .font(GTFont.monoUnit(size: 16))
                        }
                        .foregroundStyle(GTColor.textWhite)
                    }
                }
            }
        }
        .frame(width: 250, height: 180)
        .dashCard(cornerRadius: 7)
    }
}

struct SingleTyreBox: View {
    let label: String
    let temp: Float

    var body: some View {
        let colors = GTColor.tyreColors(temp: temp)
        
        ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(colors.fill)
            Text(label)
                .font(GTFont.monoTitle(size: 12))
                .foregroundStyle(Color.black.opacity(0.8))
        }
        .frame(width: 40, height: 70)
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(colors.stroke, lineWidth: 3)
        )
    }
}

struct ChassisGraphic: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        // Front Axle
        path.move(to: CGPoint(x: 0, y: rect.height * 0.2))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height * 0.2))
        // Rear Axle
        path.move(to: CGPoint(x: 0, y: rect.height * 0.8))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height * 0.8))
        // Drive Shaft / Spine
        path.move(to: CGPoint(x: rect.width * 0.5, y: rect.height * 0.2))
        path.addLine(to: CGPoint(x: rect.width * 0.5, y: rect.height * 0.8))
        return path
    }
}

#Preview {
    Tyre_Temp()
        .padding()
        .background(Color.black)
}

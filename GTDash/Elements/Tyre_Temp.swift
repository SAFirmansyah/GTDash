import SwiftUI

public struct Tyre_Temp: View {
    public var tempFL: Float
    public var tempFR: Float
    public var tempRL: Float
    public var tempRR: Float

    public init(tempFL: Float = 94, tempFR: Float = 88, tempRL: Float = 81, tempRR: Float = 79) {
        self.tempFL = tempFL
        self.tempFR = tempFR
        self.tempRL = tempRL
        self.tempRR = tempRR
    }

    public var body: some View {
        VStack(spacing: 8) {
            Text("TYRE")
                .font(GTFont.monoTitle(size: 12))
                .foregroundStyle(.secondary)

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
                            Text("\(Int(tempFL))")
                                .font(GTFont.monoContent(size: 16))
                            Text("°C")
                                .font(GTFont.monoUnit(size: 16))
                        }
                        .foregroundStyle(GTColor.textWhite)

                        SingleTyreBox(label: "FL", temp: tempFL)

                        Spacer().frame(width: 30)

                        SingleTyreBox(label: "FR", temp: tempFR)

                        // FR Temp Text
                        HStack(spacing: 2) {
                            Text("\(Int(tempFR))")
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
                            Text("\(Int(tempRL))")
                                .font(GTFont.monoContent(size: 16))
                            Text("°C")
                                .font(GTFont.monoUnit(size: 16))
                        }
                        .foregroundStyle(GTColor.textWhite)

                        SingleTyreBox(label: "RL", temp: tempRL)

                        Spacer().frame(width: 30)

                        SingleTyreBox(label: "RR", temp: tempRR)

                        // RR Temp Text
                        HStack(spacing: 2) {
                            Text("\(Int(tempRR))")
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
        .frame(width: 32, height: 48)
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

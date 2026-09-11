import SwiftUI

public extension Color {
    init(hex: String) {
        let scanner = Scanner(string: hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted))
        var hexNumber: UInt64 = 0
        scanner.scanHexInt64(&hexNumber)
        let r = Double((hexNumber & 0xff0000) >> 16) / 255
        let g = Double((hexNumber & 0x00ff00) >> 8) / 255
        let b = Double(hexNumber & 0x0000ff) / 255
        self.init(red: r, green: g, blue: b)
    }
}

public struct GTColor {
    public static let appBackground = Color.black
    public static let textWhite = Color.white
    
    // Bar Fills (§4.2)
    public static let throttleFill = Color(hex: "59C413")
    public static let brakeFill = Color(hex: "C71F2D")
    public static let boostFill = Color(hex: "A4A4A4")
    
    // Indicator Tile (§4.4)
    public static let indicatorBackground = Color(hex: "3C3C43").opacity(0.6)
    
    // Tyre Temperatures (§4.3)
    public static func tyreColors(temp: Float) -> (fill: Color, stroke: Color) {
        switch temp {
        case ..<70:
            return (Color(hex: "88C7DC"), Color(hex: "1184E8")) // Cold
        case 70...84:
            return (Color(hex: "00D235"), Color(hex: "036831")) // Optimal Green
        case 85...90:
            return (Color(hex: "EED202"), Color(hex: "CDFF00")) // Warm Yellow
        default:
            return (Color(hex: "F32013"), Color(hex: "8D2A19")) // Hot Red
        }
    }
}

public struct DashCardModifier: ViewModifier {
    public var cornerRadius: CGFloat = 7
    public var strokeColor: Color? = nil
    public var strokeWidth: CGFloat = 1

    public func body(content: Content) -> some View {
        content
            .background(
                LinearGradient(
                    gradient: Gradient(stops: [
                        .init(color: Color(hex: "303030"), location: 0.0),
                        .init(color: Color(hex: "101010"), location: 0.4),
                        .init(color: Color(hex: "101010"), location: 1.0)
                    ]),
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .overlay(
                Group {
                    if let strokeColor {
                        RoundedRectangle(cornerRadius: cornerRadius)
                            .strokeBorder(strokeColor, lineWidth: strokeWidth)
                    }
                }
            )
    }
}

public extension View {
    func dashCard(cornerRadius: CGFloat = 7, strokeColor: Color? = nil, strokeWidth: CGFloat = 1) -> some View {
        self.modifier(DashCardModifier(cornerRadius: cornerRadius, strokeColor: strokeColor, strokeWidth: strokeWidth))
    }
}

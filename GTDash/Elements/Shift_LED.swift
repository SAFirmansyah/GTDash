import SwiftUI

public struct Shift_LED: View {
    public var rpm: Float
    public var minAlertRPM: Int16
    public var maxAlertRPM: Int16
    public var revLimiterActive: Bool

    public init(rpm: Float = 6789, minAlertRPM: Int16 = 6000, maxAlertRPM: Int16 = 7800, revLimiterActive: Bool = false) {
        self.rpm = rpm
        self.minAlertRPM = minAlertRPM
        self.maxAlertRPM = maxAlertRPM
        self.revLimiterActive = revLimiterActive
    }

    // Sequence: 3 Green, 3 Yellow, 3 Red | 3 Red, 3 Yellow, 3 Green (18 LEDs total)
    private let ledTypes: [LedZone] = [
        .green, .green, .green,
        .yellow, .yellow, .yellow,
        .red, .red, .red,
        .red, .red, .red,
        .yellow, .yellow, .yellow,
        .green, .green, .green
    ]

    private enum LedZone {
        case green, yellow, red

        var activeColor: Color {
            switch self {
            case .green: return .green
            case .yellow: return .yellow
            case .red: return .red
            }
        }
    }

    public var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<18, id: \.self) { index in
                let isActive = isLedActive(index: index)
                Circle()
                    .fill(revLimiterActive ? Color.blue : (isActive ? ledTypes[index].activeColor : ledTypes[index].activeColor.opacity(0.15)))
                    .frame(width: 14, height: 14)
                    .shadow(color: revLimiterActive ? Color.blue.opacity(0.8) : (isActive ? ledTypes[index].activeColor.opacity(0.6) : .clear), radius: 4)
            }
        }
        .padding(.vertical, 4)
    }

    private func isLedActive(index: Int) -> Bool {
        guard maxAlertRPM > minAlertRPM, rpm >= Float(minAlertRPM) else { return false }
        
        let normalizedProgress = min(1.0, max(0.0, (rpm - Float(minAlertRPM)) / Float(maxAlertRPM - minAlertRPM)))
        // 9 steps per half
        let activePairsCount = Int(normalizedProgress * 9.0)
        
        // Map 0..8 outwards to inwards for progressive fill
        let halfIndex = index < 9 ? index : 17 - index
        return halfIndex < activePairsCount
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        Shift_LED(rpm: 7200, revLimiterActive: false)
    }
}

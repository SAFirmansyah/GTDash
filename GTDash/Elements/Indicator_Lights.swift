//
//  Indicator_Lights.swift
//  GTDashCore
//
//  Bound to the `Lights` flag (SimulatorFlags bit 7) — confirmed in UI spec §5
//  (not HighBeam/LowBeam, despite the earlier "High beam indicator" working title).
//

import SwiftUI

public struct Indicator_Lights: View {
    public var isActive: Bool

    public init(isActive: Bool = true) {
        self.isActive = isActive
    }

    public var body: some View {
        IndicatorBadge(systemImageName: "headlight.high.beam.fill", isActive: isActive)
    }
}

#Preview {
    HStack(spacing: 12) {
        Indicator_Lights(isActive: true)
        Indicator_Lights(isActive: false)
    }
    .padding()
    .background(Color.black)
}

//
//  Indicator_Handbrake.swift
//  GTDashCore
//
//  Bound to the `Handbrake` flag (SimulatorFlags bit 6).
//

import SwiftUI

public struct Indicator_ASM: View {
    public var isActive: Bool

    public init(isActive: Bool = false) {
        self.isActive = isActive
    }

    public var body: some View {
        IndicatorBadge(systemImageName: "steeringwheel.arrow.trianglehead.counterclockwise.and.clockwise", isActive: isActive)
    }
}

#Preview {
    HStack(spacing: 12) {
        Indicator_ASM(isActive: true)
        Indicator_ASM(isActive: false)
    }
    .padding()
    .background(Color.black)
}

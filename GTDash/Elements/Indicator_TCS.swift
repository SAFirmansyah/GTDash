//
//  Indicator_Handbrake.swift
//  GTDashCore
//
//  Bound to the `Handbrake` flag (SimulatorFlags bit 6).
//

import SwiftUI

public struct Indicator_TCS: View {
    public var isActive: Bool

    public init(isActive: Bool = false) {
        self.isActive = isActive
    }

    public var body: some View {
        IndicatorBadge(systemImageName: "car.rear.and.tire.marks", isActive: isActive)
    }
}

#Preview {
    HStack(spacing: 12) {
        Indicator_Handbrake(isActive: true)
        Indicator_Handbrake(isActive: false)
    }
    .padding()
    .background(Color.black)
}

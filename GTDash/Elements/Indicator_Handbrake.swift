//
//  Indicator_Handbrake.swift
//  GTDashCore
//
//  Bound to the `Handbrake` flag (SimulatorFlags bit 6).
//

import SwiftUI

public struct Indicator_Handbrake: View {
    public var isActive: Bool

    public init(isActive: Bool = false) {
        self.isActive = isActive
    }

    public var body: some View {
        IndicatorBadge(systemImageName: "exclamationmark.brakesignal", isActive: isActive)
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

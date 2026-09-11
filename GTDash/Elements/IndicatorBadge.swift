//
//  IndicatorBadge.swift
//  GTDash
//
//  Created by Satria Adi Firmansyah on 11/09/26.
//
//  Shared visual for all 4 status indicators (TCS, ASM/Steering, Lights, Handbrake).
//  Per UI spec §4.1 / §4.4:
//    - 34 x 34 circle
//    - Background: #3C3C43 @ 60% opacity
//    - Icon: plain white, 10% opacity inactive / 100% opacity active
//
//  If Indicator_TCS / Indicator_ASM aren't already built on a shared helper like
//  this, consider refactoring them to use it too, so all 4 indicators can't drift
//  out of sync with each other the way SprintMode/Lap_Delta just did.
//

import SwiftUI

struct IndicatorBadge: View {
    let systemImageName: String
    let isActive: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(hex: "#3C3C43").opacity(0.6))
                .frame(width: 34, height: 34)

            Image(systemName: systemImageName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .opacity(isActive ? 1.0 : 0.1)
        }
        .frame(width: 34, height: 34)
    }
}

#Preview {
    HStack(spacing: 12) {
        IndicatorBadge(systemImageName: "lightbulb.fill", isActive: true)
        IndicatorBadge(systemImageName: "lightbulb.fill", isActive: false)
    }
    .padding()
    .background(Color.black)
}

import SwiftUI

/// Centralized Typography system for GTDash HUD (§1 UI Spec)
public struct GTFont {
    public static func monoTitle(size: CGFloat = 12) -> Font {
        .system(size: size, weight: .semibold, design: .monospaced)
    }

    public static func monoContent(size: CGFloat = 36) -> Font {
        .system(size: size, weight: .bold, design: .monospaced)
    }

    public static func monoUnit(size: CGFloat = 12) -> Font {
        .system(size: size, weight: .regular, design: .monospaced)
    }

    public static func monoSubtitle(size: CGFloat = 10) -> Font {
        .system(size: size, weight: .regular, design: .monospaced)
    }
}

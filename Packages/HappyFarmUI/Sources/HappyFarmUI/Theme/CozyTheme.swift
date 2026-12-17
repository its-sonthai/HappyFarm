import Foundation
import SwiftUI

public enum CozyTheme {
    public static let sageGrass = Color(hex: "#88B955")
    public static let drySoil = Color(hex: "#8B5E3C")
    public static let wateredSoil = Color(hex: "#5E3D26")
    public static let espressoOutline = Color(hex: "#4E342E")
    public static let vanillaCream = Color(hex: "#FFF8E7")
    public static let warmCard = Color(hex: "#FFFDF7")
    public static let honeyAmber = Color(hex: "#F6AE2D")
    public static let skyBlue = Color(hex: "#5BC0EB")
    public static let leafGreen = Color(hex: "#56A846")
    public static let softCoral = Color(hex: "#E86F51")
    public static let gemViolet = Color(hex: "#8B6CE8")

    // High-contrast cozy settings & modal palette (readable regardless of iOS Light/Dark Mode)
    public static let settingsBackground = Color(hex: "#F5E9D0")
    public static let settingsCard = Color(hex: "#FFFDF8")
    public static let settingsFieldBg = Color(hex: "#EFE0C2")
    public static let cardBorder = Color(hex: "#C7A472")
    public static let primaryText = Color(hex: "#382319")
    public static let secondaryText = Color(hex: "#6B5142")
    public static let disabledText = Color(hex: "#9B8A7D")
    public static let accentGreen = Color(hex: "#3E8E41")
    public static let selectedCardFill = Color(hex: "#E5F4E2")
    public static let selectedCardBorder = Color(hex: "#3E8E41")

    public static let cornerRadiusCard: CGFloat = 18
    public static let cornerRadiusButton: CGFloat = 14
    public static let minTouchTarget: CGFloat = 44
}

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var rgb: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&rgb)
        let r = Double((rgb & 0xFF0000) >> 16) / 255.0
        let g = Double((rgb & 0x00FF00) >> 8) / 255.0
        let b = Double(rgb & 0x0000FF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}

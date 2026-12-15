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

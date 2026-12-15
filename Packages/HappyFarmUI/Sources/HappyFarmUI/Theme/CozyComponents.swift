import Foundation
import HappyFarmCore
import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

@MainActor
public enum CozyHaptics {
    public static var isEnabled: Bool = true

    public static func lightTap() {
        guard isEnabled else { return }
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }

    public static func success() {
        guard isEnabled else { return }
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }

    public static func warning() {
        guard isEnabled else { return }
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
        #endif
    }
}

public struct CozyPressButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.68), value: configuration.isPressed)
    }
}

public enum DurationFormatter {
    public static func shortLabel(seconds: Int, language: AppLanguage) -> String {
        if seconds < 60 {
            return language == .vi ? "\(seconds)g" : "\(seconds)s"
        }
        let minutes = seconds / 60
        let remSeconds = seconds % 60
        if remSeconds == 0 {
            return language == .vi ? "\(minutes)p" : "\(minutes)m"
        }
        return "\(minutes)m \(remSeconds)s"
    }

    public static func countdown(seconds: TimeInterval) -> String {
        let total = max(0, Int(ceil(seconds)))
        let mins = total / 60
        let secs = total % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}

public struct CozyToastBanner: View {
    public let message: String
    public let isError: Bool

    public init(message: String, isError: Bool) {
        self.message = message
        self.isError = isError
    }

    public var body: some View {
        HStack(spacing: 8) {
            FarmArtImage(name: isError ? "ui_close" : "fx_sparkle", size: 20)
            Text(message)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(CozyTheme.espressoOutline)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(hex: "#FFF9E8").opacity(0.98))
        .clipShape(Capsule())
        .overlay(
            Capsule().stroke(isError ? CozyTheme.softCoral : CozyTheme.honeyAmber, lineWidth: 2.2)
        )
        .shadow(color: CozyTheme.espressoOutline.opacity(0.2), radius: 6, y: 3)
    }
}

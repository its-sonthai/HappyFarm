import Foundation
import HappyFarmCore
import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

@MainActor
public enum CozyHaptics {
    public static func lightTap() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }

    public static func success() {
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }

    public static func warning() {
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
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "sparkles")
                .foregroundStyle(isError ? CozyTheme.softCoral : CozyTheme.honeyAmber)
            Text(message)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(CozyTheme.espressoOutline)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(CozyTheme.vanillaCream.opacity(0.97))
        .clipShape(Capsule())
        .overlay(
            Capsule().stroke(isError ? CozyTheme.softCoral : CozyTheme.honeyAmber, lineWidth: 2)
        )
        .shadow(color: CozyTheme.espressoOutline.opacity(0.18), radius: 6, y: 3)
    }
}

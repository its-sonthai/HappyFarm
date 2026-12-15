import HappyFarmCore
import HappyFarmSpriteKit
import SwiftUI

public struct WelcomeBackBanner: View {
    public let summary: OfflineProgressSummary
    public let language: AppLanguage
    public let onDismiss: () -> Void

    public init(
        summary: OfflineProgressSummary,
        language: AppLanguage,
        onDismiss: @escaping () -> Void
    ) {
        self.summary = summary
        self.language = language
        self.onDismiss = onDismiss
    }

    private var awayDurationText: String {
        let totalMinutes = max(1, Int(summary.elapsedSeconds / 60))
        let hours = totalMinutes / 60
        let mins = totalMinutes % 60
        if hours > 0 {
            if mins == 0 {
                return language == .vi ? "\(hours) giờ" : "\(hours)h"
            }
            return language == .vi ? "\(hours) giờ \(mins) phút" : "\(hours)h \(mins)m"
        }
        return language == .vi ? "\(mins) phút" : "\(mins)m"
    }

    public var body: some View {
        ZStack {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .onTapGesture {
                    onDismiss()
                }

            VStack(spacing: 14) {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(Color(hex: "#F6E2B3"))
                            .frame(width: 58, height: 58)
                            .overlay(Circle().stroke(CozyTheme.honeyAmber, lineWidth: 2.2))
                        FarmArtImage(name: "char_boy", size: 50)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(language == .vi ? "Chào mừng bạn trở lại!" : "Welcome Back, Farmer!")
                            .font(.system(size: 17, weight: .heavy, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline)
                        Text(
                            language == .vi
                                ? "Trong \(awayDurationText) vừa qua, ngôi làng đã sẵn sàng:"
                                : "While you were away for \(awayDurationText):"
                        )
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline.opacity(0.75))
                    }
                    Spacer()
                }

                VStack(spacing: 8) {
                    if summary.maturedCropsCount > 0 {
                        milestoneRow(
                            artName: "ui_harvest_basket",
                            text: language == .vi
                                ? "\(summary.maturedCropsCount) ô cây trồng đã chín vàng sẵn sàng thu hoạch"
                                : "\(summary.maturedCropsCount) crop plots ripened and ready to harvest"
                        )
                    }

                    if summary.readyAnimalProductsCount > 0 {
                        milestoneRow(
                            artName: "ui_chick",
                            text: language == .vi
                                ? "\(summary.readyAnimalProductsCount) sản phẩm chăn nuôi đang chờ thu thập"
                                : "\(summary.readyAnimalProductsCount) animal products ready to collect"
                        )
                    }

                    if summary.completedFactoryItemsCount > 0 {
                        milestoneRow(
                            artName: "ui_craft",
                            text: language == .vi
                                ? "\(summary.completedFactoryItemsCount) thành phẩm xưởng chế biến đã ra lò"
                                : "\(summary.completedFactoryItemsCount) crafted factory goods finished"
                        )
                    }

                    if summary.didResetDailyMissions {
                        milestoneRow(
                            artName: "fx_sparkle",
                            text: language == .vi
                                ? "Nhiệm Vụ Ngày & Quà Điểm Danh mới đã mở!"
                                : "Fresh Daily Missions & Daily Reward unlocked!"
                        )
                    }
                }

                CozyGlossyActionButton(
                    title: language == .vi ? "Thu hoạch ngay!" : "Let's Collect!",
                    palette: .leafGreen
                ) {
                    CozyHaptics.success()
                    onDismiss()
                }
                .padding(.top, 2)
            }
            .padding(18)
            .background(Color(hex: "#FFF9E8"))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(CozyTheme.honeyAmber, lineWidth: 2.6)
            )
            .shadow(color: CozyTheme.espressoOutline.opacity(0.28), radius: 14, y: 8)
            .frame(maxWidth: 420)
            .padding(.horizontal, 20)
        }
    }

    private func milestoneRow(artName: String, text: String) -> some View {
        HStack(spacing: 10) {
            FarmArtImage(name: artName, size: 28)
            Text(text)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(CozyTheme.espressoOutline)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(hex: "#F6E9CB"))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

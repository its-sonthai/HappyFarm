import HappyFarmCore
import HappyFarmSpriteKit
import SwiftUI

public struct DailyRewardsSheet: View {
    public let state: FarmState
    public let catalog: GameCatalog
    public let now: Date
    public let onClaim: () -> Void
    public let onClose: () -> Void

    public init(
        state: FarmState,
        catalog: GameCatalog,
        now: Date,
        onClaim: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.state = state
        self.catalog = catalog
        self.now = now
        self.onClaim = onClaim
        self.onClose = onClose
    }

    private var language: AppLanguage { state.player.language }
    private var canClaimToday: Bool { QuestEngine.canClaimDailyReward(state: state, now: now) }
    private var activeDay: Int { QuestEngine.nextDailyRewardDay(state: state, now: now) }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(catalog.dailyRewards.filter { $0.day <= 6 }, id: \.day) { reward in
                            dayCard(reward: reward)
                        }
                    }

                    if let day7 = catalog.dailyRewards.first(where: { $0.day == 7 }) {
                        day7HeroCard(reward: day7)
                    }

                    CozyGlossyActionButton(
                        title: canClaimToday
                            ? (language == .vi ? "Nhận Quà Ngày \(activeDay)" : "Claim Day \(activeDay) Gift")
                            : (language == .vi ? "Đã nhận quà hôm nay — Hẹn ngày mai!" : "Claimed Today — Come Back Tomorrow!"),
                        palette: .honeyAmber,
                        enabled: canClaimToday
                    ) {
                        CozyHaptics.success()
                        onClaim()
                    }
                    .padding(.top, 4)
                }
                .padding()
            }
            .background(Color(hex: "#FBF1D9").ignoresSafeArea())
            .navigationTitle(language == .vi ? "Quà Điểm Danh 7 Ngày" : "7-Day Daily Rewards")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language == .vi ? "Đóng" : "Close") { onClose() }
                        .foregroundStyle(CozyTheme.espressoOutline)
                }
            }
        }
    }

    @ViewBuilder
    private func dayCard(reward: DailyRewardDefinition) -> some View {
        let isClaimed = !canClaimToday ? reward.day <= activeDay : reward.day < activeDay
        let isToday = canClaimToday && reward.day == activeDay

        VStack(spacing: 6) {
            Text(reward.label.text(for: language))
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .foregroundStyle(CozyTheme.espressoOutline)

            FarmArtImage(name: reward.rewardGems > 0 ? "ui_gem" : "ui_coin", size: 34)
                .opacity(isClaimed ? 0.45 : 1.0)

            Text("+\(reward.rewardCoins)")
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundStyle(CozyTheme.espressoOutline)

            if reward.rewardGems > 0 {
                Text("+\(reward.rewardGems) Gems")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(CozyTheme.gemViolet)
            } else if let firstItem = reward.rewardItems.first,
                      let itemDef = catalog.item(id: firstItem.itemId) {
                Text("\(itemDef.name.text(for: language)) ×\(firstItem.quantity)")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(CozyTheme.leafGreen)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 112)
        .padding(8)
        .background(isToday ? Color(hex: "#FFF4CC") : Color(hex: "#FFFBF0"))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(isToday ? CozyTheme.honeyAmber : Color(hex: "#D4B180"), lineWidth: isToday ? 2.6 : 1.6)
        )
    }

    private func day7HeroCard(reward: DailyRewardDefinition) -> some View {
        let isToday = canClaimToday && activeDay == 7
        return HStack(spacing: 14) {
            FarmArtImage(name: "ui_gem", size: 48)
            VStack(alignment: .leading, spacing: 3) {
                Text(reward.label.text(for: language))
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline)
                Text("+\(reward.rewardCoins) \(language == .vi ? "Xu" : "Coins")  •  +\(reward.rewardGems) Gems")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(CozyTheme.gemViolet)
            }
            Spacer()
            FarmArtImage(name: "fx_sparkle", size: 28)
        }
        .padding(16)
        .background(Color(hex: "#FFF4CC"))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(isToday ? CozyTheme.gemViolet : CozyTheme.honeyAmber, lineWidth: 2.5)
        )
    }
}

import HappyFarmCore
import HappyFarmSpriteKit
import SwiftUI

public struct QuestBoardSheet: View {
    public let state: FarmState
    public let catalog: GameCatalog
    public let onClaimMainQuest: () -> Void
    public let onClaimDailyMission: (String) -> Void
    public let onClaimDailyBonus: () -> Void
    public let onClose: () -> Void

    @State private var selectedTab: Int = 0

    public init(
        state: FarmState,
        catalog: GameCatalog,
        onClaimMainQuest: @escaping () -> Void,
        onClaimDailyMission: @escaping (String) -> Void,
        onClaimDailyBonus: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.state = state
        self.catalog = catalog
        self.onClaimMainQuest = onClaimMainQuest
        self.onClaimDailyMission = onClaimDailyMission
        self.onClaimDailyBonus = onClaimDailyBonus
        self.onClose = onClose
    }

    private var language: AppLanguage { state.player.language }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("Quest Tab", selection: $selectedTab) {
                    Text(language == .vi ? "Nhiệm Vụ Chính" : "Main Quests").tag(0)
                    Text(language == .vi ? "Nhiệm Vụ Ngày" : "Daily Missions").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if selectedTab == 0 {
                    mainQuestsTab
                } else {
                    dailyMissionsTab
                }
            }
            .padding(.top, 8)
            .background(Color(hex: "#FBF1D9").ignoresSafeArea())
            .navigationTitle(language == .vi ? "Bảng Nhiệm Vụ" : "Quest Board")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language == .vi ? "Đóng" : "Close") { onClose() }
                        .foregroundStyle(CozyTheme.espressoOutline)
                }
            }
        }
    }

    private var mainQuestsTab: some View {
        ScrollView {
            VStack(spacing: 14) {
                if let activeId = state.quests.activeMainQuestId,
                   let quest = catalog.mainQuest(id: activeId) {
                    let progress = state.quests.activeMainQuestProgress
                    let target = max(1, quest.objective.targetCount)
                    let isReady = progress >= target

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            FarmArtImage(name: "fx_sparkle", size: 26)
                            Text(quest.title.text(for: language))
                                .font(.system(size: 16, weight: .heavy, design: .rounded))
                                .foregroundStyle(CozyTheme.espressoOutline)
                            Spacer()
                            Text("\(min(progress, target))/\(target)")
                                .font(.system(size: 14, weight: .heavy, design: .rounded))
                                .foregroundStyle(isReady ? CozyTheme.leafGreen : CozyTheme.espressoOutline)
                        }

                        Text(quest.description.text(for: language))
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline.opacity(0.8))

                        ProgressView(value: min(1.0, Double(progress) / Double(target)))
                            .tint(isReady ? CozyTheme.leafGreen : CozyTheme.honeyAmber)

                        HStack(spacing: 12) {
                            HStack(spacing: 4) {
                                FarmArtImage(name: "ui_coin", size: 18)
                                Text("+\(quest.rewardCoins)")
                                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                            }
                            if quest.rewardGems > 0 {
                                HStack(spacing: 4) {
                                    FarmArtImage(name: "ui_gem", size: 18)
                                    Text("+\(quest.rewardGems)")
                                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                                }
                            }
                            Text("+\(quest.rewardXP) XP")
                                .font(.system(size: 12, weight: .heavy, design: .rounded))
                                .foregroundStyle(CozyTheme.leafGreen)

                            Spacer()

                            CozyGlossyActionButton(
                                title: language == .vi ? "Nhận thưởng" : "Claim",
                                palette: .honeyAmber,
                                enabled: isReady
                            ) {
                                CozyHaptics.success()
                                onClaimMainQuest()
                            }
                        }
                    }
                    .padding(16)
                    .background(Color(hex: "#FFFBF0"))
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(isReady ? CozyTheme.honeyAmber : Color(hex: "#D4B180"), lineWidth: 2.2))
                } else {
                    VStack(spacing: 10) {
                        FarmArtImage(name: "fx_sparkle", size: 54)
                        Text(language == .vi ? "Bạn đã hoàn thành toàn bộ Nhiệm Vụ Chính!" : "You completed all Main Quests!")
                            .font(.system(size: 15, weight: .heavy, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline)
                    }
                    .padding(24)
                }

                // Completed count summary
                Text(
                    language == .vi
                        ? "Đã hoàn thành: \(state.quests.completedMainQuestIds.count) / \(catalog.mainQuests.count) nhiệm vụ cốt truyện"
                        : "Completed: \(state.quests.completedMainQuestIds.count) / \(catalog.mainQuests.count) story quests"
                )
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(CozyTheme.espressoOutline.opacity(0.68))
            }
            .padding()
        }
    }

    private var dailyMissionsTab: some View {
        let claimedCount = state.quests.dailyMissions.filter { $0.claimed }.count
        let totalCount = max(1, state.quests.dailyMissions.count)
        let bonusReady = claimedCount == state.quests.dailyMissions.count && !state.quests.dailyBonusClaimed && !state.quests.dailyMissions.isEmpty

        return ScrollView {
            VStack(spacing: 12) {
                // Daily 4/4 Completion Bonus Chest
                HStack(spacing: 12) {
                    FarmArtImage(name: "ui_gem", size: 36)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(language == .vi ? "Rương Hoàn Thành Ngày (\(claimedCount)/\(totalCount))" : "Daily Bonus Chest (\(claimedCount)/\(totalCount))")
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline)
                        Text("+\(catalog.dailyCompletionBonus.rewardCoins) \(language == .vi ? "Xu" : "Coins") • +\(catalog.dailyCompletionBonus.rewardGems) Gems • +\(catalog.dailyCompletionBonus.rewardXP) XP")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline.opacity(0.72))
                    }
                    Spacer()
                    CozyGlossyActionButton(
                        title: state.quests.dailyBonusClaimed
                            ? (language == .vi ? "Đã nhận" : "Claimed")
                            : (language == .vi ? "Mở rương" : "Claim"),
                        palette: .gemViolet,
                        enabled: bonusReady
                    ) {
                        CozyHaptics.success()
                        onClaimDailyBonus()
                    }
                }
                .padding(14)
                .background(Color(hex: "#FFFBF0"))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(bonusReady ? CozyTheme.gemViolet : Color(hex: "#D4B180"), lineWidth: 2))

                ForEach(state.quests.dailyMissions) { mission in
                    if let template = catalog.dailyMissionTemplate(id: mission.templateId) {
                        let target = max(1, template.objective.targetCount)
                        let ready = !mission.claimed && mission.progress >= target

                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(template.title.text(for: language))
                                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                                    .foregroundStyle(CozyTheme.espressoOutline)
                                Spacer()
                                Text("\(min(mission.progress, target))/\(target)")
                                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                                    .foregroundStyle(ready ? CozyTheme.leafGreen : CozyTheme.espressoOutline.opacity(0.75))
                            }

                            ProgressView(value: min(1.0, Double(mission.progress) / Double(target)))
                                .tint(mission.claimed ? CozyTheme.sageGrass : CozyTheme.leafGreen)

                            HStack {
                                HStack(spacing: 4) {
                                    FarmArtImage(name: "ui_coin", size: 16)
                                    Text("+\(template.rewardCoins)")
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                }
                                Text("+\(template.rewardXP) XP")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundStyle(CozyTheme.leafGreen)
                                Spacer()

                                CozyGlossyActionButton(
                                    title: mission.claimed
                                        ? (language == .vi ? "Xong" : "Done")
                                        : (language == .vi ? "Nhận" : "Claim"),
                                    palette: .leafGreen,
                                    enabled: ready
                                ) {
                                    CozyHaptics.success()
                                    onClaimDailyMission(mission.id)
                                }
                            }
                        }
                        .padding(12)
                        .background(Color(hex: "#FFFBF0"))
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.8))
                    }
                }
            }
            .padding()
        }
    }
}

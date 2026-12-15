import Foundation

public enum InitialFarmStateFactory {
    public static func makeInitialState(
        catalog: GameCatalog,
        now: Date,
        language: AppLanguage = .vi,
        farmName: String = "My Little Village",
        calendar: Calendar = .current
    ) -> FarmState {
        let world = catalog.world

        var initialItems: [String: Int] = [:]
        for stack in world.startingItems {
            initialItems[stack.itemId, default: 0] += stack.quantity
        }

        var plots: [UUID: FarmPlotState] = [:]
        for coord in world.startingPlots {
            let plot = FarmPlotState(id: UUID(), coord: coord, stage: .emptySoil)
            plots[plot.id] = plot
        }

        let dayKey = DayKeyFormatter.dayKey(for: now, calendar: calendar)
        let firstQuestId = catalog.mainQuests.first?.id

        let eligibleTemplates = catalog.dailyMissionTemplates.filter { $0.minLevel <= 1 }
        let starterDailyMissions = eligibleTemplates.prefix(4).map { template in
            DailyMissionProgress(id: "\(dayKey)_\(template.id)", templateId: template.id)
        }

        var state = FarmState(
            schemaVersion: FarmState.currentSchemaVersion,
            player: PlayerProfile(
                farmName: farmName,
                level: 1,
                xp: 0,
                coins: world.startingCoins,
                gems: world.startingGems,
                language: language,
                ftueStep: 0,
                unlockedPerks: []
            ),
            storage: StorageState(
                siloCapacity: world.startingSiloCapacity,
                barnCapacity: world.startingBarnCapacity,
                siloUpgradeLevel: 0,
                barnUpgradeLevel: 0,
                items: initialItems,
                storedDecorations: [:]
            ),
            world: WorldState(
                unlockedZoneIds: [],
                availablePlotsToPlace: 0,
                plots: plots,
                pens: [:],
                buildings: [:],
                decorations: [:]
            ),
            quests: QuestProgressState(
                activeMainQuestId: firstQuestId,
                activeMainQuestProgress: 0,
                completedMainQuestIds: [],
                dailyMissions: starterDailyMissions,
                dailyBonusClaimed: false,
                lastDailyResetDayKey: dayKey,
                dailyRewardStreak: 0,
                lastDailyRewardClaimDayKey: nil
            ),
            orders: OrderBoardState(orders: [], totalDeliveredCount: 0),
            timestamps: FarmTimestamps(
                createdAt: now,
                lastSimulatedAt: now,
                lastSavedAt: now
            ),
            monetization: MonetizationState(
                redeemedTransactionIds: [],
                ownedNonConsumableProductIds: [],
                rewardedAdsWatchedToday: 0,
                lastAdResetDayKey: dayKey
            )
        )
        OrderBoardEngine.ensureOrdersPopulated(state: &state, catalog: catalog, now: now)
        return state
    }
}

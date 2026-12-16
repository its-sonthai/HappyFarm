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

        // Starter clearable natural obstacles placed near the wild outer edges of the starting yard
        // (strictly clear of Farmhouse courtyard, starter plots, paths, and building spots!)
        let starterObstacleSpecs: [(NaturalObstacleKind, GridCoord)] = [
            (.boulder, GridCoord(x: 20, y: 11)),
            (.boulder, GridCoord(x: 19, y: 20)),
            (.wildBush, GridCoord(x: 15, y: 10)),
            (.wildBush, GridCoord(x: 20, y: 18)),
            (.log, GridCoord(x: 11, y: 15)),
            (.oldTree, GridCoord(x: 21, y: 20))
        ]
        var obstacles: [UUID: NaturalObstacleState] = [:]
        for (kind, coord) in starterObstacleSpecs {
            let obs = NaturalObstacleState(id: UUID(), kind: kind, coord: coord, zoneId: nil)
            obstacles[obs.id] = obs
        }

        let starterAvailablePlots = catalog.level(1)?.additionalPlots ?? 4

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
                availablePlotsToPlace: starterAvailablePlots,
                plots: plots,
                pens: [:],
                buildings: [:],
                decorations: [:],
                terrainOverrides: [:],
                naturalObstacles: obstacles,
                expansionMaterials: ["wood": 2, "stone": 2]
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

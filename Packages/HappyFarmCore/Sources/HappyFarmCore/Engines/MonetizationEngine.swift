import Foundation

public enum MonetizationEngine {
    public static let maxRewardedAdsPerDay: Int = 5
    public static let adSpeedUpSeconds: TimeInterval = 900
    public static let adCozyGiftCoins: Int = 120
    public static let adCozyGiftGems: Int = 1

    public static func refreshDailyAdCapIfNeeded(
        state: inout FarmState,
        now: Date,
        calendar: Calendar = .current
    ) {
        let todayKey = DayKeyFormatter.dayKey(for: now, calendar: calendar)
        if state.monetization.lastAdResetDayKey != todayKey {
            state.monetization.rewardedAdsWatchedToday = 0
            state.monetization.lastAdResetDayKey = todayKey
        }
    }

    public static func remainingDailyAds(
        in state: FarmState,
        now: Date,
        calendar: Calendar = .current
    ) -> Int {
        let todayKey = DayKeyFormatter.dayKey(for: now, calendar: calendar)
        let watched = state.monetization.lastAdResetDayKey == todayKey
            ? state.monetization.rewardedAdsWatchedToday
            : 0
        return max(0, maxRewardedAdsPerDay - watched)
    }

    public static func grantVerifiedPurchase(
        productId: String,
        transactionId: String,
        coins: Int,
        gems: Int,
        decorationIds: [String],
        isNonConsumable: Bool,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard !productId.isEmpty, !transactionId.isEmpty else {
            return .failure(.invalidQuantity)
        }
        guard coins >= 0, gems >= 0, (coins > 0 || gems > 0 || !decorationIds.isEmpty) else {
            return .failure(.invalidQuantity)
        }
        guard !state.monetization.redeemedTransactionIds.contains(transactionId) else {
            return .failure(.duplicateTransaction(transactionId))
        }
        if isNonConsumable && state.monetization.ownedNonConsumableProductIds.contains(productId) {
            return .failure(.alreadyPurchased(productId))
        }

        for decoId in decorationIds {
            guard catalog.decoration(id: decoId) != nil else {
                return .failure(.decorationNotFound(decoId))
            }
        }

        if coins > 0 {
            EconomyLedger.earnCoins(coins, state: &state)
        }
        if gems > 0 {
            EconomyLedger.earnGems(gems, state: &state)
        }
        for decoId in decorationIds {
            state.storage.storedDecorations[decoId, default: 0] += 1
        }

        state.monetization.redeemedTransactionIds.insert(transactionId)
        if isNonConsumable {
            state.monetization.ownedNonConsumableProductIds.insert(productId)
        }

        return .success([.purchaseGranted(productId: productId, coins: coins, gems: gems)])
    }

    public static func claimRewardedAdBonus(
        kind: RewardedAdBonusKind,
        now: Date,
        state: inout FarmState,
        catalog: GameCatalog,
        calendar: Calendar = .current
    ) -> Result<[GameEvent], GameError> {
        refreshDailyAdCapIfNeeded(state: &state, now: now, calendar: calendar)
        guard state.monetization.rewardedAdsWatchedToday < maxRewardedAdsPerDay else {
            return .failure(.dailyAdLimitReached(maxPerDay: maxRewardedAdsPerDay))
        }

        switch kind {
        case .cozyCoinsAndGem:
            EconomyLedger.earnCoins(adCozyGiftCoins, state: &state)
            EconomyLedger.earnGems(adCozyGiftGems, state: &state)

        case .mysterySeedBox:
            let unlockedCrops = catalog.crops.filter { $0.unlockLevel <= state.player.level }
            let pool = unlockedCrops.isEmpty ? catalog.crops : unlockedCrops
            guard !pool.isEmpty else { return .failure(.invalidQuantity) }
            let seedOffset = state.monetization.rewardedAdsWatchedToday + state.player.level
            for idx in 0..<3 {
                let crop = pool[(seedOffset + idx) % pool.count]
                _ = EconomyLedger.addItem(crop.seedItemId, quantity: 1, state: &state, catalog: catalog)
            }

        case .speedUpPlot15Min(let plotId):
            guard var plot = state.world.plots[plotId] else {
                return .failure(.entityNotFound(plotId))
            }
            guard case .growing(let cropId, let plantedAt, let wateredAt) = plot.stage else {
                return .failure(.nothingToSpeedUp)
            }
            plot.stage = .growing(
                cropId: cropId,
                plantedAt: plantedAt,
                wateredAt: wateredAt.addingTimeInterval(-adSpeedUpSeconds)
            )
            state.world.plots[plotId] = plot
            FarmingEngine.advanceCrops(state: &state, catalog: catalog, now: now)

        case .speedUpProduction15Min(let buildingInstanceId):
            guard var building = state.world.buildings[buildingInstanceId] else {
                return .failure(.entityNotFound(buildingInstanceId))
            }
            guard !building.queue.isEmpty, let startedAt = building.queue[0].startedAt else {
                return .failure(.nothingToSpeedUp)
            }
            building.queue[0].startedAt = startedAt.addingTimeInterval(-adSpeedUpSeconds)
            state.world.buildings[buildingInstanceId] = building
            ProductionEngine.advanceProduction(state: &state, catalog: catalog, now: now)
        }

        state.monetization.rewardedAdsWatchedToday += 1
        return .success([.rewardedAdClaimed(kind: kind)])
    }
}

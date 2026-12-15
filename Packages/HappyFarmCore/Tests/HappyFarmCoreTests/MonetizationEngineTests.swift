import Foundation
import XCTest
@testable import HappyFarmCore

final class MonetizationEngineTests: XCTestCase {
    private var catalog: GameCatalog!
    private var clock: MutableTestClock!
    private var state: FarmState!

    override func setUpWithError() throws {
        catalog = try GameCatalog.loadBundled()
        clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .en)
    }

    func testVerifiedPurchaseDeduplicationAndOneTimeStarterPackProtection() throws {
        let coinsBefore = state.player.coins
        let gemsBefore = state.player.gems

        // Grant one-time Starter Pack
        let cmd = FarmCommand.grantVerifiedPurchase(
            productId: "com.happyfarm.iap.starter_pack",
            transactionId: "tx_starter_001",
            coins: 1000,
            gems: 80,
            decorationIds: ["deco_cozy_well"],
            isNonConsumable: true
        )
        _ = try GameEngine.apply(cmd, to: &state, catalog: catalog, now: clock.now()).get()

        XCTAssertEqual(state.player.coins, coinsBefore + 1000)
        XCTAssertEqual(state.player.gems, gemsBefore + 80)
        XCTAssertEqual(state.storage.storedDecorations["deco_cozy_well"], 1)
        XCTAssertTrue(state.monetization.ownedNonConsumableProductIds.contains("com.happyfarm.iap.starter_pack"))

        // Replaying the exact same transactionId is rejected
        let dupTx = GameEngine.apply(cmd, to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(dupTx, .failure(.duplicateTransaction("tx_starter_001")))

        // Buying the same non-consumable again with a new transactionId is rejected
        let secondStarter = FarmCommand.grantVerifiedPurchase(
            productId: "com.happyfarm.iap.starter_pack",
            transactionId: "tx_starter_002",
            coins: 1000,
            gems: 80,
            decorationIds: ["deco_cozy_well"],
            isNonConsumable: true
        )
        XCTAssertEqual(
            GameEngine.apply(secondStarter, to: &state, catalog: catalog, now: clock.now()),
            .failure(.alreadyPurchased("com.happyfarm.iap.starter_pack"))
        )

        // Consumable gem pack can be purchased multiple times with distinct transaction IDs
        let gemPack1 = FarmCommand.grantVerifiedPurchase(
            productId: "com.happyfarm.iap.gems_50",
            transactionId: "tx_gem_1",
            coins: 0,
            gems: 50,
            decorationIds: [],
            isNonConsumable: false
        )
        let gemPack2 = FarmCommand.grantVerifiedPurchase(
            productId: "com.happyfarm.iap.gems_50",
            transactionId: "tx_gem_2",
            coins: 0,
            gems: 50,
            decorationIds: [],
            isNonConsumable: false
        )
        _ = try GameEngine.apply(gemPack1, to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(gemPack2, to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.player.gems, gemsBefore + 80 + 100)
    }

    func testRewardedAdBonusesDailyCapAndMidnightReset() throws {
        // 1. Cozy coins + gem gift
        let coins0 = state.player.coins
        let gems0 = state.player.gems
        _ = try GameEngine.apply(.claimRewardedAdBonus(kind: .cozyCoinsAndGem), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.player.coins, coins0 + MonetizationEngine.adCozyGiftCoins)
        XCTAssertEqual(state.player.gems, gems0 + MonetizationEngine.adCozyGiftGems)

        // 2. Mystery seed box grants +3 seeds
        let seedsBefore = state.storage.quantity(of: "seed_wheat") + state.storage.quantity(of: "seed_carrot")
        _ = try GameEngine.apply(.claimRewardedAdBonus(kind: .mysterySeedBox), to: &state, catalog: catalog, now: clock.now()).get()
        let seedsAfter = state.storage.quantity(of: "seed_wheat") + state.storage.quantity(of: "seed_carrot")
        XCTAssertEqual(seedsAfter, seedsBefore + 3)

        // 3. Speed up active growing plot by 15 min -> 120s Carrot finishes immediately
        let plotId = try XCTUnwrap(state.world.plots.keys.first)
        _ = try GameEngine.apply(.plantCrop(plotId: plotId, cropId: "carrot"), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.waterPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.claimRewardedAdBonus(kind: .speedUpPlot15Min(plotId: plotId)), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.world.plots[plotId]?.stage, .readyToHarvest(cropId: "carrot"))

        // Claim remaining 2 daily ads (total 5/5)
        _ = try GameEngine.apply(.claimRewardedAdBonus(kind: .cozyCoinsAndGem), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.claimRewardedAdBonus(kind: .cozyCoinsAndGem), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(MonetizationEngine.remainingDailyAds(in: state, now: clock.now()), 0)

        // 6th ad on same day rejected
        XCTAssertEqual(
            GameEngine.apply(.claimRewardedAdBonus(kind: .cozyCoinsAndGem), to: &state, catalog: catalog, now: clock.now()),
            .failure(.dailyAdLimitReached(maxPerDay: MonetizationEngine.maxRewardedAdsPerDay))
        )

        // Next day resets daily ad limit cleanly
        clock.advance(by: 86_400)
        XCTAssertEqual(MonetizationEngine.remainingDailyAds(in: state, now: clock.now()), MonetizationEngine.maxRewardedAdsPerDay)
        _ = try GameEngine.apply(.claimRewardedAdBonus(kind: .cozyCoinsAndGem), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.monetization.rewardedAdsWatchedToday, 1)
    }

    func testLegacyFarmStateWithoutMonetizationKeyDecodesCleanly() throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let fullData = try encoder.encode(state)

        // Strip "monetization" key to simulate a pre-Phase-8 persisted save
        var dict = try XCTUnwrap(JSONSerialization.jsonObject(with: fullData) as? [String: Any])
        dict.removeValue(forKey: "monetization")
        let legacyData = try JSONSerialization.data(withJSONObject: dict)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(FarmState.self, from: legacyData)

        XCTAssertEqual(decoded.player, state.player)
        XCTAssertTrue(decoded.monetization.redeemedTransactionIds.isEmpty)
        XCTAssertEqual(decoded.monetization.rewardedAdsWatchedToday, 0)
    }
}

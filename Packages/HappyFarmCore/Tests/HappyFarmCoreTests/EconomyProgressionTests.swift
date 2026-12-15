import Foundation
import XCTest
@testable import HappyFarmCore

final class EconomyProgressionTests: XCTestCase {
    private var catalog: GameCatalog!
    private var clock: MutableTestClock!
    private var state: FarmState!

    override func setUpWithError() throws {
        catalog = try GameCatalog.loadBundled()
        clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .en)
    }

    func testStorageUpgradeIncreasesCapacityAndEnforcesCoinsAndCap() throws {
        state.player.coins = 100
        let tooPoor = GameEngine.apply(.upgradeStorage(bucket: .silo), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(tooPoor, .failure(.insufficientCoins(required: 250, available: 100)))

        state.player.coins = 1000
        let outcome = try GameEngine.apply(.upgradeStorage(bucket: .silo), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.storage.siloCapacity, 60)
        XCTAssertEqual(state.storage.siloUpgradeLevel, 1)
        XCTAssertEqual(state.player.coins, 750)
        XCTAssertTrue(outcome.events.contains(.storageUpgraded(bucket: .silo, newCapacity: 60)))

        // Upgrade Barn independently
        _ = try GameEngine.apply(.upgradeStorage(bucket: .barn), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.storage.barnCapacity, 60)
        XCTAssertEqual(state.storage.barnUpgradeLevel, 1)

        // Cannot upgrade inventory bucket
        let invalid = GameEngine.apply(.upgradeStorage(bucket: .inventory), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(invalid, .failure(.invalidQuantity))
    }

    func testUnlockLandZoneMakesTilesBuildable() throws {
        let eastTile = GridCoord(x: 24, y: 14)
        XCTAssertFalse(WorldLayoutQueries.isTileUnlocked(eastTile, state: state, catalog: catalog))

        // Locked at Lv 1 (East Meadow requires Lv 5)
        let locked = GameEngine.apply(.unlockLandZone(zoneId: "zone_east_meadow"), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(locked, .failure(.itemLocked(requiredLevel: 5)))

        state.player.level = 5
        state.player.coins = 1000
        _ = try GameEngine.apply(.unlockLandZone(zoneId: "zone_east_meadow"), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertTrue(state.world.unlockedZoneIds.contains("zone_east_meadow"))
        XCTAssertTrue(WorldLayoutQueries.isTileUnlocked(eastTile, state: state, catalog: catalog))
        XCTAssertEqual(state.player.coins, 400)

        // Cannot unlock same zone twice
        let dup = GameEngine.apply(.unlockLandZone(zoneId: "zone_east_meadow"), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(dup, .failure(.zoneAlreadyUnlocked("zone_east_meadow")))
    }

    func testDecorationBuyPlaceCharmAndRemoveRoundTrip() throws {
        state.player.level = 4
        state.player.coins = 500

        // Buy Wooden Fence (35 Coins, +3 Charm)
        _ = try GameEngine.apply(.buyDecoration(decorationId: "deco_wood_fence"), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.storage.storedDecorations["deco_wood_fence"], 1)
        XCTAssertEqual(state.player.coins, 465)

        // Place onto open starter tile
        _ = try GameEngine.apply(.placeDecoration(decorationId: "deco_wood_fence", origin: GridCoord(x: 18, y: 15)), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertNil(state.storage.storedDecorations["deco_wood_fence"])
        XCTAssertEqual(state.world.decorations.count, 1)
        XCTAssertEqual(WorldLayoutQueries.totalCharmScore(in: state, catalog: catalog), 3)

        // Remove returns it safely back to storedDecorations
        let instanceId = try XCTUnwrap(state.world.decorations.keys.first)
        _ = try GameEngine.apply(.removePlacedDecoration(instanceId: instanceId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.world.decorations.count, 0)
        XCTAssertEqual(state.storage.storedDecorations["deco_wood_fence"], 1)
    }

    func testOrderBoardDeliveryReplenishmentAndTrashCooldown() throws {
        XCTAssertEqual(state.orders.orders.count, 6)
        let firstOrder = try XCTUnwrap(state.orders.orders.first)

        // Stock exact required items
        for req in firstOrder.requirements {
            state.storage.items[req.itemId] = req.quantity
        }
        let coinsBefore = state.player.coins

        let outcome = try GameEngine.apply(.deliverOrder(orderId: firstOrder.id), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.player.coins, coinsBefore + firstOrder.rewardCoins)
        XCTAssertEqual(state.orders.totalDeliveredCount, 1)
        XCTAssertTrue(outcome.events.contains { if case .orderDelivered(firstOrder.id, _, _) = $0 { return true }; return false })
        // Delivered slot immediately replaced with a fresh order
        XCTAssertEqual(state.orders.orders.count, 6)
        XCTAssertNotEqual(state.orders.orders[0].id, firstOrder.id)

        // Trash second order -> 10 min cooldown, then refreshed automatically after 600s
        let secondOrderId = state.orders.orders[1].id
        _ = try GameEngine.apply(.trashOrder(orderId: secondOrderId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertNotNil(state.orders.orders[1].cooldownUntil)

        let deliverOnCooldown = GameEngine.apply(.deliverOrder(orderId: secondOrderId), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(deliverOnCooldown, .failure(.orderOnCooldown))

        clock.advance(by: 600)
        GameEngine.tick(state: &state, catalog: catalog, now: clock.now())
        XCTAssertNil(state.orders.orders[1].cooldownUntil)
        XCTAssertFalse(state.orders.orders[1].requirements.isEmpty)
    }

    func testMainQuestTrackingClaimAndProgressionToNextQuest() throws {
        // Initial active quest is mq_01: Harvest 3 Wheat
        XCTAssertEqual(state.quests.activeMainQuestId, "mq_01")
        XCTAssertEqual(state.quests.activeMainQuestProgress, 0)

        // Cannot claim before completing
        XCTAssertEqual(GameEngine.apply(.claimMainQuest, to: &state, catalog: catalog, now: clock.now()), .failure(.questNotCompleted))

        // Harvest 2 plots of Wheat -> yields 4 Wheat (meets target 3!)
        let plotIds = Array(state.world.plots.keys.prefix(2))
        for plotId in plotIds {
            _ = try GameEngine.apply(.plantCrop(plotId: plotId, cropId: "wheat"), to: &state, catalog: catalog, now: clock.now()).get()
            _ = try GameEngine.apply(.waterPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now()).get()
        }
        clock.advance(by: 30)
        for plotId in plotIds {
            _ = try GameEngine.apply(.harvestPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now()).get()
        }
        XCTAssertEqual(state.quests.activeMainQuestProgress, 3)

        // Claim mq_01 -> awards +80 Coins, +2 Gems, +3 seed_carrot, advances to mq_02!
        let coinsBefore = state.player.coins
        let gemsBefore = state.player.gems
        let carrotSeedsBefore = state.storage.quantity(of: "seed_carrot")

        _ = try GameEngine.apply(.claimMainQuest, to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.player.coins, coinsBefore + 80)
        XCTAssertEqual(state.player.gems, gemsBefore + 2)
        XCTAssertEqual(state.storage.quantity(of: "seed_carrot"), carrotSeedsBefore + 3)
        XCTAssertTrue(state.quests.completedMainQuestIds.contains("mq_01"))
        XCTAssertEqual(state.quests.activeMainQuestId, "mq_02")
        XCTAssertEqual(state.quests.activeMainQuestProgress, 0)
    }

    func testDailyMissionsClaimBonusChestAndMidnightReset() throws {
        // Complete all 4 starter daily missions programmatically via valid progress
        for idx in state.quests.dailyMissions.indices {
            let tpl = try XCTUnwrap(catalog.dailyMissionTemplate(id: state.quests.dailyMissions[idx].templateId))
            state.quests.dailyMissions[idx].progress = tpl.objective.targetCount
            _ = try GameEngine.apply(.claimDailyMission(missionId: state.quests.dailyMissions[idx].id), to: &state, catalog: catalog, now: clock.now()).get()
        }

        // Claim 4/4 Daily Bonus Chest (+200 Coins, +2 Gems)
        let gemsBefore = state.player.gems
        _ = try GameEngine.apply(.claimDailyCompletionBonus, to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertTrue(state.quests.dailyBonusClaimed)
        XCTAssertGreaterThanOrEqual(state.player.gems, gemsBefore + 2)

        // Double claim rejected
        XCTAssertEqual(GameEngine.apply(.claimDailyCompletionBonus, to: &state, catalog: catalog, now: clock.now()), .failure(.alreadyClaimed))

        // Advance clock by 24 hours -> midnight reset generates fresh unclaimed missions!
        clock.advance(by: 86_400)
        GameEngine.tick(state: &state, catalog: catalog, now: clock.now())
        XCTAssertFalse(state.quests.dailyBonusClaimed)
        XCTAssertTrue(state.quests.dailyMissions.allSatisfy { !$0.claimed && $0.progress == 0 })
    }

    func testDailyRewardsSevenDayStreakAndDoubleClaimProtection() throws {
        // Day 1 claim
        let coinsBefore = state.player.coins
        _ = try GameEngine.apply(.claimDailyReward, to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.quests.dailyRewardStreak, 1)
        XCTAssertEqual(state.player.coins, coinsBefore + 100)

        // Second claim on same day rejected
        XCTAssertEqual(GameEngine.apply(.claimDailyReward, to: &state, catalog: catalog, now: clock.now()), .failure(.alreadyClaimed))

        // Consecutive claims Days 2..7
        for expectedDay in 2...7 {
            clock.advance(by: 86_400)
            _ = try GameEngine.apply(.claimDailyReward, to: &state, catalog: catalog, now: clock.now()).get()
            XCTAssertEqual(state.quests.dailyRewardStreak, expectedDay)
        }
        // Day 7 awarded +10 Gems (total >= 15 + 2 + 3 + 10 = 30)
        XCTAssertGreaterThanOrEqual(state.player.gems, 30)
    }
}

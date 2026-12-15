import Foundation
import XCTest
@testable import HappyFarmCore

final class FarmingEngineTests: XCTestCase {
    private var catalog: GameCatalog!
    private var clock: MutableTestClock!
    private var state: FarmState!

    override func setUpWithError() throws {
        catalog = try GameCatalog.loadBundled()
        clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .en)
    }

    func testBuySeedDeductsCoinsAndAddsSeeds() throws {
        let startingCoins = state.player.coins
        let startingWheatSeeds = state.storage.quantity(of: "seed_wheat")

        let outcome = try GameEngine.apply(.buySeed(cropId: "wheat", quantity: 5), to: &state, catalog: catalog, now: clock.now()).get()

        XCTAssertEqual(state.player.coins, startingCoins - 25)
        XCTAssertEqual(state.storage.quantity(of: "seed_wheat"), startingWheatSeeds + 5)
        XCTAssertTrue(outcome.events.contains(.seedPurchased(cropId: "wheat", quantity: 5, totalCost: 25)))
    }

    func testBuySeedValidationRejectsInvalidRequestsAtomically() {
        let snapshotBefore = state!

        // Locked crop at Level 1 (Corn requires Lv 2)
        let locked = GameEngine.apply(.buySeed(cropId: "corn", quantity: 1), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(locked, .failure(.itemLocked(requiredLevel: 2)))
        XCTAssertEqual(state, snapshotBefore)

        // Insufficient coins
        let tooExpensive = GameEngine.apply(.buySeed(cropId: "carrot", quantity: 100), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(tooExpensive, .failure(.insufficientCoins(required: 1000, available: 200)))
        XCTAssertEqual(state, snapshotBefore)

        // Non-positive quantity
        let zeroQty = GameEngine.apply(.buySeed(cropId: "wheat", quantity: 0), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(zeroQty, .failure(.invalidQuantity))
        XCTAssertEqual(state, snapshotBefore)

        let negativeQty = GameEngine.apply(.buySeed(cropId: "wheat", quantity: -3), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(negativeQty, .failure(.invalidQuantity))
        XCTAssertEqual(state, snapshotBefore)
    }

    func testFullFourStageCropLifecycleAndWateringRequirement() throws {
        let plotId = try XCTUnwrap(state.world.plots.keys.first)
        XCTAssertEqual(state.world.plots[plotId]?.stage, .emptySoil)

        // 1. Plant Wheat (30s grow time, 1 plantXP, 2 harvestXP, yield 2)
        let seedsBefore = state.storage.quantity(of: "seed_wheat")
        _ = try GameEngine.apply(.plantCrop(plotId: plotId, cropId: "wheat"), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.storage.quantity(of: "seed_wheat"), seedsBefore - 1)
        if case .planted(let cropId, _) = state.world.plots[plotId]?.stage {
            XCTAssertEqual(cropId, "wheat")
        } else {
            XCTFail("Expected plot to enter .planted stage")
        }

        // Unwatered crop must NEVER mature even after 10 hours
        clock.advance(by: 36_000)
        GameEngine.tick(state: &state, catalog: catalog, now: clock.now())
        if case .planted = state.world.plots[plotId]?.stage {
            // Expected
        } else {
            XCTFail("Unwatered crop should remain .planted")
        }

        // Cannot harvest unwatered crop
        let earlyHarvest = GameEngine.apply(.harvestPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(earlyHarvest, .failure(.invalidPlotState))

        // 2. Water plot -> transitions to .growing
        _ = try GameEngine.apply(.waterPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now()).get()
        if case .growing(let cropId, _, _) = state.world.plots[plotId]?.stage {
            XCTAssertEqual(cropId, "wheat")
        } else {
            XCTFail("Expected plot to enter .growing stage after watering")
        }

        // Halfway through growth (15s / 30s = 0.5)
        clock.advance(by: 15)
        let midPlot = try XCTUnwrap(state.world.plots[plotId])
        let midSnap = try XCTUnwrap(FarmingEngine.growthSnapshot(for: midPlot, catalog: catalog, at: clock.now()))
        XCTAssertEqual(midSnap.progress, 0.5, accuracy: 0.001)
        XCTAssertFalse(midSnap.isReady)

        // 3. Complete growth (remaining 15s) -> .readyToHarvest
        clock.advance(by: 15)
        GameEngine.tick(state: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(state.world.plots[plotId]?.stage, .readyToHarvest(cropId: "wheat"))

        // 4. Harvest -> back to .emptySoil, Silo receives +2 crop_wheat, player gains XP
        let outcome = try GameEngine.apply(.harvestPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.world.plots[plotId]?.stage, .emptySoil)
        XCTAssertEqual(state.storage.quantity(of: "crop_wheat"), 2)
        XCTAssertEqual(state.player.xp, 3) // 1 plant + 2 harvest
        XCTAssertTrue(
            outcome.events.contains(.cropHarvested(plotId: plotId, cropId: "wheat", itemId: "crop_wheat", quantity: 2, xpGained: 2))
        )
    }

    func testBackwardsClockSkewNeverRevertsGrowth() throws {
        let plotId = try XCTUnwrap(state.world.plots.keys.first)
        _ = try GameEngine.apply(.plantCrop(plotId: plotId, cropId: "wheat"), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.waterPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now()).get()

        clock.advance(by: 30)
        GameEngine.tick(state: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(state.world.plots[plotId]?.stage, .readyToHarvest(cropId: "wheat"))

        // Move device clock backwards by 1 hour
        clock.advance(by: -3600)
        GameEngine.tick(state: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(state.world.plots[plotId]?.stage, .readyToHarvest(cropId: "wheat"))
    }

    func testHarvestBlockedWhenSiloFullWithoutLosingCrop() throws {
        let plotId = try XCTUnwrap(state.world.plots.keys.first)
        _ = try GameEngine.apply(.plantCrop(plotId: plotId, cropId: "wheat"), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.waterPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now()).get()
        clock.advance(by: 30)

        // Fill silo to 39 / 40 (only 1 space left, Wheat yields 2)
        state.storage.items["crop_carrot"] = 39

        let result = GameEngine.apply(.harvestPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(result, .failure(.storageFull(bucket: .silo, needed: 2, available: 1)))
        // Crop must still be intact and harvestable once space is freed!
        XCTAssertEqual(state.world.plots[plotId]?.stage, .readyToHarvest(cropId: "wheat"))
    }

    func testSpeedUpFreeWithinThresholdAndCostsGemsOtherwise() throws {
        let plotIds = Array(state.world.plots.keys)
        let plotA = plotIds[0]
        let plotB = plotIds[1]

        // Plant 2 Carrots (120s grow time)
        _ = try GameEngine.apply(.plantCrop(plotId: plotA, cropId: "carrot"), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.waterPlot(plotId: plotA), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.plantCrop(plotId: plotB, cropId: "carrot"), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.waterPlot(plotId: plotB), to: &state, catalog: catalog, now: clock.now()).get()

        // Immediately speed up plotA (120s remaining -> 1 Gem)
        let gemsBefore = state.player.gems
        _ = try GameEngine.apply(.speedUpPlot(plotId: plotA), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.player.gems, gemsBefore - 1)
        XCTAssertEqual(state.world.plots[plotA]?.stage, .readyToHarvest(cropId: "carrot"))

        // Advance to 10s remaining on plotB (<= 15s free threshold -> 0 Gems!)
        clock.advance(by: 110)
        let gemsBeforeFree = state.player.gems
        _ = try GameEngine.apply(.speedUpPlot(plotId: plotB), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.player.gems, gemsBeforeFree)
        XCTAssertEqual(state.world.plots[plotB]?.stage, .readyToHarvest(cropId: "carrot"))
    }

    func testLevelUpCascadeGrantsRewardsAndAllowsPlacingNewPlots() throws {
        let plotId = try XCTUnwrap(state.world.plots.keys.first)
        // Put player 2 XP away from Level 2 (Lv 1->2 needs 50 XP)
        state.player.xp = 48
        let coinsBefore = state.player.coins
        let gemsBefore = state.player.gems

        _ = try GameEngine.apply(.plantCrop(plotId: plotId, cropId: "wheat"), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.waterPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now()).get()
        clock.advance(by: 30)
        let outcome = try GameEngine.apply(.harvestPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now()).get()

        // 48 + 1 (plant) + 2 (harvest) = 51 -> Level 2 with 1 XP leftover!
        XCTAssertEqual(state.player.level, 2)
        XCTAssertEqual(state.player.xp, 1)
        XCTAssertEqual(state.player.coins, coinsBefore + 100)
        XCTAssertEqual(state.player.gems, gemsBefore + 3)
        XCTAssertEqual(state.world.availablePlotsToPlace, 2)
        XCTAssertTrue(outcome.events.contains(.leveledUp(newLevel: 2, rewardCoins: 100, rewardGems: 3, addedPlots: 2)))

        // Now Corn (Lv 2) should be buyable!
        _ = try GameEngine.apply(.buySeed(cropId: "corn", quantity: 1), to: &state, catalog: catalog, now: clock.now()).get()

        // Place one of the 2 newly unlocked plots on an open unlocked tile
        let newCoord = GridCoord(x: 18, y: 14)
        _ = try GameEngine.apply(.placeNewPlot(at: newCoord), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.world.plots.count, 7)
        XCTAssertEqual(state.world.availablePlotsToPlace, 1)

        // Cannot place on the same occupied tile
        let dup = GameEngine.apply(.placeNewPlot(at: newCoord), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(dup, .failure(.tileOccupied(newCoord)))
    }

    func testSellItemDirectlyValidatesSellableAndQuantity() throws {
        state.storage.items["crop_carrot"] = 5
        let coinsBefore = state.player.coins

        // Seeds are not directly sellable
        let sellSeed = GameEngine.apply(.sellItemDirectly(itemId: "seed_wheat", quantity: 1), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(sellSeed, .failure(.itemNotSellable("seed_wheat")))

        // Sell 3 Carrots (12 Coins each = 36 Coins)
        let outcome = try GameEngine.apply(.sellItemDirectly(itemId: "crop_carrot", quantity: 3), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.player.coins, coinsBefore + 36)
        XCTAssertEqual(state.storage.quantity(of: "crop_carrot"), 2)
        XCTAssertTrue(outcome.events.contains(.itemSold(itemId: "crop_carrot", quantity: 3, coinsEarned: 36)))

        // Cannot sell more than owned
        let oversell = GameEngine.apply(.sellItemDirectly(itemId: "crop_carrot", quantity: 3), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(oversell, .failure(.insufficientItems(itemId: "crop_carrot", required: 3, available: 2)))
    }
}

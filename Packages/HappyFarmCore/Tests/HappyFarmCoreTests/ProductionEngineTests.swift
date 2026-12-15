import Foundation
import XCTest
@testable import HappyFarmCore

final class ProductionEngineTests: XCTestCase {
    private var catalog: GameCatalog!
    private var clock: MutableTestClock!
    private var state: FarmState!

    override func setUpWithError() throws {
        catalog = try GameCatalog.loadBundled()
        clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .en)
    }

    func testWheatToFlourToBreadProductionChain() throws {
        state.player.level = 3
        state.player.coins = 1000
        state.storage.items["crop_wheat"] = 4

        // Build Feed Mill (120) & Bakery (350)
        _ = try GameEngine.apply(.buildProductionBuilding(buildingId: "feed_mill", origin: GridCoord(x: 14, y: 16)), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.buildProductionBuilding(buildingId: "bakery", origin: GridCoord(x: 17, y: 16)), to: &state, catalog: catalog, now: clock.now()).get()

        let feedMillId = try XCTUnwrap(state.world.buildings.values.first { $0.buildingId == "feed_mill" }?.id)
        let bakeryId = try XCTUnwrap(state.world.buildings.values.first { $0.buildingId == "bakery" }?.id)

        // Queue 2 Flour (each takes 2 Wheat & 60s)
        _ = try GameEngine.apply(.enqueueRecipe(buildingInstanceId: feedMillId, recipeId: "recipe_flour"), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.enqueueRecipe(buildingInstanceId: feedMillId, recipeId: "recipe_flour"), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.storage.quantity(of: "crop_wheat"), 0)

        // Queue is full at default 2 slots
        state.storage.items["crop_wheat"] = 2
        let fullQueue = GameEngine.apply(.enqueueRecipe(buildingInstanceId: feedMillId, recipeId: "recipe_flour"), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(fullQueue, .failure(.queueFull(maxSlots: 2)))

        // Advance offline by 120s -> BOTH Flour jobs finish sequentially!
        clock.advance(by: 120)
        GameEngine.tick(state: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(state.world.buildings[feedMillId]?.queue.count, 0)
        XCTAssertEqual(state.world.buildings[feedMillId]?.completedOutputs.count, 2)

        // Collect both Flour into Barn
        _ = try GameEngine.apply(.collectProductionOutput(buildingInstanceId: feedMillId), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.collectProductionOutput(buildingInstanceId: feedMillId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.storage.quantity(of: "good_flour"), 2)

        // Bake 1 Bread (2 Flour, 180s)
        _ = try GameEngine.apply(.enqueueRecipe(buildingInstanceId: bakeryId, recipeId: "recipe_bread"), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.storage.quantity(of: "good_flour"), 0)

        clock.advance(by: 180)
        _ = try GameEngine.apply(.collectProductionOutput(buildingInstanceId: bakeryId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.storage.quantity(of: "good_bread"), 1)
    }

    func testDairyJuiceAndJamProductionChains() throws {
        state.player.level = 12
        state.player.coins = 10_000
        state.storage.items["prod_milk"] = 2
        state.storage.items["crop_tomato"] = 2
        state.storage.items["crop_strawberry"] = 3

        _ = try GameEngine.apply(.buildProductionBuilding(buildingId: "dairy_factory", origin: GridCoord(x: 14, y: 16)), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.buildProductionBuilding(buildingId: "juice_factory", origin: GridCoord(x: 17, y: 16)), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.buildProductionBuilding(buildingId: "jam_factory", origin: GridCoord(x: 19, y: 16)), to: &state, catalog: catalog, now: clock.now()).get()

        let dairyId = try XCTUnwrap(state.world.buildings.values.first { $0.buildingId == "dairy_factory" }?.id)
        let juiceId = try XCTUnwrap(state.world.buildings.values.first { $0.buildingId == "juice_factory" }?.id)
        let jamId = try XCTUnwrap(state.world.buildings.values.first { $0.buildingId == "jam_factory" }?.id)

        _ = try GameEngine.apply(.enqueueRecipe(buildingInstanceId: dairyId, recipeId: "recipe_cheese"), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.enqueueRecipe(buildingInstanceId: juiceId, recipeId: "recipe_tomato_juice"), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.enqueueRecipe(buildingInstanceId: jamId, recipeId: "recipe_strawberry_jam"), to: &state, catalog: catalog, now: clock.now()).get()

        // Jump 15 minutes (900s) -> Cheese (480s), Tomato Juice (480s), Strawberry Jam (900s) all complete!
        clock.advance(by: 900)
        _ = try GameEngine.apply(.collectProductionOutput(buildingInstanceId: dairyId), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.collectProductionOutput(buildingInstanceId: juiceId), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.collectProductionOutput(buildingInstanceId: jamId), to: &state, catalog: catalog, now: clock.now()).get()

        XCTAssertEqual(state.storage.quantity(of: "good_cheese"), 1)
        XCTAssertEqual(state.storage.quantity(of: "good_tomato_juice"), 1)
        XCTAssertEqual(state.storage.quantity(of: "good_strawberry_jam"), 1)
    }

    func testSpeedUpUnlockSlotsAndBuildingUpgrade() throws {
        state.player.level = 13
        state.player.coins = 5000
        state.player.gems = 60
        state.storage.items["crop_wheat"] = 10

        _ = try GameEngine.apply(.buildProductionBuilding(buildingId: "feed_mill", origin: GridCoord(x: 14, y: 16)), to: &state, catalog: catalog, now: clock.now()).get()
        let feedMillId = try XCTUnwrap(state.world.buildings.values.first { $0.buildingId == "feed_mill" }?.id)

        // Unlock Slot 3 (15 Gems) & Slot 4 (30 Gems)
        _ = try GameEngine.apply(.unlockProductionQueueSlot(buildingInstanceId: feedMillId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.world.buildings[feedMillId]?.unlockedQueueSlots, 3)
        XCTAssertEqual(state.player.gems, 45)

        _ = try GameEngine.apply(.unlockProductionQueueSlot(buildingInstanceId: feedMillId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.world.buildings[feedMillId]?.unlockedQueueSlots, 4)
        XCTAssertEqual(state.player.gems, 15)

        // Upgrade Feed Mill to Lv 2 (-10% duration: 60s -> 54s)
        _ = try GameEngine.apply(.upgradeProductionBuilding(buildingInstanceId: feedMillId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.world.buildings[feedMillId]?.upgradeLevel, 2)

        _ = try GameEngine.apply(.enqueueRecipe(buildingInstanceId: feedMillId, recipeId: "recipe_flour"), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.world.buildings[feedMillId]?.queue.first?.effectiveDurationSeconds, 54)

        // Speed up immediately (54s remaining -> 1 Gem)
        _ = try GameEngine.apply(.speedUpProduction(buildingInstanceId: feedMillId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.player.gems, 14)
        XCTAssertEqual(state.world.buildings[feedMillId]?.completedOutputs.count, 1)
    }

    func testOutputTrayFullPausesQueueAndResumesOnCollect() throws {
        state.player.level = 3
        state.player.coins = 1000
        state.storage.items["crop_wheat"] = 4

        _ = try GameEngine.apply(.buildProductionBuilding(buildingId: "feed_mill", origin: GridCoord(x: 14, y: 16)), to: &state, catalog: catalog, now: clock.now()).get()
        let feedMillId = try XCTUnwrap(state.world.buildings.values.first { $0.buildingId == "feed_mill" }?.id)

        // Fill output tray to maxOutputTray = 6
        state.world.buildings[feedMillId]?.completedOutputs = Array(repeating: ItemStack(itemId: "good_flour", quantity: 1), count: 6)

        // Enqueue 1 Flour -> should pause with startedAt == nil
        _ = try GameEngine.apply(.enqueueRecipe(buildingInstanceId: feedMillId, recipeId: "recipe_flour"), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertNil(state.world.buildings[feedMillId]?.queue.first?.startedAt)

        // Even after 10 minutes, queued job stays paused while tray is full
        clock.advance(by: 600)
        GameEngine.tick(state: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(state.world.buildings[feedMillId]?.queue.count, 1)

        // Collect 1 item -> tray has room, queued job starts at current time!
        _ = try GameEngine.apply(.collectProductionOutput(buildingInstanceId: feedMillId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.world.buildings[feedMillId]?.completedOutputs.count, 5)
        XCTAssertEqual(state.world.buildings[feedMillId]?.queue.first?.startedAt, clock.now())

        // 60 seconds later -> finishes!
        clock.advance(by: 60)
        GameEngine.tick(state: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(state.world.buildings[feedMillId]?.queue.count, 0)
        XCTAssertEqual(state.world.buildings[feedMillId]?.completedOutputs.count, 6)
    }
}

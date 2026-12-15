import Foundation
import HappyFarmCore
import HappyFarmPersistence
import HappyFarmSpriteKit
import XCTest
@testable import HappyFarm

final class HappyFarmIntegrationTests: XCTestCase {
    @MainActor
    func testGameStoreEndToEndFarmingLoopAndPersistence() throws {
        let catalog = try GameCatalog.loadBundled()
        let repo = InMemoryFarmRepository()
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))

        let store = GameStore(catalog: catalog, repository: repo, clock: clock)
        XCTAssertEqual(store.state.player.level, 1)
        XCTAssertEqual(store.state.world.plots.count, 6)

        // Buy 2 more Wheat seeds so we have 6 total
        XCTAssertNoThrow(try store.dispatch(.buySeed(cropId: "wheat", quantity: 2)).get())
        XCTAssertEqual(store.state.storage.quantity(of: "seed_wheat"), 6)

        // Sweep-plant Wheat across all 6 plots
        store.activeTool = .plant(cropId: "wheat")
        for plotId in store.state.world.plots.keys {
            store.handleSceneInteraction(.sweptPlot(plotId, tool: .plant(cropId: "wheat")))
        }
        XCTAssertEqual(store.state.storage.quantity(of: "seed_wheat"), 0)

        // Sweep-water all 6 plots
        store.activeTool = .water
        for plotId in store.state.world.plots.keys {
            store.handleSceneInteraction(.sweptPlot(plotId, tool: .water))
        }

        // Advance time 30 seconds and tick
        clock.advance(by: 30)
        store.tickNow()
        XCTAssertTrue(store.state.world.plots.values.allSatisfy { $0.stage == .readyToHarvest(cropId: "wheat") })

        // Sweep-harvest all 6 plots -> 12 Wheat in Silo
        store.activeTool = .harvest
        for plotId in store.state.world.plots.keys {
            store.handleSceneInteraction(.sweptPlot(plotId, tool: .harvest))
        }
        XCTAssertEqual(store.state.storage.quantity(of: "crop_wheat"), 12)
        XCTAssertTrue(store.state.world.plots.values.allSatisfy { $0.stage == .emptySoil })

        // Sell all 12 Wheat -> +60 Coins
        let coinsBeforeSell = store.state.player.coins
        XCTAssertNoThrow(try store.dispatch(.sellItemDirectly(itemId: "crop_wheat", quantity: 12)).get())
        XCTAssertEqual(store.state.player.coins, coinsBeforeSell + 60)

        // Persist and reload cleanly into a fresh GameStore
        store.persistNow()
        let reloadedStore = GameStore(catalog: catalog, repository: repo, clock: clock)
        XCTAssertEqual(reloadedStore.state, store.state)
    }

    @MainActor
    func testGameStoreAnimalAndProductionEndToEndChain() throws {
        let catalog = try GameCatalog.loadBundled()
        let repo = InMemoryFarmRepository()
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))

        // Bootstrap an already-progressed Level 3 state into repo
        var seedState = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .en)
        seedState.player.level = 3
        seedState.player.coins = 2000
        seedState.storage.items["crop_wheat"] = 6
        seedState.storage.items["crop_corn"] = 2
        try repo.save(seedState, at: clock.now())

        let store = GameStore(catalog: catalog, repository: repo, clock: clock)

        // Place Feed Mill, Chicken Coop, and Bakery via scene placement interaction
        store.activeTool = .placeProductionBuilding(buildingId: "feed_mill")
        store.handleSceneInteraction(.tappedTile(GridCoord(x: 14, y: 16)))
        XCTAssertEqual(store.activeTool, .inspect)

        store.activeTool = .placeAnimalPen(animalId: "chicken")
        store.handleSceneInteraction(.tappedTile(GridCoord(x: 18, y: 12)))
        XCTAssertEqual(store.activeTool, .inspect)

        store.activeTool = .placeProductionBuilding(buildingId: "bakery")
        store.handleSceneInteraction(.tappedTile(GridCoord(x: 17, y: 16)))

        let feedMillId = try XCTUnwrap(store.state.world.buildings.values.first { $0.buildingId == "feed_mill" }?.id)
        let bakeryId = try XCTUnwrap(store.state.world.buildings.values.first { $0.buildingId == "bakery" }?.id)
        let coopId = try XCTUnwrap(store.state.world.pens.values.first { $0.animalId == "chicken" }?.id)

        // Craft 3 Chicken Feed & 1 Flour at Feed Mill
        XCTAssertNoThrow(try store.dispatch(.enqueueRecipe(buildingInstanceId: feedMillId, recipeId: "recipe_feed_chicken")).get())
        XCTAssertNoThrow(try store.dispatch(.enqueueRecipe(buildingInstanceId: feedMillId, recipeId: "recipe_flour")).get())

        clock.advance(by: 120)
        store.tickNow()
        XCTAssertNoThrow(try store.dispatch(.collectProductionOutput(buildingInstanceId: feedMillId)).get())
        XCTAssertNoThrow(try store.dispatch(.collectProductionOutput(buildingInstanceId: feedMillId)).get())
        XCTAssertEqual(store.state.storage.quantity(of: "feed_chicken"), 3)
        XCTAssertEqual(store.state.storage.quantity(of: "good_flour"), 1)

        // Adopt a Chicken, feed it, wait 5 min, collect Egg
        XCTAssertNoThrow(try store.dispatch(.buyAnimal(penId: coopId)).get())
        XCTAssertNoThrow(try store.dispatch(.feedAllHungryAnimals(penId: coopId)).get())
        clock.advance(by: 300)
        store.tickNow()
        XCTAssertNoThrow(try store.dispatch(.collectAllAnimalProducts(penId: coopId)).get())
        XCTAssertEqual(store.state.storage.quantity(of: "prod_egg"), 1)

        // Craft second Flour & bake 1 Bread at Bakery
        XCTAssertNoThrow(try store.dispatch(.enqueueRecipe(buildingInstanceId: feedMillId, recipeId: "recipe_flour")).get())
        clock.advance(by: 60)
        XCTAssertNoThrow(try store.dispatch(.collectProductionOutput(buildingInstanceId: feedMillId)).get())
        XCTAssertNoThrow(try store.dispatch(.enqueueRecipe(buildingInstanceId: bakeryId, recipeId: "recipe_bread")).get())
        clock.advance(by: 180)
        XCTAssertNoThrow(try store.dispatch(.collectProductionOutput(buildingInstanceId: bakeryId)).get())
        XCTAssertEqual(store.state.storage.quantity(of: "good_bread"), 1)
    }

    @MainActor
    func testGameStoreOrdersQuestsDailyAndExpansionIntegration() throws {
        let catalog = try GameCatalog.loadBundled()
        let repo = InMemoryFarmRepository()
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))

        let store = GameStore(catalog: catalog, repository: repo, clock: clock)

        // Claim Day 1 Daily Reward
        XCTAssertNoThrow(try store.dispatch(.claimDailyReward).get())
        XCTAssertEqual(store.state.quests.dailyRewardStreak, 1)

        // Upgrade Silo (+20 -> 60)
        XCTAssertNoThrow(try store.dispatch(.upgradeStorage(bucket: .silo)).get())
        XCTAssertEqual(store.state.storage.siloCapacity, 60)

        // Tapping physical Order Board opens Market; tapping Storage Barn opens Storage
        store.handleSceneInteraction(.tappedLandmark(.orderBoard))
        XCTAssertEqual(store.marketOpenSignal, 1)
        store.handleSceneInteraction(.tappedLandmark(.storageBarn))
        XCTAssertEqual(store.storageOpenSignal, 1)
    }
}

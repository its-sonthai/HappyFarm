import Foundation
import XCTest
@testable import HappyFarmCore

final class OfflineAndNotificationTests: XCTestCase {
    private var catalog: GameCatalog!
    private var clock: MutableTestClock!
    private var state: FarmState!

    override func setUpWithError() throws {
        catalog = try GameCatalog.loadBundled()
        clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .en)
    }

    func testOfflineSimulatorMultiHourReturnComputesExactDeltas() throws {
        state.player.level = 3
        state.player.coins = 2000
        state.storage.items["seed_carrot"] = 4
        state.storage.items["crop_wheat"] = 6
        state.storage.items["feed_chicken"] = 2

        // 1. Plant & water 2 Carrot plots (120s each)
        let plotIds = Array(state.world.plots.keys.prefix(2))
        for plotId in plotIds {
            _ = try GameEngine.apply(.plantCrop(plotId: plotId, cropId: "carrot"), to: &state, catalog: catalog, now: clock.now()).get()
            _ = try GameEngine.apply(.waterPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now()).get()
        }

        // 2. Build Chicken Coop, buy 1 Chicken & feed it (300s)
        _ = try GameEngine.apply(.buildAnimalPen(animalId: "chicken", origin: GridCoord(x: 18, y: 12)), to: &state, catalog: catalog, now: clock.now()).get()
        let coopId = try XCTUnwrap(state.world.pens.keys.first)
        _ = try GameEngine.apply(.buyAnimal(penId: coopId), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.feedAllHungryAnimals(penId: coopId), to: &state, catalog: catalog, now: clock.now()).get()

        // 3. Build Feed Mill & enqueue 2 Flour jobs (60s each, 1 output each)
        _ = try GameEngine.apply(.buildProductionBuilding(buildingId: "feed_mill", origin: GridCoord(x: 14, y: 16)), to: &state, catalog: catalog, now: clock.now()).get()
        let millId = try XCTUnwrap(state.world.buildings.keys.first)
        _ = try GameEngine.apply(.enqueueRecipe(buildingInstanceId: millId, recipeId: "recipe_flour"), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.enqueueRecipe(buildingInstanceId: millId, recipeId: "recipe_flour"), to: &state, catalog: catalog, now: clock.now()).get()

        // Simulate closing the app for 24 hours (86,400s)
        clock.advance(by: 86_400)
        let summary = OfflineSimulator.simulateOfflineReturn(state: &state, catalog: catalog, now: clock.now())

        XCTAssertEqual(summary.elapsedSeconds, 86_400, accuracy: 1.0)
        XCTAssertEqual(summary.maturedCropsCount, 2)
        XCTAssertEqual(summary.readyAnimalProductsCount, 1)
        XCTAssertEqual(summary.completedFactoryItemsCount, 2)
        XCTAssertTrue(summary.didResetDailyMissions)
        XCTAssertFalse(summary.clockMovedBackwards)
        XCTAssertTrue(summary.hasNotableProgress)
    }

    func testOfflineSimulatorProtectsAgainstBackwardsClockSkew() throws {
        let plotId = try XCTUnwrap(state.world.plots.keys.first)
        _ = try GameEngine.apply(.plantCrop(plotId: plotId, cropId: "carrot"), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.waterPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now()).get()

        let simulatedBefore = state.timestamps.lastSimulatedAt

        // User rewinds device clock backward by 3 hours
        let rewoundDate = clock.now().addingTimeInterval(-10_800)
        let summary = OfflineSimulator.simulateOfflineReturn(state: &state, catalog: catalog, now: rewoundDate)

        XCTAssertTrue(summary.clockMovedBackwards)
        XCTAssertEqual(summary.elapsedSeconds, 0)
        XCTAssertFalse(summary.hasNotableProgress)
        XCTAssertEqual(state.timestamps.lastSimulatedAt, simulatedBefore)
    }

    func testNotificationPlanBuilderSchedulesCropsAnimalsAndFactories() throws {
        state.player.level = 3
        state.player.coins = 2000
        state.storage.items["seed_carrot"] = 2
        state.storage.items["crop_wheat"] = 6
        state.storage.items["feed_chicken"] = 2

        let plotId = try XCTUnwrap(state.world.plots.keys.first)
        _ = try GameEngine.apply(.plantCrop(plotId: plotId, cropId: "carrot"), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.waterPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now()).get()

        _ = try GameEngine.apply(.buildAnimalPen(animalId: "chicken", origin: GridCoord(x: 18, y: 12)), to: &state, catalog: catalog, now: clock.now()).get()
        let coopId = try XCTUnwrap(state.world.pens.keys.first)
        _ = try GameEngine.apply(.buyAnimal(penId: coopId), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.feedAllHungryAnimals(penId: coopId), to: &state, catalog: catalog, now: clock.now()).get()

        _ = try GameEngine.apply(.buildProductionBuilding(buildingId: "feed_mill", origin: GridCoord(x: 14, y: 16)), to: &state, catalog: catalog, now: clock.now()).get()
        let millId = try XCTUnwrap(state.world.buildings.keys.first)
        _ = try GameEngine.apply(.enqueueRecipe(buildingInstanceId: millId, recipeId: "recipe_flour"), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.enqueueRecipe(buildingInstanceId: millId, recipeId: "recipe_flour"), to: &state, catalog: catalog, now: clock.now()).get()

        let plans = NotificationPlanBuilder.plannedNotifications(for: state, catalog: catalog, now: clock.now())
        XCTAssertEqual(plans.count, 3)

        let byId = Dictionary(uniqueKeysWithValues: plans.map { ($0.identifier, $0) })
        XCTAssertEqual(try XCTUnwrap(byId[NotificationPlanBuilder.cropIdentifier]).delaySeconds, 120, accuracy: 1.0)
        XCTAssertEqual(try XCTUnwrap(byId[NotificationPlanBuilder.factoryIdentifier]).delaySeconds, 120, accuracy: 1.0)
        XCTAssertEqual(try XCTUnwrap(byId[NotificationPlanBuilder.animalIdentifier]).delaySeconds, 300, accuracy: 1.0)

        // Advance 105 seconds -> crop & factory only have 15s left (< 30s lead threshold), only animal remains
        clock.advance(by: 105)
        let remainingPlans = NotificationPlanBuilder.plannedNotifications(for: state, catalog: catalog, now: clock.now())
        XCTAssertEqual(remainingPlans.map(\.identifier), [NotificationPlanBuilder.animalIdentifier])
    }
}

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
}

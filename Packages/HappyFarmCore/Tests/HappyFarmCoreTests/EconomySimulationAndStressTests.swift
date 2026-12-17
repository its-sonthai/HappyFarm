import Foundation
import XCTest
@testable import HappyFarmCore

final class EconomySimulationAndStressTests: XCTestCase {
    private var catalog: GameCatalog!
    private var clock: MutableTestClock!

    override func setUpWithError() throws {
        catalog = try GameCatalog.loadBundled()
        clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
    }

    func testFullLevel1ToLevel30ProgressionUnlockAllContentAndRecipes() throws {
        var state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .en)

        // 1. Advance deterministically from Level 1 to Level 30 through real XP thresholds
        while state.player.level < 30 {
            let needed = try XCTUnwrap(catalog.level(state.player.level)?.xpRequiredForNext)
            let events = EconomyLedger.grantXP(needed, state: &state, catalog: catalog)
            XCTAssertTrue(events.contains { if case .leveledUp = $0 { return true }; return false })
        }

        XCTAssertEqual(state.player.level, 30)
        XCTAssertEqual(state.player.xp, 0)
        XCTAssertEqual(state.world.plots.count + state.world.availablePlotsToPlace, 36)
        XCTAssertEqual(
            state.player.unlockedPerks,
            Set([.goldenHarvest, .masterRancher, .vipOrders, .masterArtisan, .villageMayor])
        )

        // Ensure abundant Coins/Gems & maxed storage for full-content crafting test
        state.player.coins = 500_000
        state.player.gems = 5_000
        for _ in 0..<catalog.world.maxStorageUpgradeLevel {
            _ = try GameEngine.apply(.upgradeStorage(bucket: .silo), to: &state, catalog: catalog, now: clock.now()).get()
            _ = try GameEngine.apply(.upgradeStorage(bucket: .barn), to: &state, catalog: catalog, now: clock.now()).get()
        }
        XCTAssertEqual(state.storage.siloCapacity, 240)
        XCTAssertEqual(state.storage.barnCapacity, 240)

        // 2. Unlock all 6 Land Zones
        for zone in catalog.world.landZones {
            _ = try GameEngine.apply(.unlockLandZone(zoneId: zone.id), to: &state, catalog: catalog, now: clock.now()).get()
        }
        XCTAssertEqual(state.world.unlockedZoneIds.count, 6)

        // Helper to locate a guaranteed open tile for any footprint across all unlocked zones
        func findOpenOrigin(footprint: GridSize) -> GridCoord? {
            var regions: [GridRect] = [catalog.world.startingUnlockedRect]
            for zone in catalog.world.landZones where state.world.unlockedZoneIds.contains(zone.id) {
                regions.append(zone.rect)
            }
            for region in regions {
                for coord in region.allCoords {
                    let candidate = GridRect(origin: coord, size: footprint)
                    if case .success = WorldLayoutQueries.validatePlacement(rect: candidate, in: state, catalog: catalog) {
                        return coord
                    }
                }
            }
            return nil
        }

        // 3. Place all unlocked plots (36 from Lv 1..30 + 6 bonus plots per unlocked land zone = 72 plots!)
        while state.world.availablePlotsToPlace > 0 {
            let origin = try XCTUnwrap(findOpenOrigin(footprint: GridSize(width: 1, height: 1)))
            _ = try GameEngine.apply(.placeNewPlot(at: origin), to: &state, catalog: catalog, now: clock.now()).get()
        }
        XCTAssertEqual(state.world.plots.count, 36 + catalog.world.landZones.count * ExpansionEngine.bonusPlotsPerLandZone)

        // 4. Build all 6 Animal Pens, upgrade each to Tier 3, adopt & collect every animal product
        for animal in catalog.animals {
            let origin = try XCTUnwrap(findOpenOrigin(footprint: animal.penFootprint))
            _ = try GameEngine.apply(.buildAnimalPen(animalId: animal.id, origin: origin), to: &state, catalog: catalog, now: clock.now()).get()
            let penId = try XCTUnwrap(state.world.pens.values.first { $0.animalId == animal.id }?.id)

            _ = try GameEngine.apply(.upgradeAnimalPen(penId: penId), to: &state, catalog: catalog, now: clock.now()).get()
            _ = try GameEngine.apply(.upgradeAnimalPen(penId: penId), to: &state, catalog: catalog, now: clock.now()).get()
            XCTAssertEqual(state.world.pens[penId]?.tier, 3)

            _ = try GameEngine.apply(.buyAnimal(penId: penId), to: &state, catalog: catalog, now: clock.now()).get()
            state.storage.items[animal.feedItemId] = 2
            _ = try GameEngine.apply(.feedAllHungryAnimals(penId: penId), to: &state, catalog: catalog, now: clock.now()).get()
            clock.advance(by: Double(animal.productionDurationSeconds + 10))
            _ = try GameEngine.apply(.collectAllAnimalProducts(penId: penId), to: &state, catalog: catalog, now: clock.now()).get()
            XCTAssertGreaterThanOrEqual(state.storage.quantity(of: animal.productItemId), 1)
        }
        XCTAssertEqual(state.world.pens.count, 6)

        // 5. Build all 5 Production Buildings, upgrade to Lv 3, and craft ALL 26 recipes!
        for building in catalog.buildings {
            let origin = try XCTUnwrap(findOpenOrigin(footprint: building.footprint))
            _ = try GameEngine.apply(.buildProductionBuilding(buildingId: building.id, origin: origin), to: &state, catalog: catalog, now: clock.now()).get()
            let instId = try XCTUnwrap(state.world.buildings.values.first { $0.buildingId == building.id }?.id)
            _ = try GameEngine.apply(.upgradeProductionBuilding(buildingInstanceId: instId), to: &state, catalog: catalog, now: clock.now()).get()
            _ = try GameEngine.apply(.upgradeProductionBuilding(buildingInstanceId: instId), to: &state, catalog: catalog, now: clock.now()).get()
            XCTAssertEqual(state.world.buildings[instId]?.upgradeLevel, 3)
        }
        XCTAssertEqual(state.world.buildings.count, 5)

        for recipe in catalog.recipes {
            // Clear storage slightly so Silo/Barn never fills mid-craft loop
            state.storage.items.removeAll()
            for input in recipe.inputs {
                state.storage.items[input.itemId] = input.quantity
            }
            let instId = try XCTUnwrap(state.world.buildings.values.first { $0.buildingId == recipe.buildingId }?.id)
            _ = try GameEngine.apply(.enqueueRecipe(buildingInstanceId: instId, recipeId: recipe.id), to: &state, catalog: catalog, now: clock.now()).get()
            clock.advance(by: Double(recipe.craftDurationSeconds + 10))
            _ = try GameEngine.apply(.collectProductionOutput(buildingInstanceId: instId), to: &state, catalog: catalog, now: clock.now()).get()
            XCTAssertGreaterThanOrEqual(state.storage.quantity(of: recipe.output.itemId), recipe.output.quantity)
        }

        // 6. Place high-charm decorations and verify charm bonus caps cleanly at 10%
        for _ in 0..<5 {
            _ = try GameEngine.apply(.buyDecoration(decorationId: "deco_festival_fountain"), to: &state, catalog: catalog, now: clock.now()).get()
            let origin = try XCTUnwrap(findOpenOrigin(footprint: GridSize(width: 2, height: 2)))
            _ = try GameEngine.apply(.placeDecoration(decorationId: "deco_festival_fountain", origin: origin), to: &state, catalog: catalog, now: clock.now()).get()
        }
        XCTAssertGreaterThanOrEqual(WorldLayoutQueries.totalCharmScore(in: state, catalog: catalog), 650)
        XCTAssertEqual(OrderBoardEngine.charmCoinBonusRatio(in: state, catalog: catalog), 0.10, accuracy: 0.0001)

        assertStrictInvariants(state: state)
    }

    func testStorageFullBoundariesProtectHarvestAndCollectWithoutItemLoss() throws {
        var state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .en)
        state.player.level = 3
        state.player.coins = 2000

        // Fill Silo completely (40/40)
        state.storage.items["crop_wheat"] = state.storage.siloCapacity
        let plotId = try XCTUnwrap(state.world.plots.keys.first)
        state.world.plots[plotId]?.stage = .readyToHarvest(cropId: "wheat")

        // Harvest rejected without destroying ready crop!
        let harvestRes = GameEngine.apply(.harvestPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now())
        if case .failure(.storageFull(let bucket, _, _)) = harvestRes {
            XCTAssertEqual(bucket, .silo)
        } else {
            return XCTFail("Expected Silo storageFull error")
        }
        XCTAssertEqual(state.world.plots[plotId]?.stage, .readyToHarvest(cropId: "wheat"))

        // Upgrade Silo (+20 -> 60), then retry harvest -> succeeds with full yield!
        _ = try GameEngine.apply(.upgradeStorage(bucket: .silo), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.harvestPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.storage.quantity(of: "crop_wheat"), 42)
        XCTAssertEqual(state.world.plots[plotId]?.stage, .emptySoil)

        // Fill Barn completely (40/40) and verify animal product is preserved on failure
        state.storage.items["prod_egg"] = state.storage.barnCapacity
        _ = try GameEngine.apply(.buildAnimalPen(animalId: "chicken", origin: GridCoord(x: 18, y: 12)), to: &state, catalog: catalog, now: clock.now()).get()
        let coopId = try XCTUnwrap(state.world.pens.keys.first)
        _ = try GameEngine.apply(.buyAnimal(penId: coopId), to: &state, catalog: catalog, now: clock.now()).get()
        state.world.pens[coopId]?.animals[0].status = .readyToCollect

        let collectRes = GameEngine.apply(.collectAllAnimalProducts(penId: coopId), to: &state, catalog: catalog, now: clock.now())
        if case .failure(.storageFull(let bucket, _, _)) = collectRes {
            XCTAssertEqual(bucket, .barn)
        } else {
            return XCTFail("Expected Barn storageFull error")
        }
        XCTAssertEqual(state.world.pens[coopId]?.animals[0].status, .readyToCollect)

        _ = try GameEngine.apply(.upgradeStorage(bucket: .barn), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.collectAllAnimalProducts(penId: coopId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.storage.quantity(of: "prod_egg"), 41)
    }

    func testRapid500CommandStressMaintainsStrictNonNegativeInvariants() throws {
        var state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .vi)
        let plotIds = Array(state.world.plots.keys)

        for step in 0..<500 {
            let plotId = plotIds[step % plotIds.count]
            let command: FarmCommand
            switch step % 10 {
            case 0:
                command = .buySeed(cropId: "wheat", quantity: (step % 3) + 1)
            case 1:
                command = .plantCrop(plotId: plotId, cropId: "wheat")
            case 2:
                command = .waterPlot(plotId: plotId)
            case 3:
                clock.advance(by: 35)
                command = .harvestPlot(plotId: plotId)
            case 4:
                command = .sellItemDirectly(itemId: "crop_wheat", quantity: 2)
            case 5:
                let orderId = state.orders.orders[step % max(1, state.orders.orders.count)].id
                command = .deliverOrder(orderId: orderId)
            case 6:
                command = .buySeed(cropId: "wheat", quantity: -5) // invalid negative test
            case 7:
                command = .sellItemDirectly(itemId: "crop_wheat", quantity: 9999) // over-quantity test
            case 8:
                command = .claimMainQuest
            default:
                command = .claimDailyReward
            }

            _ = GameEngine.apply(command, to: &state, catalog: catalog, now: clock.now())
            assertStrictInvariants(state: state)
        }
    }

    private func assertStrictInvariants(state: FarmState) {
        XCTAssertGreaterThanOrEqual(state.player.coins, 0)
        XCTAssertGreaterThanOrEqual(state.player.gems, 0)
        XCTAssertGreaterThanOrEqual(state.player.xp, 0)
        XCTAssertGreaterThanOrEqual(state.player.level, 1)
        XCTAssertLessThanOrEqual(state.player.level, catalog.maxLevel)
        XCTAssertLessThanOrEqual(state.world.plots.count, ExpansionEngine.maxTotalFarmPlots)
        XCTAssertTrue(state.storage.items.values.allSatisfy { $0 > 0 })
        XCTAssertTrue(state.storage.storedDecorations.values.allSatisfy { $0 > 0 })
        XCTAssertLessThanOrEqual(state.storage.usedCapacity(for: .silo, catalog: catalog), state.storage.siloCapacity)
        XCTAssertLessThanOrEqual(state.storage.usedCapacity(for: .barn, catalog: catalog), state.storage.barnCapacity)
    }
}

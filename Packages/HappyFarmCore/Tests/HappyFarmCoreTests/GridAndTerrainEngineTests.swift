import Foundation
import HappyFarmCore
import XCTest

final class GridAndTerrainEngineTests: XCTestCase {
    func testDefaultTerrainHasNaturalGroundAndZeroPlotsUnderFarmhouse() throws {
        let catalog = try GameCatalog.loadBundled()
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        let state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .en)

        // Farmhouse courtyard must be stone ground and strictly reject tilling
        let courtyard = WorldLayoutQueries.farmhouseCourtyardRect(catalog: catalog)
        for coord in courtyard.allCoords {
            XCTAssertEqual(WorldLayoutQueries.terrainType(at: coord, in: state, catalog: catalog), .stoneGround)
            XCTAssertFalse(state.world.plots.values.contains(where: { $0.coord == coord }), "No plot may sit inside farmhouse courtyard")
        }

        // Unified neighbor lookup returns 4 orthogonal / 8 diagonal neighbors inside map
        let ortho = WorldLayoutQueries.gridNeighbors(of: GridCoord(x: 16, y: 16), includeDiagonals: false, catalog: catalog)
        let diag = WorldLayoutQueries.gridNeighbors(of: GridCoord(x: 16, y: 16), includeDiagonals: true, catalog: catalog)
        XCTAssertEqual(ortho.count, 4)
        XCTAssertEqual(diag.count, 8)
    }

    func testHoeTillingShovelUntillingAndAxePickaxeObstacleClearing() throws {
        let catalog = try GameCatalog.loadBundled()
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        var state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .en)

        // 1. Hoe refuses stone courtyard around Farmhouse
        let stoneTile = GridCoord(x: 13, y: 12)
        let badTill = GameEngine.apply(.tillTile(at: stoneTile), to: &state, catalog: catalog, now: clock.now())
        guard case .failure(.tileOccupied) = badTill else {
            return XCTFail("Hoe must reject Farmhouse stone courtyard")
        }

        // 2. Hoe tills valid open natural meadow tile -> creates tilled plot & decrements quota
        let openTile = GridCoord(x: 18, y: 15)
        let quotaBefore = state.world.availablePlotsToPlace
        let tillOut = try GameEngine.apply(.tillTile(at: openTile), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.world.availablePlotsToPlace, quotaBefore - 1)
        XCTAssertEqual(WorldLayoutQueries.terrainType(at: openTile, in: state, catalog: catalog), .tilledSoil)
        let tilledPlot = try XCTUnwrap(state.world.plots.values.first { $0.coord == openTile })
        XCTAssertTrue(tillOut.events.contains(.tileTilled(plotId: tilledPlot.id, coord: openTile)))

        // 3. Shovel reverts empty tilled plot back to natural dirt & refunds plot quota
        _ = try GameEngine.apply(.untillPlot(plotId: tilledPlot.id), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertNil(state.world.plots[tilledPlot.id])
        XCTAssertEqual(state.world.availablePlotsToPlace, quotaBefore)
        XCTAssertEqual(WorldLayoutQueries.terrainType(at: openTile, in: state, catalog: catalog), .dirt)

        // 4. Boulder requires Pickaxe (Axe is rejected); clearing awards Stone & Coins!
        let boulder = try XCTUnwrap(state.world.naturalObstacles.values.first { $0.kind == .boulder })
        let wrongTool = GameEngine.apply(.clearObstacle(obstacleId: boulder.id, tool: .axe), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(wrongTool, .failure(.unsupportedAction))

        let stoneBefore = state.world.expansionMaterials["stone", default: 0]
        let coinsBefore = state.player.coins
        _ = try GameEngine.apply(.clearObstacle(obstacleId: boulder.id, tool: .pickaxe), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertNil(state.world.naturalObstacles[boulder.id])
        XCTAssertEqual(state.world.expansionMaterials["stone"], stoneBefore + 1)
        XCTAssertGreaterThan(state.player.coins, coinsBefore)

        // 5. Wild bush / log requires Axe; clearing awards Wood!
        let bush = try XCTUnwrap(state.world.naturalObstacles.values.first { $0.kind == .wildBush })
        let woodBefore = state.world.expansionMaterials["wood", default: 0]
        _ = try GameEngine.apply(.clearObstacle(obstacleId: bush.id, tool: .axe), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertNil(state.world.naturalObstacles[bush.id])
        XCTAssertEqual(state.world.expansionMaterials["wood"], woodBefore + 1)
    }

    func testPhase6BuildModePlaceMoveRotateRemoveAndExpansionPreservesOldEntities() throws {
        let catalog = try GameCatalog.loadBundled()
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        var state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .en)
        state.player.level = 11
        state.player.coins = 5000

        // Buy & place a 2x1 Garden Bench (deco_garden_bench) rotated 90 degrees (rotation: 1 -> 1x2 footprint!)
        _ = try GameEngine.apply(.buyDecoration(decorationId: "deco_garden_bench"), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.placeDecoration(decorationId: "deco_garden_bench", origin: GridCoord(x: 18, y: 12), rotation: 1), to: &state, catalog: catalog, now: clock.now()).get()

        let benchId = try XCTUnwrap(state.world.decorations.keys.first)
        XCTAssertEqual(state.world.decorations[benchId]?.rotation, 1)

        // Rotate again (1 -> 2, footprint 2x1) & Move to a new open tile (16, 16)
        _ = try GameEngine.apply(.rotateDecoration(instanceId: benchId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.world.decorations[benchId]?.rotation, 2)

        _ = try GameEngine.apply(.moveDecoration(instanceId: benchId, to: GridCoord(x: 16, y: 16), rotation: 0), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.world.decorations[benchId]?.origin, GridCoord(x: 16, y: 16))

        // Reject moving on top of Farmhouse courtyard!
        let badMove = GameEngine.apply(.moveDecoration(instanceId: benchId, to: GridCoord(x: 11, y: 11), rotation: 0), to: &state, catalog: catalog, now: clock.now())
        guard case .failure(.tileOccupied) = badMove else {
            return XCTFail("Build Mode must reject placing/moving over Farmhouse")
        }

        // Unlock East Meadow zone -> preserves bench & existing plots, opens new tiles cleanly!
        let plotsBefore = state.world.plots
        _ = try GameEngine.apply(.unlockLandZone(zoneId: "zone_east_meadow"), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.world.plots, plotsBefore)
        XCTAssertNotNil(state.world.decorations[benchId])
        XCTAssertTrue(WorldLayoutQueries.isTileUnlocked(GridCoord(x: 24, y: 14), state: state, catalog: catalog))

        // Move bench into newly unlocked East Meadow!
        _ = try GameEngine.apply(.moveDecoration(instanceId: benchId, to: GridCoord(x: 24, y: 14), rotation: 0), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.world.decorations[benchId]?.origin, GridCoord(x: 24, y: 14))

        // Remove returns bench safely to storedDecorations inventory
        _ = try GameEngine.apply(.removePlacedDecoration(instanceId: benchId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertNil(state.world.decorations[benchId])
        XCTAssertEqual(state.storage.storedDecorations["deco_garden_bench"], 1)
    }

    func testSingleStarterHouseBuildingDemolishRefundFenceLv1AndExtraPlotExpansion() throws {
        let catalog = try GameCatalog.loadBundled()
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        var state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .vi)

        // 1. Starter fence, cobble path & daisy patch are available immediately at Level 1!
        XCTAssertEqual(catalog.decoration(id: "deco_wood_fence")?.unlockLevel, 1)
        _ = try GameEngine.apply(.buyDecoration(decorationId: "deco_wood_fence"), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.placeDecoration(decorationId: "deco_wood_fence", origin: GridCoord(x: 15, y: 14), rotation: 2), to: &state, catalog: catalog, now: clock.now()).get()
        let fenceId = try XCTUnwrap(state.world.decorations.keys.first)
        XCTAssertEqual(state.world.decorations[fenceId]?.rotation, 2, "Horizontal fence rotation must persist")

        // 2. Buying extra plot permit (+1 for 120 Coins) & unlocking land zone (+6 bonus plots)
        state.player.level = 5
        state.player.coins = 5_000
        let quotaBeforeBuy = state.world.availablePlotsToPlace
        _ = try GameEngine.apply(.buyExtraPlotPermit, to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.world.availablePlotsToPlace, quotaBeforeBuy + 1)
        XCTAssertEqual(state.player.coins, 5_000 - ExpansionEngine.extraPlotPermitCost)

        let quotaBeforeZone = state.world.availablePlotsToPlace
        _ = try GameEngine.apply(.unlockLandZone(zoneId: "zone_east_meadow"), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.world.availablePlotsToPlace, quotaBeforeZone + ExpansionEngine.bonusPlotsPerLandZone)

        // 3. Build Feed Mill & Chicken Coop -> Move -> Demolish with 50% Coin refund!
        _ = try GameEngine.apply(.buildProductionBuilding(buildingId: "feed_mill", origin: GridCoord(x: 14, y: 16)), to: &state, catalog: catalog, now: clock.now()).get()
        let millId = try XCTUnwrap(state.world.buildings.keys.first)
        _ = try GameEngine.apply(.moveBuilding(instanceId: millId, to: GridCoord(x: 17, y: 16)), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.world.buildings[millId]?.origin, GridCoord(x: 17, y: 16))

        let coinsBeforeMillDemolish = state.player.coins
        let millCost = try XCTUnwrap(catalog.building(id: "feed_mill")?.buildCost)
        _ = try GameEngine.apply(.demolishBuilding(instanceId: millId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertNil(state.world.buildings[millId])
        XCTAssertEqual(state.player.coins, coinsBeforeMillDemolish + millCost / 2)

        _ = try GameEngine.apply(.buildAnimalPen(animalId: "chicken", origin: GridCoord(x: 18, y: 12)), to: &state, catalog: catalog, now: clock.now()).get()
        let penId = try XCTUnwrap(state.world.pens.keys.first)
        _ = try GameEngine.apply(.buyAnimal(penId: penId), to: &state, catalog: catalog, now: clock.now()).get()
        let coinsBeforePenDemolish = state.player.coins
        let chickenDef = try XCTUnwrap(catalog.animal(id: "chicken"))
        _ = try GameEngine.apply(.demolishPen(penId: penId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertNil(state.world.pens[penId])
        XCTAssertEqual(state.player.coins, coinsBeforePenDemolish + (chickenDef.penBuildCost + chickenDef.animalCost) / 2)
    }
}

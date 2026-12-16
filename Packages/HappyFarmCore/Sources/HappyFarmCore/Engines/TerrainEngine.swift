import Foundation

/// Pure engine handling Hoe tilling, Shovel un-tilling, and Axe/Pickaxe obstacle clearing
/// with strict Unified Isometric Grid occupancy validation.
public enum TerrainEngine {
    /// Uses the Hoe tool to convert a valid natural ground tile (grass/wildGrass/dirt) into a tilled farm plot.
    public static func tillTile(
        at coord: GridCoord,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard state.world.availablePlotsToPlace > 0 else {
            return .failure(.noAvailablePlotsToPlace)
        }

        let tileRect = GridRect(origin: coord, size: GridSize(width: 1, height: 1))
        if case .failure(let err) = WorldLayoutQueries.validatePlacement(rect: tileRect, in: state, catalog: catalog) {
            return .failure(err)
        }

        let terrain = WorldLayoutQueries.terrainType(at: coord, in: state, catalog: catalog)
        guard terrain.isTillable else {
            return .failure(.tileOccupied(coord))
        }

        let newPlot = FarmPlotState(id: UUID(), coord: coord, stage: .emptySoil)
        state.world.plots[newPlot.id] = newPlot
        state.world.availablePlotsToPlace -= 1
        state.world.terrainOverrides[coord.terrainStorageKey] = .tilledSoil

        let xpEvents = ProgressionEngine.grantXP(2, to: &state, catalog: catalog)
        return .success([.tileTilled(plotId: newPlot.id, coord: coord)] + xpEvents)
    }

    /// Uses the Shovel tool to revert an empty tilled soil plot back into natural dirt & refund the plot allowance.
    public static func untillPlot(
        plotId: UUID,
        state: inout FarmState
    ) -> Result<[GameEvent], GameError> {
        guard let plot = state.world.plots[plotId] else {
            return .failure(.entityNotFound(plotId))
        }
        guard plot.stage == .emptySoil else {
            return .failure(.invalidPlotState)
        }

        state.world.plots.removeValue(forKey: plotId)
        state.world.availablePlotsToPlace += 1
        state.world.terrainOverrides[plot.coord.terrainStorageKey] = .dirt
        return .success([.plotUntilled(coord: plot.coord)])
    }

    /// Uses Axe (bushes/logs/old trees) or Pickaxe (boulders) to clear a natural obstacle for materials, coins & XP.
    public static func clearObstacle(
        obstacleId: UUID,
        tool: ClearingToolKind,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard let obstacle = state.world.naturalObstacles[obstacleId] else {
            return .failure(.entityNotFound(obstacleId))
        }
        guard WorldLayoutQueries.isTileUnlocked(obstacle.coord, state: state, catalog: catalog) else {
            return .failure(.tileLocked(obstacle.coord))
        }
        guard obstacle.kind.requiredTool == tool else {
            return .failure(.unsupportedAction)
        }

        state.world.naturalObstacles.removeValue(forKey: obstacleId)
        state.world.terrainOverrides[obstacle.coord.terrainStorageKey] = .dirt

        let matId = obstacle.kind.rewardMaterialId
        let matAmt = obstacle.kind.rewardMaterialAmount
        state.world.expansionMaterials[matId, default: 0] += matAmt
        state.player.coins += obstacle.kind.rewardCoins

        let xpEvents = ProgressionEngine.grantXP(obstacle.kind.rewardXP, to: &state, catalog: catalog)
        return .success([
            .obstacleCleared(
                obstacleId: obstacleId,
                kind: obstacle.kind,
                coord: obstacle.coord,
                materialId: matId,
                materialAmount: matAmt,
                coinsEarned: obstacle.kind.rewardCoins
            )
        ] + xpEvents)
    }
}

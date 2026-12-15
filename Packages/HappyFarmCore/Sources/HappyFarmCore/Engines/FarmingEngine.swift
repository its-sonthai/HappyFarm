import Foundation

public struct CropGrowthSnapshot: Equatable, Sendable {
    public let cropId: String
    public let progress: Double
    public let remainingSeconds: TimeInterval
    public let isReady: Bool

    public init(cropId: String, progress: Double, remainingSeconds: TimeInterval, isReady: Bool) {
        self.cropId = cropId
        self.progress = progress
        self.remainingSeconds = remainingSeconds
        self.isReady = isReady
    }
}

public enum FarmingEngine {
    public static func growthSnapshot(
        for plot: FarmPlotState,
        catalog: GameCatalog,
        at now: Date
    ) -> CropGrowthSnapshot? {
        switch plot.stage {
        case .emptySoil:
            return nil
        case .planted(let cropId, _):
            guard let crop = catalog.crop(id: cropId) else { return nil }
            return CropGrowthSnapshot(
                cropId: cropId,
                progress: 0,
                remainingSeconds: Double(crop.growDurationSeconds),
                isReady: false
            )
        case .growing(let cropId, _, let wateredAt):
            guard let crop = catalog.crop(id: cropId) else { return nil }
            let duration = Double(max(1, crop.growDurationSeconds))
            let elapsed = max(0, now.timeIntervalSince(wateredAt))
            let progress = min(1.0, elapsed / duration)
            let remaining = max(0, duration - elapsed)
            return CropGrowthSnapshot(
                cropId: cropId,
                progress: progress,
                remainingSeconds: remaining,
                isReady: remaining <= 0
            )
        case .readyToHarvest(let cropId):
            return CropGrowthSnapshot(
                cropId: cropId,
                progress: 1.0,
                remainingSeconds: 0,
                isReady: true
            )
        }
    }

    public static func advanceCrops(
        state: inout FarmState,
        catalog: GameCatalog,
        now: Date
    ) {
        for (plotId, plot) in state.world.plots {
            if case .growing(let cropId, _, let wateredAt) = plot.stage,
               let crop = catalog.crop(id: cropId) {
                let elapsed = max(0, now.timeIntervalSince(wateredAt))
                if elapsed >= Double(crop.growDurationSeconds) {
                    var updated = plot
                    updated.stage = .readyToHarvest(cropId: cropId)
                    state.world.plots[plotId] = updated
                }
            }
        }
    }

    public static func buySeed(
        cropId: String,
        quantity: Int,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard quantity > 0 else { return .failure(.invalidQuantity) }
        guard let crop = catalog.crop(id: cropId) else {
            return .failure(.cropNotFound(cropId))
        }
        guard state.player.level >= crop.unlockLevel else {
            return .failure(.itemLocked(requiredLevel: crop.unlockLevel))
        }

        let totalCost = crop.seedCost * quantity
        if case .failure(let error) = EconomyLedger.spendCoins(totalCost, state: &state) {
            return .failure(error)
        }

        if case .failure(let error) = EconomyLedger.addItem(
            crop.seedItemId,
            quantity: quantity,
            state: &state,
            catalog: catalog
        ) {
            // Rollback coins on unexpected failure
            EconomyLedger.earnCoins(totalCost, state: &state)
            return .failure(error)
        }

        return .success([.seedPurchased(cropId: cropId, quantity: quantity, totalCost: totalCost)])
    }

    public static func plantCrop(
        plotId: UUID,
        cropId: String,
        now: Date,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard var plot = state.world.plots[plotId] else {
            return .failure(.entityNotFound(plotId))
        }
        guard plot.stage == .emptySoil else {
            return .failure(.invalidPlotState)
        }
        guard let crop = catalog.crop(id: cropId) else {
            return .failure(.cropNotFound(cropId))
        }
        guard state.player.level >= crop.unlockLevel else {
            return .failure(.itemLocked(requiredLevel: crop.unlockLevel))
        }

        if case .failure(let error) = EconomyLedger.removeItem(crop.seedItemId, quantity: 1, state: &state) {
            return .failure(error)
        }

        plot.stage = .planted(cropId: cropId, plantedAt: now)
        state.world.plots[plotId] = plot

        var events: [GameEvent] = [.cropPlanted(plotId: plotId, cropId: cropId, xpGained: crop.plantXP)]
        events.append(contentsOf: EconomyLedger.grantXP(crop.plantXP, state: &state, catalog: catalog))
        return .success(events)
    }

    public static func waterPlot(
        plotId: UUID,
        now: Date,
        state: inout FarmState
    ) -> Result<[GameEvent], GameError> {
        guard var plot = state.world.plots[plotId] else {
            return .failure(.entityNotFound(plotId))
        }
        guard case .planted(let cropId, let plantedAt) = plot.stage else {
            return .failure(.invalidPlotState)
        }

        plot.stage = .growing(cropId: cropId, plantedAt: plantedAt, wateredAt: now)
        state.world.plots[plotId] = plot
        return .success([.cropWatered(plotId: plotId, cropId: cropId)])
    }

    public static func harvestPlot(
        plotId: UUID,
        now: Date,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        advanceCrops(state: &state, catalog: catalog, now: now)

        guard var plot = state.world.plots[plotId] else {
            return .failure(.entityNotFound(plotId))
        }
        guard case .readyToHarvest(let cropId) = plot.stage else {
            return .failure(.invalidPlotState)
        }
        guard let crop = catalog.crop(id: cropId) else {
            return .failure(.cropNotFound(cropId))
        }

        // Validate and deposit into Silo BEFORE clearing the plot
        if case .failure(let error) = EconomyLedger.addItem(
            crop.harvestItemId,
            quantity: crop.harvestYield,
            state: &state,
            catalog: catalog
        ) {
            return .failure(error)
        }

        plot.stage = .emptySoil
        state.world.plots[plotId] = plot

        var events: [GameEvent] = [
            .cropHarvested(
                plotId: plotId,
                cropId: cropId,
                itemId: crop.harvestItemId,
                quantity: crop.harvestYield,
                xpGained: crop.harvestXP
            )
        ]
        events.append(contentsOf: EconomyLedger.grantXP(crop.harvestXP, state: &state, catalog: catalog))
        return .success(events)
    }

    public static func speedUpPlot(
        plotId: UUID,
        now: Date,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        advanceCrops(state: &state, catalog: catalog, now: now)

        guard var plot = state.world.plots[plotId] else {
            return .failure(.entityNotFound(plotId))
        }
        guard case .growing(let cropId, _, _) = plot.stage,
              let snapshot = growthSnapshot(for: plot, catalog: catalog, at: now),
              !snapshot.isReady else {
            return .failure(.nothingToSpeedUp)
        }

        let gemCost = EconomyLedger.speedUpGemCost(
            remainingSeconds: snapshot.remainingSeconds,
            freeThresholdSeconds: catalog.world.freeSpeedUpThresholdSeconds
        )
        if gemCost > 0 {
            if case .failure(let error) = EconomyLedger.spendGems(gemCost, state: &state) {
                return .failure(error)
            }
        }

        plot.stage = .readyToHarvest(cropId: cropId)
        state.world.plots[plotId] = plot
        return .success([])
    }

    public static func placeNewPlot(
        at coord: GridCoord,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard state.world.availablePlotsToPlace > 0 else {
            return .failure(.noAvailablePlotsToPlace)
        }
        let rect = GridRect(origin: coord, size: GridSize(width: 1, height: 1))
        if case .failure(let error) = WorldLayoutQueries.validatePlacement(rect: rect, in: state, catalog: catalog) {
            return .failure(error)
        }

        let newPlot = FarmPlotState(id: UUID(), coord: coord, stage: .emptySoil)
        state.world.plots[newPlot.id] = newPlot
        state.world.availablePlotsToPlace -= 1
        return .success([])
    }

    public static func movePlot(
        plotId: UUID,
        to coord: GridCoord,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard var plot = state.world.plots[plotId] else {
            return .failure(.entityNotFound(plotId))
        }
        let rect = GridRect(origin: coord, size: GridSize(width: 1, height: 1))
        if case .failure(let error) = WorldLayoutQueries.validatePlacement(
            rect: rect,
            in: state,
            catalog: catalog,
            ignoringEntityId: plotId
        ) {
            return .failure(error)
        }

        plot.coord = coord
        state.world.plots[plotId] = plot
        return .success([])
    }
}

import Foundation

public enum GameEngine {
    /// Advances time-based world state deterministically while protecting against backwards clock changes.
    public static func tick(
        state: inout FarmState,
        catalog: GameCatalog,
        now: Date
    ) {
        let effectiveNow = max(now, state.timestamps.lastSimulatedAt)
        FarmingEngine.advanceCrops(state: &state, catalog: catalog, now: effectiveNow)
        state.timestamps.lastSimulatedAt = effectiveNow
    }

    /// Applies a single validated player command atomically to `FarmState`.
    public static func apply(
        _ command: FarmCommand,
        to state: inout FarmState,
        catalog: GameCatalog,
        now: Date
    ) -> Result<CommandOutcome, GameError> {
        let effectiveNow = max(now, state.timestamps.lastSimulatedAt)
        tick(state: &state, catalog: catalog, now: effectiveNow)

        var working = state
        let result: Result<[GameEvent], GameError>

        switch command {
        case .buySeed(let cropId, let quantity):
            result = FarmingEngine.buySeed(cropId: cropId, quantity: quantity, state: &working, catalog: catalog)

        case .plantCrop(let plotId, let cropId):
            result = FarmingEngine.plantCrop(plotId: plotId, cropId: cropId, now: effectiveNow, state: &working, catalog: catalog)

        case .waterPlot(let plotId):
            result = FarmingEngine.waterPlot(plotId: plotId, now: effectiveNow, state: &working)

        case .harvestPlot(let plotId):
            result = FarmingEngine.harvestPlot(plotId: plotId, now: effectiveNow, state: &working, catalog: catalog)

        case .speedUpPlot(let plotId):
            result = FarmingEngine.speedUpPlot(plotId: plotId, now: effectiveNow, state: &working, catalog: catalog)

        case .placeNewPlot(let coord):
            result = FarmingEngine.placeNewPlot(at: coord, state: &working, catalog: catalog)

        case .movePlot(let plotId, let coord):
            result = FarmingEngine.movePlot(plotId: plotId, to: coord, state: &working, catalog: catalog)

        case .sellItemDirectly(let itemId, let quantity):
            result = sellItemDirectly(itemId: itemId, quantity: quantity, state: &working, catalog: catalog)

        case .setLanguage(let language):
            working.player.language = language
            result = .success([])

        case .renameFarm(let newName):
            let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return .failure(.invalidQuantity) }
            working.player.farmName = String(trimmed.prefix(32))
            result = .success([])

        case .advanceFTUE(let step):
            working.player.ftueStep = max(working.player.ftueStep, step)
            result = .success([])

        case .buildAnimalPen,
             .buyAnimal,
             .feedAnimal,
             .feedAllHungryAnimals,
             .collectAnimalProduct,
             .upgradeAnimalPen,
             .buildProductionBuilding,
             .enqueueRecipe,
             .collectProductionOutput,
             .speedUpProduction,
             .unlockProductionQueueSlot,
             .upgradeProductionBuilding,
             .deliverOrder,
             .trashOrder,
             .upgradeStorage,
             .unlockLandZone,
             .buyDecoration,
             .placeDecoration,
             .removePlacedDecoration,
             .claimMainQuest,
             .claimDailyMission,
             .claimDailyCompletionBonus,
             .claimDailyReward:
            result = .failure(.unsupportedAction)
        }

        switch result {
        case .success(let events):
            state = working
            return .success(CommandOutcome(events: events))
        case .failure(let error):
            // Transactional rollback: `state` remains completely unchanged on error
            return .failure(error)
        }
    }

    private static func sellItemDirectly(
        itemId: String,
        quantity: Int,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard quantity > 0 else { return .failure(.invalidQuantity) }
        guard let item = catalog.item(id: itemId) else {
            return .failure(.itemNotFound(itemId))
        }
        guard item.sellable else {
            return .failure(.itemNotSellable(itemId))
        }
        if case .failure(let error) = EconomyLedger.removeItem(itemId, quantity: quantity, state: &state) {
            return .failure(error)
        }

        let coinsEarned = item.baseSellPrice * quantity
        EconomyLedger.earnCoins(coinsEarned, state: &state)
        return .success([.itemSold(itemId: itemId, quantity: quantity, coinsEarned: coinsEarned)])
    }
}

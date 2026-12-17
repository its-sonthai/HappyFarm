import Foundation

public enum GameEngine {
    /// Advances time-based world state deterministically while protecting against backwards clock changes.
    public static func tick(
        state: inout FarmState,
        catalog: GameCatalog,
        now: Date,
        calendar: Calendar = .current
    ) {
        let effectiveNow = max(now, state.timestamps.lastSimulatedAt)
        FarmingEngine.advanceCrops(state: &state, catalog: catalog, now: effectiveNow)
        AnimalEngine.advanceAnimals(state: &state, catalog: catalog, now: effectiveNow)
        ProductionEngine.advanceProduction(state: &state, catalog: catalog, now: effectiveNow)
        OrderBoardEngine.ensureOrdersPopulated(state: &state, catalog: catalog, now: effectiveNow)
        QuestEngine.refreshDailyIfNeeded(state: &state, catalog: catalog, now: effectiveNow, calendar: calendar)
        MonetizationEngine.refreshDailyAdCapIfNeeded(state: &state, now: effectiveNow, calendar: calendar)
        state.timestamps.lastSimulatedAt = effectiveNow
    }

    /// Applies a single validated player command atomically to `FarmState`.
    public static func apply(
        _ command: FarmCommand,
        to state: inout FarmState,
        catalog: GameCatalog,
        now: Date,
        calendar: Calendar = .current
    ) -> Result<CommandOutcome, GameError> {
        let effectiveNow = max(now, state.timestamps.lastSimulatedAt)
        tick(state: &state, catalog: catalog, now: effectiveNow, calendar: calendar)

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

        case .tillTile(let coord):
            result = TerrainEngine.tillTile(at: coord, state: &working, catalog: catalog)

        case .untillPlot(let plotId):
            result = TerrainEngine.untillPlot(plotId: plotId, state: &working)

        case .clearObstacle(let obstacleId, let tool):
            result = TerrainEngine.clearObstacle(obstacleId: obstacleId, tool: tool, state: &working, catalog: catalog)

        case .buildAnimalPen(let animalId, let origin):
            result = AnimalEngine.buildPen(animalId: animalId, origin: origin, state: &working, catalog: catalog)

        case .buyAnimal(let penId):
            result = AnimalEngine.buyAnimal(penId: penId, state: &working, catalog: catalog)

        case .feedAnimal(let penId, let animalInstanceId):
            result = AnimalEngine.feedAnimal(penId: penId, animalInstanceId: animalInstanceId, now: effectiveNow, state: &working, catalog: catalog)

        case .feedAllHungryAnimals(let penId):
            result = AnimalEngine.feedAllHungryAnimals(penId: penId, now: effectiveNow, state: &working, catalog: catalog)

        case .collectAnimalProduct(let penId, let animalInstanceId):
            result = AnimalEngine.collectProduct(penId: penId, animalInstanceId: animalInstanceId, now: effectiveNow, state: &working, catalog: catalog)

        case .collectAllAnimalProducts(let penId):
            result = AnimalEngine.collectAllReadyProducts(penId: penId, now: effectiveNow, state: &working, catalog: catalog)

        case .upgradeAnimalPen(let penId):
            result = AnimalEngine.upgradePen(penId: penId, state: &working, catalog: catalog)

        case .buildProductionBuilding(let buildingId, let origin):
            result = ProductionEngine.buildBuilding(buildingId: buildingId, origin: origin, state: &working, catalog: catalog)

        case .enqueueRecipe(let buildingInstanceId, let recipeId):
            result = ProductionEngine.enqueueRecipe(buildingInstanceId: buildingInstanceId, recipeId: recipeId, now: effectiveNow, state: &working, catalog: catalog)

        case .collectProductionOutput(let buildingInstanceId):
            result = ProductionEngine.collectOutput(buildingInstanceId: buildingInstanceId, now: effectiveNow, state: &working, catalog: catalog)

        case .speedUpProduction(let buildingInstanceId):
            result = ProductionEngine.speedUpActiveJob(buildingInstanceId: buildingInstanceId, now: effectiveNow, state: &working, catalog: catalog)

        case .unlockProductionQueueSlot(let buildingInstanceId):
            result = ProductionEngine.unlockQueueSlot(buildingInstanceId: buildingInstanceId, state: &working, catalog: catalog)

        case .upgradeProductionBuilding(let buildingInstanceId):
            result = ProductionEngine.upgradeBuilding(buildingInstanceId: buildingInstanceId, state: &working, catalog: catalog)

        case .sellItemDirectly(let itemId, let quantity):
            result = sellItemDirectly(itemId: itemId, quantity: quantity, state: &working, catalog: catalog)

        case .deliverOrder(let orderId):
            result = OrderBoardEngine.deliverOrder(orderId: orderId, now: effectiveNow, state: &working, catalog: catalog)

        case .trashOrder(let orderId):
            result = OrderBoardEngine.trashOrder(orderId: orderId, now: effectiveNow, state: &working)

        case .upgradeStorage(let bucket):
            result = ExpansionEngine.upgradeStorage(bucket: bucket, state: &working, catalog: catalog)

        case .unlockLandZone(let zoneId):
            result = ExpansionEngine.unlockLandZone(zoneId: zoneId, state: &working, catalog: catalog)

        case .buyExtraPlotPermit:
            result = ExpansionEngine.buyExtraPlotPermit(state: &working)

        case .buyDecoration(let decorationId):
            result = ExpansionEngine.buyDecoration(decorationId: decorationId, state: &working, catalog: catalog)

        case .placeDecoration(let decorationId, let origin, let rotation):
            result = ExpansionEngine.placeDecoration(decorationId: decorationId, origin: origin, rotation: rotation, state: &working, catalog: catalog)

        case .moveDecoration(let instanceId, let origin, let rotation):
            result = ExpansionEngine.moveDecoration(instanceId: instanceId, to: origin, rotation: rotation, state: &working, catalog: catalog)

        case .rotateDecoration(let instanceId):
            result = ExpansionEngine.rotateDecoration(instanceId: instanceId, state: &working, catalog: catalog)

        case .moveBuilding(let instanceId, let origin):
            result = ExpansionEngine.moveBuilding(instanceId: instanceId, to: origin, state: &working, catalog: catalog)

        case .movePen(let penId, let origin):
            result = ExpansionEngine.movePen(penId: penId, to: origin, state: &working, catalog: catalog)

        case .demolishBuilding(let instanceId):
            result = ExpansionEngine.demolishBuilding(instanceId: instanceId, state: &working, catalog: catalog)

        case .demolishPen(let penId):
            result = ExpansionEngine.demolishPen(penId: penId, state: &working, catalog: catalog)

        case .removePlacedDecoration(let instanceId):
            result = ExpansionEngine.removePlacedDecoration(instanceId: instanceId, state: &working)

        case .claimMainQuest:
            result = QuestEngine.claimMainQuest(state: &working, catalog: catalog)

        case .claimDailyMission(let missionId):
            result = QuestEngine.claimDailyMission(missionId: missionId, state: &working, catalog: catalog)

        case .claimDailyCompletionBonus:
            result = QuestEngine.claimDailyCompletionBonus(state: &working, catalog: catalog)

        case .claimDailyReward:
            result = QuestEngine.claimDailyReward(now: effectiveNow, state: &working, catalog: catalog, calendar: calendar)

        case .adoptPet(let petId):
            result = PetEngine.adoptPet(petId: petId, state: &working, catalog: catalog)

        case .selectCompanionPet(let petId):
            result = PetEngine.selectCompanion(petId: petId, state: &working, catalog: catalog)

        case .deselectCompanionPet:
            result = PetEngine.deselectCompanion(state: &working)

        case .petCompanion(let petId):
            result = PetEngine.petCompanion(petId: petId, now: effectiveNow, state: &working, catalog: catalog)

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

        case .grantVerifiedPurchase(let productId, let transactionId, let coins, let gems, let decorationIds, let isNonConsumable):
            result = MonetizationEngine.grantVerifiedPurchase(
                productId: productId,
                transactionId: transactionId,
                coins: coins,
                gems: gems,
                decorationIds: decorationIds,
                isNonConsumable: isNonConsumable,
                state: &working,
                catalog: catalog
            )

        case .claimRewardedAdBonus(let kind):
            result = MonetizationEngine.claimRewardedAdBonus(
                kind: kind,
                now: effectiveNow,
                state: &working,
                catalog: catalog,
                calendar: calendar
            )
        }

        switch result {
        case .success(let events):
            QuestEngine.record(events: events, state: &working, catalog: catalog)
            state = working
            return .success(CommandOutcome(events: events))
        case .failure(let error):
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

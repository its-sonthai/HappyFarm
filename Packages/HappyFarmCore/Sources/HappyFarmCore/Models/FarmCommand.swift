import Foundation

public enum FarmCommand: Equatable, Sendable {
    // Farming
    case buySeed(cropId: String, quantity: Int)
    case plantCrop(plotId: UUID, cropId: String)
    case waterPlot(plotId: UUID)
    case harvestPlot(plotId: UUID)
    case speedUpPlot(plotId: UUID)
    case placeNewPlot(at: GridCoord)
    case movePlot(plotId: UUID, to: GridCoord)
    case tillTile(at: GridCoord)
    case untillPlot(plotId: UUID)
    case clearObstacle(obstacleId: UUID, tool: ClearingToolKind)

    // Animals
    case buildAnimalPen(animalId: String, origin: GridCoord)
    case buyAnimal(penId: UUID)
    case feedAnimal(penId: UUID, animalInstanceId: UUID)
    case feedAllHungryAnimals(penId: UUID)
    case collectAnimalProduct(penId: UUID, animalInstanceId: UUID)
    case collectAllAnimalProducts(penId: UUID)
    case upgradeAnimalPen(penId: UUID)

    // Production
    case buildProductionBuilding(buildingId: String, origin: GridCoord)
    case enqueueRecipe(buildingInstanceId: UUID, recipeId: String)
    case collectProductionOutput(buildingInstanceId: UUID)
    case speedUpProduction(buildingInstanceId: UUID)
    case unlockProductionQueueSlot(buildingInstanceId: UUID)
    case upgradeProductionBuilding(buildingInstanceId: UUID)

    // Economy, Market & Storage
    case sellItemDirectly(itemId: String, quantity: Int)
    case deliverOrder(orderId: UUID)
    case trashOrder(orderId: UUID)
    case upgradeStorage(bucket: StorageBucket)

    // Expansion & Decorations (Build Mode)
    case unlockLandZone(zoneId: String)
    case buyExtraPlotPermit
    case buyDecoration(decorationId: String)
    case placeDecoration(decorationId: String, origin: GridCoord, rotation: Int = 0)
    case moveDecoration(instanceId: UUID, to: GridCoord, rotation: Int? = nil)
    case rotateDecoration(instanceId: UUID)
    case moveBuilding(instanceId: UUID, to: GridCoord)
    case movePen(penId: UUID, to: GridCoord)
    case demolishBuilding(instanceId: UUID)
    case demolishPen(penId: UUID)
    case removePlacedDecoration(instanceId: UUID)

    // Quests & Daily
    case claimMainQuest
    case claimDailyMission(missionId: String)
    case claimDailyCompletionBonus
    case claimDailyReward

    // Pet Companions
    case adoptPet(petId: String)
    case selectCompanionPet(petId: String)
    case deselectCompanionPet
    case petCompanion(petId: String)

    // Profile & Settings
    case setLanguage(AppLanguage)
    case renameFarm(String)
    case advanceFTUE(step: Int)

    // Monetization (Player-First IAP & Voluntary Rewarded Ads)
    case grantVerifiedPurchase(
        productId: String,
        transactionId: String,
        coins: Int,
        gems: Int,
        decorationIds: [String],
        isNonConsumable: Bool
    )
    case claimRewardedAdBonus(kind: RewardedAdBonusKind)
}

public enum RewardedAdBonusKind: Equatable, Hashable, Codable, Sendable {
    case cozyCoinsAndGem
    case mysterySeedBox
    case speedUpPlot15Min(plotId: UUID)
    case speedUpProduction15Min(buildingInstanceId: UUID)
}

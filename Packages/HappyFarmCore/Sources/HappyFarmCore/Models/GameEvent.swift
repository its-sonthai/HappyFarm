import Foundation

public enum GameEvent: Equatable, Sendable {
    case seedPurchased(cropId: String, quantity: Int, totalCost: Int)
    case cropPlanted(plotId: UUID, cropId: String, xpGained: Int)
    case cropWatered(plotId: UUID, cropId: String)
    case cropHarvested(plotId: UUID, cropId: String, itemId: String, quantity: Int, xpGained: Int)

    case penBuilt(penId: UUID, animalId: String)
    case animalPurchased(penId: UUID, animalId: String)
    case animalFed(penId: UUID, animalId: String, count: Int)
    case animalProductCollected(penId: UUID, itemId: String, quantity: Int, xpGained: Int)

    case productionBuildingBuilt(instanceId: UUID, buildingId: String)
    case recipeEnqueued(instanceId: UUID, recipeId: String)
    case productionCollected(instanceId: UUID, buildingId: String, itemId: String, quantity: Int, xpGained: Int)

    case itemSold(itemId: String, quantity: Int, coinsEarned: Int)
    case orderDelivered(orderId: UUID, coinsEarned: Int, xpGained: Int)
    case storageUpgraded(bucket: StorageBucket, newCapacity: Int)
    case zoneUnlocked(zoneId: String)
    case decorationPlaced(decorationId: String, charmAdded: Int)

    case leveledUp(newLevel: Int, rewardCoins: Int, rewardGems: Int, addedPlots: Int)
    case mainQuestClaimed(questId: String)
    case dailyMissionClaimed(missionId: String)
    case dailyBonusClaimed
    case dailyRewardClaimed(day: Int)

    case purchaseGranted(productId: String, coins: Int, gems: Int)
    case rewardedAdClaimed(kind: RewardedAdBonusKind)

    case petAdopted(petId: String)
    case companionPetSelected(petId: String)
    case companionPetDeselected
    case companionPetted(petId: String, affection: Int)

    case tileTilled(plotId: UUID, coord: GridCoord)
    case plotUntilled(coord: GridCoord)
    case obstacleCleared(obstacleId: UUID, kind: NaturalObstacleKind, coord: GridCoord, materialId: String, materialAmount: Int, coinsEarned: Int)
    case structureMoved(instanceId: UUID, origin: GridCoord)
    case structureDemolished(instanceId: UUID, refundCoins: Int)
    case plotPermitPurchased(costCoins: Int, availablePlots: Int)
}

public struct CommandOutcome: Equatable, Sendable {
    public let events: [GameEvent]

    public init(events: [GameEvent] = []) {
        self.events = events
    }
}

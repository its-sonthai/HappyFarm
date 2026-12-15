import Foundation

public enum ItemCategory: String, Codable, CaseIterable, Sendable, Hashable {
    case seed
    case crop
    case feed
    case animalProduct
    case processedGood
}

public enum StorageBucket: String, Codable, CaseIterable, Sendable, Hashable {
    case inventory
    case silo
    case barn
}

public struct ItemStack: Codable, Equatable, Hashable, Sendable {
    public let itemId: String
    public let quantity: Int

    public init(itemId: String, quantity: Int) {
        self.itemId = itemId
        self.quantity = quantity
    }
}

public struct ItemDefinition: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let name: LocalizedText
    public let category: ItemCategory
    public let storageBucket: StorageBucket
    public let baseSellPrice: Int
    public let sellable: Bool
    public let unlockLevel: Int
    public let iconName: String

    public init(
        id: String,
        name: LocalizedText,
        category: ItemCategory,
        storageBucket: StorageBucket,
        baseSellPrice: Int,
        sellable: Bool,
        unlockLevel: Int,
        iconName: String
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.storageBucket = storageBucket
        self.baseSellPrice = baseSellPrice
        self.sellable = sellable
        self.unlockLevel = unlockLevel
        self.iconName = iconName
    }
}

public struct CropDefinition: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let name: LocalizedText
    public let seedItemId: String
    public let harvestItemId: String
    public let seedCost: Int
    public let growDurationSeconds: Int
    public let harvestYield: Int
    public let plantXP: Int
    public let harvestXP: Int
    public let unlockLevel: Int
    public let accentColorHex: String

    public var totalXP: Int { plantXP + harvestXP }
}

public struct PenUpgradeTier: Codable, Equatable, Hashable, Sendable {
    public let tier: Int
    public let capacity: Int
    public let speedMultiplier: Double
    public let upgradeCostCoins: Int
    public let requiredLevel: Int
}

public struct AnimalDefinition: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let name: LocalizedText
    public let penId: String
    public let penName: LocalizedText
    public let penBuildCost: Int
    public let penFootprint: GridSize
    public let animalCost: Int
    public let feedItemId: String
    public let productItemId: String
    public let productionDurationSeconds: Int
    public let collectXP: Int
    public let unlockLevel: Int
    public let accentColorHex: String
    public let penTiers: [PenUpgradeTier]

    public func tierSpec(for tier: Int) -> PenUpgradeTier? {
        penTiers.first(where: { $0.tier == tier })
    }
}

public struct BuildingUpgradeTier: Codable, Equatable, Hashable, Sendable {
    public let level: Int
    public let speedMultiplier: Double
    public let upgradeCostCoins: Int
    public let requiredLevel: Int
}

public struct ProductionBuildingDefinition: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let name: LocalizedText
    public let buildCost: Int
    public let unlockLevel: Int
    public let footprint: GridSize
    public let defaultQueueSlots: Int
    public let maxQueueSlots: Int
    public let slotGemCosts: [Int]
    public let maxOutputTray: Int
    public let accentColorHex: String
    public let upgradeTiers: [BuildingUpgradeTier]

    public func tierSpec(for level: Int) -> BuildingUpgradeTier? {
        upgradeTiers.first(where: { $0.level == level })
    }
}

public struct RecipeDefinition: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let buildingId: String
    public let inputs: [ItemStack]
    public let output: ItemStack
    public let craftDurationSeconds: Int
    public let craftXP: Int
    public let unlockLevel: Int
}

public enum PerkID: String, Codable, CaseIterable, Sendable, Hashable {
    case goldenHarvest
    case masterRancher
    case vipOrders
    case masterArtisan
    case villageMayor
}

public struct LevelDefinition: Codable, Equatable, Hashable, Sendable {
    public let level: Int
    public let xpRequiredForNext: Int
    public let rewardCoins: Int
    public let rewardGems: Int
    public let additionalPlots: Int
    public let perks: [PerkID]
    public let unlocksSummary: LocalizedText
}

public enum QuestObjectiveKind: String, Codable, CaseIterable, Sendable, Hashable {
    case harvestCrop
    case buildPen
    case collectAnimalProduct
    case craftItem
    case craftAtBuilding
    case deliverOrder
    case unlockZone
    case placeDecoration
    case sellItems
}

public struct QuestObjective: Codable, Equatable, Hashable, Sendable {
    public let kind: QuestObjectiveKind
    public let targetId: String?
    public let targetCount: Int
}

public struct MainQuestDefinition: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let orderIndex: Int
    public let title: LocalizedText
    public let description: LocalizedText
    public let requiredLevel: Int
    public let objective: QuestObjective
    public let rewardCoins: Int
    public let rewardXP: Int
    public let rewardGems: Int
    public let rewardItems: [ItemStack]
}

public struct DailyMissionTemplate: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let title: LocalizedText
    public let minLevel: Int
    public let objective: QuestObjective
    public let rewardCoins: Int
    public let rewardXP: Int
}

public struct DailyCompletionBonus: Codable, Equatable, Hashable, Sendable {
    public let rewardCoins: Int
    public let rewardGems: Int
    public let rewardXP: Int
}

public struct DailyRewardDefinition: Codable, Equatable, Hashable, Sendable {
    public let day: Int
    public let rewardCoins: Int
    public let rewardGems: Int
    public let rewardItems: [ItemStack]
    public let label: LocalizedText
}

public struct LandZoneDefinition: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let name: LocalizedText
    public let rect: GridRect
    public let unlockLevel: Int
    public let costCoins: Int
}

public struct DecorationDefinition: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let name: LocalizedText
    public let costCoins: Int
    public let costGems: Int
    public let unlockLevel: Int
    public let charmScore: Int
    public let footprint: GridSize
    public let accentColorHex: String
}

public struct WorldConfig: Codable, Equatable, Hashable, Sendable {
    public let schemaVersion: Int
    public let gridWidth: Int
    public let gridHeight: Int
    public let startingCoins: Int
    public let startingGems: Int
    public let startingSiloCapacity: Int
    public let startingBarnCapacity: Int
    public let storageUpgradeStep: Int
    public let storageUpgradeBaseCost: Int
    public let storageUpgradeGrowthFactor: Double
    public let maxStorageUpgradeLevel: Int
    public let orderBoardBonusMultiplier: Double
    public let orderBoardXPMultiplier: Double
    public let orderBoardSlotCount: Int
    public let freeSpeedUpThresholdSeconds: Int
    public let startingUnlockedRect: GridRect
    public let farmhouseRect: GridRect
    public let orderBoardRect: GridRect
    public let startingPlots: [GridCoord]
    public let startingItems: [ItemStack]
    public let landZones: [LandZoneDefinition]
    public let decorations: [DecorationDefinition]

    public func storageUpgradeCost(currentUpgradeLevel: Int) -> Int {
        let raw = Double(storageUpgradeBaseCost) * pow(storageUpgradeGrowthFactor, Double(max(0, currentUpgradeLevel)))
        return Int((raw / 10.0).rounded()) * 10
    }
}

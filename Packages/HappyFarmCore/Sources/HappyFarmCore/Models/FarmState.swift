import Foundation

public struct PlayerProfile: Codable, Equatable, Hashable, Sendable {
    public var farmName: String
    public var level: Int
    public var xp: Int
    public var coins: Int
    public var gems: Int
    public var language: AppLanguage
    public var ftueStep: Int
    public var unlockedPerks: Set<PerkID>

    public init(
        farmName: String = "My Little Village",
        level: Int = 1,
        xp: Int = 0,
        coins: Int = 200,
        gems: Int = 15,
        language: AppLanguage = .vi,
        ftueStep: Int = 0,
        unlockedPerks: Set<PerkID> = []
    ) {
        self.farmName = farmName
        self.level = level
        self.xp = xp
        self.coins = coins
        self.gems = gems
        self.language = language
        self.ftueStep = ftueStep
        self.unlockedPerks = unlockedPerks
    }
}

public struct StorageState: Codable, Equatable, Hashable, Sendable {
    public var siloCapacity: Int
    public var barnCapacity: Int
    public var siloUpgradeLevel: Int
    public var barnUpgradeLevel: Int
    public var items: [String: Int]
    public var storedDecorations: [String: Int]

    public init(
        siloCapacity: Int,
        barnCapacity: Int,
        siloUpgradeLevel: Int = 0,
        barnUpgradeLevel: Int = 0,
        items: [String: Int] = [:],
        storedDecorations: [String: Int] = [:]
    ) {
        self.siloCapacity = siloCapacity
        self.barnCapacity = barnCapacity
        self.siloUpgradeLevel = siloUpgradeLevel
        self.barnUpgradeLevel = barnUpgradeLevel
        self.items = items
        self.storedDecorations = storedDecorations
    }

    public func quantity(of itemId: String) -> Int {
        max(0, items[itemId, default: 0])
    }

    public func usedCapacity(for bucket: StorageBucket, catalog: GameCatalog) -> Int {
        guard bucket != .inventory else { return 0 }
        return items.reduce(into: 0) { partial, entry in
            guard entry.value > 0, let def = catalog.item(id: entry.key), def.storageBucket == bucket else { return }
            partial += entry.value
        }
    }

    public func capacity(for bucket: StorageBucket) -> Int {
        switch bucket {
        case .inventory: return Int.max
        case .silo: return siloCapacity
        case .barn: return barnCapacity
        }
    }
}

public enum PlotStage: Codable, Equatable, Hashable, Sendable {
    case emptySoil
    case planted(cropId: String, plantedAt: Date)
    case growing(cropId: String, plantedAt: Date, wateredAt: Date)
    case readyToHarvest(cropId: String)

    public var cropId: String? {
        switch self {
        case .emptySoil:
            return nil
        case .planted(let cropId, _),
             .growing(let cropId, _, _),
             .readyToHarvest(let cropId):
            return cropId
        }
    }
}

public struct FarmPlotState: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public var coord: GridCoord
    public var stage: PlotStage

    public init(id: UUID = UUID(), coord: GridCoord, stage: PlotStage = .emptySoil) {
        self.id = id
        self.coord = coord
        self.stage = stage
    }
}

public enum AnimalStatus: Codable, Equatable, Hashable, Sendable {
    case hungry
    case producing(startedAt: Date)
    case readyToCollect
}

public struct AnimalInstanceState: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public var status: AnimalStatus

    public init(id: UUID = UUID(), status: AnimalStatus = .hungry) {
        self.id = id
        self.status = status
    }
}

public struct AnimalPenState: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public let animalId: String
    public var origin: GridCoord
    public var tier: Int
    public var animals: [AnimalInstanceState]

    public init(
        id: UUID = UUID(),
        animalId: String,
        origin: GridCoord,
        tier: Int = 1,
        animals: [AnimalInstanceState] = []
    ) {
        self.id = id
        self.animalId = animalId
        self.origin = origin
        self.tier = tier
        self.animals = animals
    }
}

public struct ProductionJob: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public let recipeId: String
    public var startedAt: Date?
    public let effectiveDurationSeconds: Int

    public init(
        id: UUID = UUID(),
        recipeId: String,
        startedAt: Date? = nil,
        effectiveDurationSeconds: Int
    ) {
        self.id = id
        self.recipeId = recipeId
        self.startedAt = startedAt
        self.effectiveDurationSeconds = effectiveDurationSeconds
    }
}

public struct ProductionBuildingState: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public let buildingId: String
    public var origin: GridCoord
    public var upgradeLevel: Int
    public var unlockedQueueSlots: Int
    public var queue: [ProductionJob]
    public var completedOutputs: [ItemStack]

    public init(
        id: UUID = UUID(),
        buildingId: String,
        origin: GridCoord,
        upgradeLevel: Int = 1,
        unlockedQueueSlots: Int = 2,
        queue: [ProductionJob] = [],
        completedOutputs: [ItemStack] = []
    ) {
        self.id = id
        self.buildingId = buildingId
        self.origin = origin
        self.upgradeLevel = upgradeLevel
        self.unlockedQueueSlots = unlockedQueueSlots
        self.queue = queue
        self.completedOutputs = completedOutputs
    }
}

public struct PlacedDecorationState: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public let decorationId: String
    public var origin: GridCoord
    public var rotation: Int

    public init(id: UUID = UUID(), decorationId: String, origin: GridCoord, rotation: Int = 0) {
        self.id = id
        self.decorationId = decorationId
        self.origin = origin
        self.rotation = ((rotation % 4) + 4) % 4
    }

    enum CodingKeys: String, CodingKey {
        case id, decorationId, origin, rotation
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(UUID.self, forKey: .id)
        self.decorationId = try c.decode(String.self, forKey: .decorationId)
        self.origin = try c.decode(GridCoord.self, forKey: .origin)
        self.rotation = try c.decodeIfPresent(Int.self, forKey: .rotation) ?? 0
    }
}

public struct WorldState: Codable, Equatable, Hashable, Sendable {
    public var unlockedZoneIds: Set<String>
    public var availablePlotsToPlace: Int
    public var plots: [UUID: FarmPlotState]
    public var pens: [UUID: AnimalPenState]
    public var buildings: [UUID: ProductionBuildingState]
    public var decorations: [UUID: PlacedDecorationState]
    public var terrainOverrides: [String: TerrainType]
    public var naturalObstacles: [UUID: NaturalObstacleState]
    public var expansionMaterials: [String: Int]

    enum CodingKeys: String, CodingKey {
        case unlockedZoneIds
        case availablePlotsToPlace
        case plots
        case pens
        case buildings
        case decorations
        case terrainOverrides
        case naturalObstacles
        case expansionMaterials
    }

    public init(
        unlockedZoneIds: Set<String> = [],
        availablePlotsToPlace: Int = 0,
        plots: [UUID: FarmPlotState] = [:],
        pens: [UUID: AnimalPenState] = [:],
        buildings: [UUID: ProductionBuildingState] = [:],
        decorations: [UUID: PlacedDecorationState] = [:],
        terrainOverrides: [String: TerrainType] = [:],
        naturalObstacles: [UUID: NaturalObstacleState] = [:],
        expansionMaterials: [String: Int] = ["wood": 2, "stone": 2]
    ) {
        self.unlockedZoneIds = unlockedZoneIds
        self.availablePlotsToPlace = availablePlotsToPlace
        self.plots = plots
        self.pens = pens
        self.buildings = buildings
        self.decorations = decorations
        self.terrainOverrides = terrainOverrides
        self.naturalObstacles = naturalObstacles
        self.expansionMaterials = expansionMaterials
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.unlockedZoneIds = try c.decode(Set<String>.self, forKey: .unlockedZoneIds)
        self.availablePlotsToPlace = try c.decode(Int.self, forKey: .availablePlotsToPlace)
        self.plots = try c.decode([UUID: FarmPlotState].self, forKey: .plots)
        self.pens = try c.decode([UUID: AnimalPenState].self, forKey: .pens)
        self.buildings = try c.decode([UUID: ProductionBuildingState].self, forKey: .buildings)
        self.decorations = try c.decode([UUID: PlacedDecorationState].self, forKey: .decorations)
        self.terrainOverrides = try c.decodeIfPresent([String: TerrainType].self, forKey: .terrainOverrides) ?? [:]
        self.naturalObstacles = try c.decodeIfPresent([UUID: NaturalObstacleState].self, forKey: .naturalObstacles) ?? [:]
        self.expansionMaterials = try c.decodeIfPresent([String: Int].self, forKey: .expansionMaterials) ?? ["wood": 2, "stone": 2]
    }
}

public struct DailyMissionProgress: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let templateId: String
    public var progress: Int
    public var claimed: Bool

    public init(id: String, templateId: String, progress: Int = 0, claimed: Bool = false) {
        self.id = id
        self.templateId = templateId
        self.progress = progress
        self.claimed = claimed
    }
}

public struct QuestProgressState: Codable, Equatable, Hashable, Sendable {
    public var activeMainQuestId: String?
    public var activeMainQuestProgress: Int
    public var completedMainQuestIds: Set<String>
    public var dailyMissions: [DailyMissionProgress]
    public var dailyBonusClaimed: Bool
    public var lastDailyResetDayKey: String
    public var dailyRewardStreak: Int
    public var lastDailyRewardClaimDayKey: String?

    public init(
        activeMainQuestId: String?,
        activeMainQuestProgress: Int = 0,
        completedMainQuestIds: Set<String> = [],
        dailyMissions: [DailyMissionProgress] = [],
        dailyBonusClaimed: Bool = false,
        lastDailyResetDayKey: String,
        dailyRewardStreak: Int = 0,
        lastDailyRewardClaimDayKey: String? = nil
    ) {
        self.activeMainQuestId = activeMainQuestId
        self.activeMainQuestProgress = activeMainQuestProgress
        self.completedMainQuestIds = completedMainQuestIds
        self.dailyMissions = dailyMissions
        self.dailyBonusClaimed = dailyBonusClaimed
        self.lastDailyResetDayKey = lastDailyResetDayKey
        self.dailyRewardStreak = dailyRewardStreak
        self.lastDailyRewardClaimDayKey = lastDailyRewardClaimDayKey
    }
}

public struct VillageOrder: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public let villagerName: String
    public let requirements: [ItemStack]
    public let rewardCoins: Int
    public let rewardXP: Int
    public let isVIP: Bool
    public var cooldownUntil: Date?

    public init(
        id: UUID = UUID(),
        villagerName: String,
        requirements: [ItemStack],
        rewardCoins: Int,
        rewardXP: Int,
        isVIP: Bool = false,
        cooldownUntil: Date? = nil
    ) {
        self.id = id
        self.villagerName = villagerName
        self.requirements = requirements
        self.rewardCoins = rewardCoins
        self.rewardXP = rewardXP
        self.isVIP = isVIP
        self.cooldownUntil = cooldownUntil
    }
}

public struct OrderBoardState: Codable, Equatable, Hashable, Sendable {
    public var orders: [VillageOrder]
    public var totalDeliveredCount: Int

    public init(orders: [VillageOrder] = [], totalDeliveredCount: Int = 0) {
        self.orders = orders
        self.totalDeliveredCount = totalDeliveredCount
    }
}

public struct FarmTimestamps: Codable, Equatable, Hashable, Sendable {
    public let createdAt: Date
    public var lastSimulatedAt: Date
    public var lastSavedAt: Date

    public init(createdAt: Date, lastSimulatedAt: Date, lastSavedAt: Date) {
        self.createdAt = createdAt
        self.lastSimulatedAt = lastSimulatedAt
        self.lastSavedAt = lastSavedAt
    }
}

public struct MonetizationState: Codable, Equatable, Hashable, Sendable {
    public var redeemedTransactionIds: Set<String>
    public var ownedNonConsumableProductIds: Set<String>
    public var rewardedAdsWatchedToday: Int
    public var lastAdResetDayKey: String

    public init(
        redeemedTransactionIds: Set<String> = [],
        ownedNonConsumableProductIds: Set<String> = [],
        rewardedAdsWatchedToday: Int = 0,
        lastAdResetDayKey: String = ""
    ) {
        self.redeemedTransactionIds = redeemedTransactionIds
        self.ownedNonConsumableProductIds = ownedNonConsumableProductIds
        self.rewardedAdsWatchedToday = rewardedAdsWatchedToday
        self.lastAdResetDayKey = lastAdResetDayKey
    }
}

public struct FarmState: Codable, Equatable, Hashable, Sendable {
    public static let currentSchemaVersion: Int = 2

    public var schemaVersion: Int
    public var player: PlayerProfile
    public var storage: StorageState
    public var world: WorldState
    public var quests: QuestProgressState
    public var orders: OrderBoardState
    public var timestamps: FarmTimestamps
    public var monetization: MonetizationState
    public var pets: PetCompanionState

    enum CodingKeys: String, CodingKey {
        case schemaVersion
        case player
        case storage
        case world
        case quests
        case orders
        case timestamps
        case monetization
        case pets
    }

    public init(
        schemaVersion: Int = FarmState.currentSchemaVersion,
        player: PlayerProfile,
        storage: StorageState,
        world: WorldState,
        quests: QuestProgressState,
        orders: OrderBoardState,
        timestamps: FarmTimestamps,
        monetization: MonetizationState = MonetizationState(),
        pets: PetCompanionState = PetCompanionState()
    ) {
        self.schemaVersion = schemaVersion
        self.player = player
        self.storage = storage
        self.world = world
        self.quests = quests
        self.orders = orders
        self.timestamps = timestamps
        self.monetization = monetization
        self.pets = pets
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
        self.player = try container.decode(PlayerProfile.self, forKey: .player)
        self.storage = try container.decode(StorageState.self, forKey: .storage)
        self.world = try container.decode(WorldState.self, forKey: .world)
        self.quests = try container.decode(QuestProgressState.self, forKey: .quests)
        self.orders = try container.decode(OrderBoardState.self, forKey: .orders)
        self.timestamps = try container.decode(FarmTimestamps.self, forKey: .timestamps)
        self.monetization = try container.decodeIfPresent(MonetizationState.self, forKey: .monetization) ?? MonetizationState()
        self.pets = try container.decodeIfPresent(PetCompanionState.self, forKey: .pets) ?? PetCompanionState()
    }
}

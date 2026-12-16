import Foundation

private struct ItemsCatalogFile: Codable {
    let schemaVersion: Int
    let items: [ItemDefinition]
}

private struct CropsCatalogFile: Codable {
    let schemaVersion: Int
    let crops: [CropDefinition]
}

private struct AnimalsCatalogFile: Codable {
    let schemaVersion: Int
    let animals: [AnimalDefinition]
}

private struct ProductionCatalogFile: Codable {
    let schemaVersion: Int
    let buildings: [ProductionBuildingDefinition]
    let recipes: [RecipeDefinition]
}

private struct LevelsCatalogFile: Codable {
    let schemaVersion: Int
    let levels: [LevelDefinition]
}

private struct QuestsCatalogFile: Codable {
    let schemaVersion: Int
    let mainQuests: [MainQuestDefinition]
    let dailyMissionTemplates: [DailyMissionTemplate]
    let dailyCompletionBonus: DailyCompletionBonus
    let dailyRewards: [DailyRewardDefinition]
}

private struct PetsCatalogFile: Codable {
    let schemaVersion: Int
    let pets: [PetDefinition]
}

public struct GameCatalog: Sendable, Equatable {
    public let items: [ItemDefinition]
    public let crops: [CropDefinition]
    public let animals: [AnimalDefinition]
    public let buildings: [ProductionBuildingDefinition]
    public let recipes: [RecipeDefinition]
    public let levels: [LevelDefinition]
    public let mainQuests: [MainQuestDefinition]
    public let dailyMissionTemplates: [DailyMissionTemplate]
    public let dailyCompletionBonus: DailyCompletionBonus
    public let dailyRewards: [DailyRewardDefinition]
    public let pets: [PetDefinition]
    public let world: WorldConfig

    private let itemsById: [String: ItemDefinition]
    private let cropsById: [String: CropDefinition]
    private let animalsById: [String: AnimalDefinition]
    private let animalsByPenId: [String: AnimalDefinition]
    private let buildingsById: [String: ProductionBuildingDefinition]
    private let recipesById: [String: RecipeDefinition]
    private let recipesByBuildingId: [String: [RecipeDefinition]]
    private let levelsByNumber: [Int: LevelDefinition]
    private let zonesById: [String: LandZoneDefinition]
    private let decorationsById: [String: DecorationDefinition]
    private let mainQuestsById: [String: MainQuestDefinition]
    private let dailyTemplatesById: [String: DailyMissionTemplate]
    private let petsById: [String: PetDefinition]

    public init(
        items: [ItemDefinition],
        crops: [CropDefinition],
        animals: [AnimalDefinition],
        buildings: [ProductionBuildingDefinition],
        recipes: [RecipeDefinition],
        levels: [LevelDefinition],
        mainQuests: [MainQuestDefinition],
        dailyMissionTemplates: [DailyMissionTemplate],
        dailyCompletionBonus: DailyCompletionBonus,
        dailyRewards: [DailyRewardDefinition],
        pets: [PetDefinition] = [],
        world: WorldConfig
    ) throws {
        self.items = items
        self.crops = crops
        self.animals = animals
        self.buildings = buildings
        self.recipes = recipes
        self.levels = levels.sorted { $0.level < $1.level }
        self.mainQuests = mainQuests.sorted { $0.orderIndex < $1.orderIndex }
        self.dailyMissionTemplates = dailyMissionTemplates
        self.dailyCompletionBonus = dailyCompletionBonus
        self.dailyRewards = dailyRewards.sorted { $0.day < $1.day }
        self.pets = pets
        self.world = world

        self.itemsById = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.cropsById = Dictionary(crops.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.animalsById = Dictionary(animals.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.animalsByPenId = Dictionary(animals.map { ($0.penId, $0) }, uniquingKeysWith: { first, _ in first })
        self.buildingsById = Dictionary(buildings.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.recipesById = Dictionary(recipes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.recipesByBuildingId = Dictionary(grouping: recipes, by: { $0.buildingId })
        self.levelsByNumber = Dictionary(levels.map { ($0.level, $0) }, uniquingKeysWith: { first, _ in first })
        self.zonesById = Dictionary(world.landZones.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.decorationsById = Dictionary(world.decorations.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.mainQuestsById = Dictionary(mainQuests.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.dailyTemplatesById = Dictionary(dailyMissionTemplates.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.petsById = Dictionary(pets.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        try validateIntegrity()
    }

    public static func loadBundled() throws -> GameCatalog {
        try load(from: Bundle.module)
    }

    public static func load(from bundle: Bundle) throws -> GameCatalog {
        let itemsFile: ItemsCatalogFile = try decodeJSON(named: "items", from: bundle)
        let cropsFile: CropsCatalogFile = try decodeJSON(named: "crops", from: bundle)
        let animalsFile: AnimalsCatalogFile = try decodeJSON(named: "animals", from: bundle)
        let productionFile: ProductionCatalogFile = try decodeJSON(named: "production", from: bundle)
        let levelsFile: LevelsCatalogFile = try decodeJSON(named: "levels", from: bundle)
        let questsFile: QuestsCatalogFile = try decodeJSON(named: "quests", from: bundle)
        let petsFile: PetsCatalogFile = try decodeJSON(named: "pets", from: bundle)
        let worldFile: WorldConfig = try decodeJSON(named: "world", from: bundle)

        return try GameCatalog(
            items: itemsFile.items,
            crops: cropsFile.crops,
            animals: animalsFile.animals,
            buildings: productionFile.buildings,
            recipes: productionFile.recipes,
            levels: levelsFile.levels,
            mainQuests: questsFile.mainQuests,
            dailyMissionTemplates: questsFile.dailyMissionTemplates,
            dailyCompletionBonus: questsFile.dailyCompletionBonus,
            dailyRewards: questsFile.dailyRewards,
            pets: petsFile.pets,
            world: worldFile
        )
    }

    private static func decodeJSON<T: Decodable>(named name: String, from bundle: Bundle) throws -> T {
        guard let url = bundle.url(forResource: name, withExtension: "json") else {
            throw GameError.catalogLoadFailed("Missing resource \(name).json")
        }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw GameError.catalogLoadFailed("Failed to decode \(name).json: \(error.localizedDescription)")
        }
    }

    // MARK: - O(1) Lookups

    public func item(id: String) -> ItemDefinition? { itemsById[id] }
    public func crop(id: String) -> CropDefinition? { cropsById[id] }
    public func animal(id: String) -> AnimalDefinition? { animalsById[id] }
    public func animal(penId: String) -> AnimalDefinition? { animalsByPenId[penId] }
    public func building(id: String) -> ProductionBuildingDefinition? { buildingsById[id] }
    public func recipe(id: String) -> RecipeDefinition? { recipesById[id] }
    public func recipes(forBuilding buildingId: String) -> [RecipeDefinition] { recipesByBuildingId[buildingId] ?? [] }
    public func level(_ number: Int) -> LevelDefinition? { levelsByNumber[number] }
    public func landZone(id: String) -> LandZoneDefinition? { zonesById[id] }
    public func decoration(id: String) -> DecorationDefinition? { decorationsById[id] }
    public func mainQuest(id: String) -> MainQuestDefinition? { mainQuestsById[id] }
    public func dailyMissionTemplate(id: String) -> DailyMissionTemplate? { dailyTemplatesById[id] }
    public func pet(id: String) -> PetDefinition? { petsById[id] }

    public var maxLevel: Int { levels.last?.level ?? 30 }

    public func nextMainQuest(after completedIds: Set<String>) -> MainQuestDefinition? {
        mainQuests.first(where: { !completedIds.contains($0.id) })
    }

    // MARK: - Integrity Validation

    private func validateIntegrity() throws {
        // 1. Validate unique IDs & non-negative values on items
        guard itemsById.count == items.count else {
            throw GameError.catalogValidationFailed("Duplicate item IDs detected.")
        }
        for item in items {
            guard item.baseSellPrice >= 0, item.unlockLevel >= 1 else {
                throw GameError.catalogValidationFailed("Invalid price or unlock level on item \(item.id).")
            }
        }

        // 2. Validate crops reference valid items and yield positive profit
        guard cropsById.count == crops.count else {
            throw GameError.catalogValidationFailed("Duplicate crop IDs detected.")
        }
        for crop in crops {
            guard item(id: crop.seedItemId) != nil else {
                throw GameError.catalogValidationFailed("Crop \(crop.id) references missing seed \(crop.seedItemId).")
            }
            guard let harvestItem = item(id: crop.harvestItemId) else {
                throw GameError.catalogValidationFailed("Crop \(crop.id) references missing harvest item \(crop.harvestItemId).")
            }
            guard crop.seedCost > 0, crop.growDurationSeconds > 0, crop.harvestYield > 0 else {
                throw GameError.catalogValidationFailed("Crop \(crop.id) has non-positive parameters.")
            }
            let grossRevenue = harvestItem.baseSellPrice * crop.harvestYield
            guard grossRevenue > crop.seedCost else {
                throw GameError.catalogValidationFailed("Crop \(crop.id) does not yield positive profit.")
            }
        }

        // 3. Validate animals reference valid feed & product items
        guard animalsById.count == animals.count else {
            throw GameError.catalogValidationFailed("Duplicate animal IDs detected.")
        }
        for animal in animals {
            guard item(id: animal.feedItemId) != nil else {
                throw GameError.catalogValidationFailed("Animal \(animal.id) references missing feed \(animal.feedItemId).")
            }
            guard item(id: animal.productItemId) != nil else {
                throw GameError.catalogValidationFailed("Animal \(animal.id) references missing product \(animal.productItemId).")
            }
            guard animal.penBuildCost > 0, animal.animalCost > 0, animal.productionDurationSeconds > 0 else {
                throw GameError.catalogValidationFailed("Animal \(animal.id) has non-positive cost or duration.")
            }
            guard !animal.penTiers.isEmpty else {
                throw GameError.catalogValidationFailed("Animal \(animal.id) has no pen tiers.")
            }
        }

        // 4. Validate production buildings and recipes
        guard buildingsById.count == buildings.count else {
            throw GameError.catalogValidationFailed("Duplicate building IDs detected.")
        }
        for building in buildings {
            guard building.buildCost > 0, building.defaultQueueSlots >= 1, building.maxQueueSlots >= building.defaultQueueSlots else {
                throw GameError.catalogValidationFailed("Building \(building.id) has invalid configuration.")
            }
        }
        guard recipesById.count == recipes.count else {
            throw GameError.catalogValidationFailed("Duplicate recipe IDs detected.")
        }
        for recipe in recipes {
            guard building(id: recipe.buildingId) != nil else {
                throw GameError.catalogValidationFailed("Recipe \(recipe.id) references unknown building \(recipe.buildingId).")
            }
            guard !recipe.inputs.isEmpty, recipe.craftDurationSeconds > 0, recipe.output.quantity > 0 else {
                throw GameError.catalogValidationFailed("Recipe \(recipe.id) has invalid inputs, output, or duration.")
            }
            guard item(id: recipe.output.itemId) != nil else {
                throw GameError.catalogValidationFailed("Recipe \(recipe.id) references unknown output \(recipe.output.itemId).")
            }
            for input in recipe.inputs {
                guard input.quantity > 0, item(id: input.itemId) != nil else {
                    throw GameError.catalogValidationFailed("Recipe \(recipe.id) references invalid input \(input.itemId).")
                }
            }
        }

        // 5. Validate 30 contiguous levels
        guard levels.count >= 30 else {
            throw GameError.catalogValidationFailed("Expected at least 30 levels, got \(levels.count).")
        }
        for (idx, levelDef) in levels.enumerated() {
            let expectedLevel = idx + 1
            guard levelDef.level == expectedLevel else {
                throw GameError.catalogValidationFailed("Level sequence gap at level \(expectedLevel).")
            }
            if expectedLevel < levels.count {
                guard levelDef.xpRequiredForNext > 0 else {
                    throw GameError.catalogValidationFailed("Level \(expectedLevel) must have positive XP requirement.")
                }
            }
        }

        // 6. Validate quests & daily rewards
        for quest in mainQuests {
            guard quest.objective.targetCount > 0 else {
                throw GameError.catalogValidationFailed("Main quest \(quest.id) has non-positive target.")
            }
            for stack in quest.rewardItems {
                guard stack.quantity > 0, item(id: stack.itemId) != nil else {
                    throw GameError.catalogValidationFailed("Main quest \(quest.id) references invalid reward item \(stack.itemId).")
                }
            }
        }
        guard dailyRewards.count == 7 else {
            throw GameError.catalogValidationFailed("Expected 7 daily rewards, got \(dailyRewards.count).")
        }

        // 7. Validate world bounds, starter plots & non-overlapping zones
        let mapBounds = GridRect(x: 0, y: 0, width: world.gridWidth, height: world.gridHeight)
        for coord in world.startingPlots {
            guard world.startingUnlockedRect.contains(coord) else {
                throw GameError.catalogValidationFailed("Starting plot \(coord) lies outside starting unlocked rect.")
            }
            guard !world.farmhouseRect.contains(coord), !world.orderBoardRect.contains(coord) else {
                throw GameError.catalogValidationFailed("Starting plot \(coord) overlaps a fixed village landmark.")
            }
        }
        for stack in world.startingItems {
            guard stack.quantity > 0, item(id: stack.itemId) != nil else {
                throw GameError.catalogValidationFailed("Starting item \(stack.itemId) does not exist.")
            }
        }
        var checkedRects: [GridRect] = [world.startingUnlockedRect]
        for zone in world.landZones {
            for coord in zone.rect.allCoords {
                guard mapBounds.contains(coord) else {
                    throw GameError.catalogValidationFailed("Zone \(zone.id) exceeds world bounds.")
                }
            }
            for existing in checkedRects where existing.intersects(zone.rect) {
                throw GameError.catalogValidationFailed("Zone \(zone.id) overlaps another land region.")
            }
            checkedRects.append(zone.rect)
        }
    }
}

#if DEBUG
import Foundation

public enum TesterCropForceStage: String, CaseIterable, Sendable {
    case empty
    case seed
    case growingMid
    case readyToHarvest
}

/// Strictly `#if DEBUG` developer & tester control engine.
/// Never compiled into Release builds and designed to operate on an isolated sandbox `FarmState`.
public enum TesterEngine {
    // MARK: - Level Control

    public static func addLevels(_ delta: Int, to state: inout FarmState, catalog: GameCatalog) {
        let target = min(catalog.maxLevel, max(1, state.player.level + delta))
        setLevel(target, to: &state, catalog: catalog)
    }

    public static func setLevel(_ targetLevel: Int, to state: inout FarmState, catalog: GameCatalog) {
        let clamped = min(catalog.maxLevel, max(1, targetLevel))
        guard clamped > state.player.level else {
            state.player.level = clamped
            state.player.xp = 0
            return
        }
        while state.player.level < clamped {
            let nextLevel = state.player.level + 1
            state.player.level = nextLevel
            if let def = catalog.level(nextLevel) {
                state.player.coins += def.rewardCoins
                state.player.gems += def.rewardGems
                state.world.availablePlotsToPlace += def.additionalPlots
                for perk in def.perks {
                    state.player.unlockedPerks.insert(perk)
                }
            }
        }
        state.player.xp = 0
    }

    public static func unlockAllLevels(state: inout FarmState, catalog: GameCatalog) {
        setLevel(catalog.maxLevel, to: &state, catalog: catalog)
    }

    public static func unlockAllBuildings(state: inout FarmState, catalog: GameCatalog) {
        let maxReq = catalog.buildings.map(\.unlockLevel).max() ?? catalog.maxLevel
        if state.player.level < maxReq {
            setLevel(maxReq, to: &state, catalog: catalog)
        }
        let origins: [GridCoord] = [
            GridCoord(x: 14, y: 16), GridCoord(x: 17, y: 16), GridCoord(x: 14, y: 19),
            GridCoord(x: 17, y: 19), GridCoord(x: 20, y: 16)
        ]
        for (idx, def) in catalog.buildings.enumerated() where idx < origins.count {
            let exists = state.world.buildings.values.contains { $0.buildingId == def.id }
            if !exists {
                let building = ProductionBuildingState(
                    id: UUID(),
                    buildingId: def.id,
                    origin: origins[idx],
                    queue: [],
                    completedOutputs: []
                )
                state.world.buildings[building.id] = building
            }
        }
    }

    public static func unlockAllCrops(state: inout FarmState, catalog: GameCatalog) {
        let maxReq = catalog.crops.map(\.unlockLevel).max() ?? catalog.maxLevel
        if state.player.level < maxReq {
            setLevel(maxReq, to: &state, catalog: catalog)
        }
        addAllSeeds(quantity: 20, to: &state, catalog: catalog)
    }

    public static func unlockAllAnimals(state: inout FarmState, catalog: GameCatalog) {
        let maxReq = catalog.animals.map(\.unlockLevel).max() ?? catalog.maxLevel
        if state.player.level < maxReq {
            setLevel(maxReq, to: &state, catalog: catalog)
        }
        spawnAllAnimals(state: &state, catalog: catalog)
    }

    public static func unlockAllContent(state: inout FarmState, catalog: GameCatalog) {
        setLevel(catalog.maxLevel, to: &state, catalog: catalog)
        unlockAllLand(state: &state, catalog: catalog)
        unlockAllBuildings(state: &state, catalog: catalog)
        unlockAllPets(state: &state, catalog: catalog)
        addAllSeeds(quantity: 25, to: &state, catalog: catalog)
        addAllMaterials(quantity: 25, to: &state, catalog: catalog)
    }

    // MARK: - Economy Control

    public static func addCoins(_ amount: Int, to state: inout FarmState) {
        state.player.coins = max(0, state.player.coins + amount)
    }

    public static func addGems(_ amount: Int, to state: inout FarmState) {
        state.player.gems = max(0, state.player.gems + amount)
    }

    public static func addAllSeeds(quantity: Int = 20, to state: inout FarmState, catalog: GameCatalog) {
        for crop in catalog.crops {
            state.storage.items[crop.seedItemId, default: 0] += quantity
        }
    }

    public static func addAllMaterials(quantity: Int = 15, to state: inout FarmState, catalog: GameCatalog) {
        state.world.expansionMaterials["wood", default: 0] += quantity
        state.world.expansionMaterials["stone", default: 0] += quantity
        for item in catalog.items where item.category == .crop || item.category == .feed {
            state.storage.items[item.id, default: 0] += quantity
        }
    }

    public static func addAllProducts(quantity: Int = 10, to state: inout FarmState, catalog: GameCatalog) {
        for item in catalog.items where item.category == .animalProduct || item.category == .processedGood {
            state.storage.items[item.id, default: 0] += quantity
        }
    }

    public static func fillInventory(state: inout FarmState, catalog: GameCatalog) {
        state.storage.siloCapacity = max(state.storage.siloCapacity, 500)
        state.storage.barnCapacity = max(state.storage.barnCapacity, 500)
        addAllSeeds(quantity: 30, to: &state, catalog: catalog)
        addAllMaterials(quantity: 15, to: &state, catalog: catalog)
        addAllProducts(quantity: 10, to: &state, catalog: catalog)
        for deco in catalog.world.decorations {
            state.storage.storedDecorations[deco.id, default: 0] += 5
        }
    }

    // MARK: - Time & Timer Control

    public static func instantCropGrowth(state: inout FarmState) {
        for (id, var plot) in state.world.plots {
            if let cropId = plot.stage.cropId {
                plot.stage = .readyToHarvest(cropId: cropId)
                state.world.plots[id] = plot
            }
        }
    }

    public static func instantProduction(state: inout FarmState, catalog: GameCatalog) {
        for (id, var building) in state.world.buildings {
            while !building.queue.isEmpty {
                let job = building.queue.removeFirst()
                if let recipe = catalog.recipe(id: job.recipeId) {
                    building.completedOutputs.append(recipe.output)
                }
            }
            state.world.buildings[id] = building
        }
    }

    public static func completeAllTimers(state: inout FarmState, catalog: GameCatalog) {
        instantCropGrowth(state: &state)
        instantProduction(state: &state, catalog: catalog)
        for (penId, var pen) in state.world.pens {
            for idx in pen.animals.indices where pen.animals[idx].status != .hungry {
                pen.animals[idx].status = .readyToCollect
            }
            state.world.pens[penId] = pen
        }
        for idx in state.orders.orders.indices {
            state.orders.orders[idx].cooldownUntil = nil
        }
    }

    // MARK: - World Control

    public static func unlockAllLand(state: inout FarmState, catalog: GameCatalog) {
        for zone in catalog.world.landZones {
            state.world.unlockedZoneIds.insert(zone.id)
        }
        clearAllObstacles(state: &state)
    }

    public static func clearAllObstacles(state: inout FarmState) {
        for obs in state.world.naturalObstacles.values {
            state.world.terrainOverrides[obs.coord.terrainStorageKey] = .dirt
        }
        state.world.naturalObstacles.removeAll()
    }

    public static func fillTerrainWithTilledPlots(maxToAdd: Int = 12, state: inout FarmState, catalog: GameCatalog) {
        var added = 0
        for coord in catalog.world.startingUnlockedRect.allCoords {
            guard added < maxToAdd else { break }
            let rect = GridRect(origin: coord, size: GridSize(width: 1, height: 1))
            let terrain = WorldLayoutQueries.terrainType(at: coord, in: state, catalog: catalog)
            if terrain.isTillable,
               case .success = WorldLayoutQueries.validatePlacement(rect: rect, in: state, catalog: catalog) {
                let plot = FarmPlotState(id: UUID(), coord: coord, stage: .emptySoil)
                state.world.plots[plot.id] = plot
                state.world.terrainOverrides[coord.terrainStorageKey] = .tilledSoil
                added += 1
            }
        }
    }

    public static func resetLand(state: inout FarmState, catalog: GameCatalog, now: Date) {
        let fresh = InitialFarmStateFactory.makeInitialState(
            catalog: catalog,
            now: now,
            language: state.player.language,
            farmName: state.player.farmName
        )
        state.world = fresh.world
    }

    // MARK: - Gameplay Control

    public static func spawnAllAnimals(state: inout FarmState, catalog: GameCatalog) {
        unlockAllLand(state: &state, catalog: catalog)
        let origins: [GridCoord] = [
            GridCoord(x: 18, y: 12), GridCoord(x: 23, y: 11), GridCoord(x: 23, y: 16),
            GridCoord(x: 11, y: 23), GridCoord(x: 16, y: 23), GridCoord(x: 3, y: 12)
        ]
        for (idx, animal) in catalog.animals.enumerated() where idx < origins.count {
            let existingPen = state.world.pens.values.first { $0.animalId == animal.id }
            let penId: UUID
            if let existing = existingPen {
                penId = existing.id
            } else {
                let pen = AnimalPenState(id: UUID(), animalId: animal.id, origin: origins[idx], tier: 2, animals: [])
                state.world.pens[pen.id] = pen
                penId = pen.id
            }
            if var pen = state.world.pens[penId] {
                while pen.animals.count < 3 {
                    pen.animals.append(AnimalInstanceState(id: UUID(), status: .hungry))
                }
                state.world.pens[penId] = pen
            }
        }
    }

    public static func unlockAllPets(state: inout FarmState, catalog: GameCatalog) {
        for pet in catalog.pets {
            state.pets.ownedPetIds.insert(pet.id)
            state.pets.affectionByPetId[pet.id] = max(3, state.pets.affection(for: pet.id))
        }
        if state.pets.activePetId == nil {
            state.pets.activePetId = catalog.pets.first?.id
        }
    }

    public static func forceAllCrops(to stage: TesterCropForceStage, now: Date, state: inout FarmState, catalog: GameCatalog) {
        for (id, var plot) in state.world.plots {
            let cropId = plot.stage.cropId ?? "rice"
            switch stage {
            case .empty:
                plot.stage = .emptySoil
            case .seed:
                plot.stage = .planted(cropId: cropId, plantedAt: now)
            case .growingMid:
                let dur = Double(catalog.crop(id: cropId)?.growDurationSeconds ?? 60)
                let halfAgo = now.addingTimeInterval(-dur * 0.55)
                plot.stage = .growing(cropId: cropId, plantedAt: halfAgo, wateredAt: halfAgo)
            case .readyToHarvest:
                plot.stage = .readyToHarvest(cropId: cropId)
            }
            state.world.plots[id] = plot
        }
    }

    public static func completeCurrentQuest(state: inout FarmState, catalog: GameCatalog) {
        guard let activeId = state.quests.activeMainQuestId,
              let quest = catalog.mainQuest(id: activeId) else { return }
        state.quests.activeMainQuestProgress = quest.objective.targetCount
    }

    public static func resetDailyMissions(state: inout FarmState, catalog: GameCatalog, now: Date) {
        state.quests.lastDailyResetDayKey = "force_reset"
        QuestEngine.refreshDailyIfNeeded(state: &state, catalog: catalog, now: now)
        state.quests.lastDailyRewardClaimDayKey = nil
    }

    public static func triggerBonusRewards(state: inout FarmState, catalog: GameCatalog) {
        state.player.coins += 2_500
        state.player.gems += 25
        _ = EconomyLedger.grantXP(150, state: &state, catalog: catalog)
        state.storage.items["seed_strawberry", default: 0] += 5
        state.storage.items["seed_pumpkin", default: 0] += 5
    }

    public static func exportDebugSummary(state: FarmState, catalog: GameCatalog, now: Date) -> String {
        let totalAnimals = state.world.pens.values.reduce(0) { $0 + $1.animals.count }
        return """
        === Happy Farm Debug Report ===
        Timestamp: \(ISO8601DateFormatter().string(from: now))
        Schema: v\(state.schemaVersion) | Level: \(state.player.level) (XP: \(state.player.xp))
        Wallet: \(state.player.coins) Coins | \(state.player.gems) Gems
        World: \(state.world.plots.count) plots (+\(state.world.availablePlotsToPlace) hoe quota), \(state.world.pens.count) pens (\(totalAnimals) animals), \(state.world.buildings.count) factories, \(state.world.decorations.count) decor, \(state.world.naturalObstacles.count) obstacles
        Unlocked Zones: \(state.world.unlockedZoneIds.count)/\(catalog.world.landZones.count)
        Active Pet: \(state.pets.activePetId ?? "none") (Owned: \(state.pets.ownedPetIds.count)/\(catalog.pets.count))
        Active Main Quest: \(state.quests.activeMainQuestId ?? "completed") (\(state.quests.activeMainQuestProgress))
        """
    }
}
#endif

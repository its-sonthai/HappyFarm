import Foundation

public struct ProductionJobSnapshot: Equatable, Sendable {
    public let jobId: UUID
    public let recipeId: String
    public let progress: Double
    public let remainingSeconds: TimeInterval
    public let isPausedForFullTray: Bool

    public init(
        jobId: UUID,
        recipeId: String,
        progress: Double,
        remainingSeconds: TimeInterval,
        isPausedForFullTray: Bool
    ) {
        self.jobId = jobId
        self.recipeId = recipeId
        self.progress = progress
        self.remainingSeconds = remainingSeconds
        self.isPausedForFullTray = isPausedForFullTray
    }
}

public enum ProductionEngine {
    public static func effectiveCraftDuration(
        for recipe: RecipeDefinition,
        building: ProductionBuildingState,
        catalog: GameCatalog
    ) -> Int {
        let speedMultiplier = catalog.building(id: building.buildingId)?
            .tierSpec(for: building.upgradeLevel)?.speedMultiplier ?? 1.0
        let raw = Double(recipe.craftDurationSeconds) * speedMultiplier
        return max(10, Int(raw.rounded()))
    }

    public static func effectiveMaxQueueSlots(
        for building: ProductionBuildingState,
        perks: Set<PerkID>
    ) -> Int {
        building.unlockedQueueSlots + (perks.contains(.masterArtisan) ? 1 : 0)
    }

    public static func activeJobSnapshot(
        for building: ProductionBuildingState,
        catalog: GameCatalog,
        at now: Date
    ) -> ProductionJobSnapshot? {
        guard let front = building.queue.first else { return nil }
        let maxTray = catalog.building(id: building.buildingId)?.maxOutputTray ?? 6
        let trayFull = building.completedOutputs.count >= maxTray
        let duration = Double(max(1, front.effectiveDurationSeconds))

        guard let startedAt = front.startedAt else {
            return ProductionJobSnapshot(
                jobId: front.id,
                recipeId: front.recipeId,
                progress: 0,
                remainingSeconds: duration,
                isPausedForFullTray: trayFull
            )
        }

        let elapsed = max(0, now.timeIntervalSince(startedAt))
        let progress = min(1.0, elapsed / duration)
        let remaining = max(0, duration - elapsed)
        return ProductionJobSnapshot(
            jobId: front.id,
            recipeId: front.recipeId,
            progress: progress,
            remainingSeconds: remaining,
            isPausedForFullTray: false
        )
    }

    /// Deterministically advances sequential factory queues, accurately handling multi-hour offline intervals.
    public static func advanceProduction(
        state: inout FarmState,
        catalog: GameCatalog,
        now: Date
    ) {
        for (instanceId, building) in state.world.buildings {
            guard let buildingDef = catalog.building(id: building.buildingId) else { continue }
            var updated = building
            var changed = false

            while !updated.queue.isEmpty && updated.completedOutputs.count < buildingDef.maxOutputTray {
                var front = updated.queue[0]
                guard let recipe = catalog.recipe(id: front.recipeId) else {
                    updated.queue.removeFirst()
                    changed = true
                    continue
                }

                let startTime: Date
                if let existingStart = front.startedAt {
                    startTime = existingStart
                } else {
                    startTime = now
                    front.startedAt = startTime
                    updated.queue[0] = front
                    changed = true
                }

                let finishTime = startTime.addingTimeInterval(Double(front.effectiveDurationSeconds))
                if finishTime <= now {
                    updated.queue.removeFirst()
                    updated.completedOutputs.append(recipe.output)
                    changed = true

                    if !updated.queue.isEmpty && updated.completedOutputs.count < buildingDef.maxOutputTray {
                        if updated.queue[0].startedAt == nil {
                            updated.queue[0].startedAt = finishTime
                        }
                    }
                } else {
                    break
                }
            }

            if changed {
                state.world.buildings[instanceId] = updated
            }
        }
    }

    public static func buildBuilding(
        buildingId: String,
        origin: GridCoord,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard let buildingDef = catalog.building(id: buildingId) else {
            return .failure(.buildingNotFound(buildingId))
        }
        guard state.player.level >= buildingDef.unlockLevel else {
            return .failure(.itemLocked(requiredLevel: buildingDef.unlockLevel))
        }
        if state.world.buildings.values.contains(where: { $0.buildingId == buildingId }) {
            return .failure(.alreadyBuilt(buildingId))
        }

        let rect = GridRect(origin: origin, size: buildingDef.footprint)
        if case .failure(let error) = WorldLayoutQueries.validatePlacement(rect: rect, in: state, catalog: catalog) {
            return .failure(error)
        }
        if case .failure(let error) = EconomyLedger.spendCoins(buildingDef.buildCost, state: &state) {
            return .failure(error)
        }

        let instance = ProductionBuildingState(
            id: UUID(),
            buildingId: buildingId,
            origin: origin,
            upgradeLevel: 1,
            unlockedQueueSlots: buildingDef.defaultQueueSlots,
            queue: [],
            completedOutputs: []
        )
        state.world.buildings[instance.id] = instance
        return .success([.productionBuildingBuilt(instanceId: instance.id, buildingId: buildingId)])
    }

    public static func enqueueRecipe(
        buildingInstanceId: UUID,
        recipeId: String,
        now: Date,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        advanceProduction(state: &state, catalog: catalog, now: now)

        guard var building = state.world.buildings[buildingInstanceId] else {
            return .failure(.entityNotFound(buildingInstanceId))
        }
        guard let buildingDef = catalog.building(id: building.buildingId) else {
            return .failure(.buildingNotFound(building.buildingId))
        }
        guard let recipe = catalog.recipe(id: recipeId), recipe.buildingId == building.buildingId else {
            return .failure(.recipeNotFound(recipeId))
        }
        guard state.player.level >= recipe.unlockLevel else {
            return .failure(.itemLocked(requiredLevel: recipe.unlockLevel))
        }

        let maxSlots = effectiveMaxQueueSlots(for: building, perks: state.player.unlockedPerks)
        guard building.queue.count < maxSlots else {
            return .failure(.queueFull(maxSlots: maxSlots))
        }

        // Validate ALL ingredients exist before deducting any
        for input in recipe.inputs {
            let available = state.storage.quantity(of: input.itemId)
            guard available >= input.quantity else {
                return .failure(.insufficientItems(itemId: input.itemId, required: input.quantity, available: available))
            }
        }

        for input in recipe.inputs {
            _ = EconomyLedger.removeItem(input.itemId, quantity: input.quantity, state: &state)
        }

        let duration = effectiveCraftDuration(for: recipe, building: building, catalog: catalog)
        let shouldStartImmediately = building.queue.isEmpty && building.completedOutputs.count < buildingDef.maxOutputTray
        let job = ProductionJob(
            id: UUID(),
            recipeId: recipeId,
            startedAt: shouldStartImmediately ? now : nil,
            effectiveDurationSeconds: duration
        )
        building.queue.append(job)
        state.world.buildings[buildingInstanceId] = building

        return .success([.recipeEnqueued(instanceId: buildingInstanceId, recipeId: recipeId)])
    }

    public static func collectOutput(
        buildingInstanceId: UUID,
        now: Date,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        advanceProduction(state: &state, catalog: catalog, now: now)

        guard var building = state.world.buildings[buildingInstanceId] else {
            return .failure(.entityNotFound(buildingInstanceId))
        }
        guard let outputStack = building.completedOutputs.first else {
            return .failure(.nothingToCollect)
        }

        // Deposit into Silo/Barn BEFORE removing from completedOutputs
        if case .failure(let error) = EconomyLedger.addItem(
            outputStack.itemId,
            quantity: outputStack.quantity,
            state: &state,
            catalog: catalog
        ) {
            return .failure(error)
        }

        building.completedOutputs.removeFirst()
        state.world.buildings[buildingInstanceId] = building

        // Resume next queued job if the tray was previously blocking it
        advanceProduction(state: &state, catalog: catalog, now: now)

        let craftXP = catalog.recipes(forBuilding: building.buildingId)
            .first(where: { $0.output.itemId == outputStack.itemId })?.craftXP ?? 10

        var events: [GameEvent] = [
            .productionCollected(
                instanceId: buildingInstanceId,
                buildingId: building.buildingId,
                itemId: outputStack.itemId,
                quantity: outputStack.quantity,
                xpGained: craftXP
            )
        ]
        events.append(contentsOf: EconomyLedger.grantXP(craftXP, state: &state, catalog: catalog))
        return .success(events)
    }

    public static func speedUpActiveJob(
        buildingInstanceId: UUID,
        now: Date,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        advanceProduction(state: &state, catalog: catalog, now: now)

        guard var building = state.world.buildings[buildingInstanceId] else {
            return .failure(.entityNotFound(buildingInstanceId))
        }
        guard let buildingDef = catalog.building(id: building.buildingId) else {
            return .failure(.buildingNotFound(building.buildingId))
        }
        guard building.completedOutputs.count < buildingDef.maxOutputTray else {
            return .failure(.outputTrayFull(maxTray: buildingDef.maxOutputTray))
        }
        guard let snapshot = activeJobSnapshot(for: building, catalog: catalog, at: now),
              !snapshot.isPausedForFullTray,
              let recipe = catalog.recipe(id: snapshot.recipeId) else {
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

        building.queue.removeFirst()
        building.completedOutputs.append(recipe.output)
        if !building.queue.isEmpty && building.completedOutputs.count < buildingDef.maxOutputTray {
            building.queue[0].startedAt = now
        }
        state.world.buildings[buildingInstanceId] = building
        return .success([])
    }

    public static func unlockQueueSlot(
        buildingInstanceId: UUID,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard var building = state.world.buildings[buildingInstanceId] else {
            return .failure(.entityNotFound(buildingInstanceId))
        }
        guard let buildingDef = catalog.building(id: building.buildingId) else {
            return .failure(.buildingNotFound(building.buildingId))
        }
        guard building.unlockedQueueSlots < buildingDef.maxQueueSlots else {
            return .failure(.maxUpgradeReached)
        }

        let costIndex = building.unlockedQueueSlots - buildingDef.defaultQueueSlots
        guard costIndex >= 0, costIndex < buildingDef.slotGemCosts.count else {
            return .failure(.maxUpgradeReached)
        }
        let gemCost = buildingDef.slotGemCosts[costIndex]
        if case .failure(let error) = EconomyLedger.spendGems(gemCost, state: &state) {
            return .failure(error)
        }

        building.unlockedQueueSlots += 1
        state.world.buildings[buildingInstanceId] = building
        return .success([])
    }

    public static func upgradeBuilding(
        buildingInstanceId: UUID,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard var building = state.world.buildings[buildingInstanceId] else {
            return .failure(.entityNotFound(buildingInstanceId))
        }
        guard let buildingDef = catalog.building(id: building.buildingId) else {
            return .failure(.buildingNotFound(building.buildingId))
        }
        let nextLevel = building.upgradeLevel + 1
        guard let nextTier = buildingDef.tierSpec(for: nextLevel) else {
            return .failure(.maxUpgradeReached)
        }
        guard state.player.level >= nextTier.requiredLevel else {
            return .failure(.itemLocked(requiredLevel: nextTier.requiredLevel))
        }
        if case .failure(let error) = EconomyLedger.spendCoins(nextTier.upgradeCostCoins, state: &state) {
            return .failure(error)
        }

        building.upgradeLevel = nextLevel
        state.world.buildings[buildingInstanceId] = building
        return .success([])
    }
}

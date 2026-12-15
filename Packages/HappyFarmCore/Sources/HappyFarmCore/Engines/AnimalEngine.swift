import Foundation

public struct AnimalProductionSnapshot: Equatable, Sendable {
    public let animalInstanceId: UUID
    public let progress: Double
    public let remainingSeconds: TimeInterval
    public let isReady: Bool

    public init(animalInstanceId: UUID, progress: Double, remainingSeconds: TimeInterval, isReady: Bool) {
        self.animalInstanceId = animalInstanceId
        self.progress = progress
        self.remainingSeconds = remainingSeconds
        self.isReady = isReady
    }
}

public enum AnimalEngine {
    public static func effectiveProductionDuration(
        for animal: AnimalDefinition,
        penTier: Int,
        perks: Set<PerkID>
    ) -> Int {
        let tierMultiplier = animal.tierSpec(for: penTier)?.speedMultiplier ?? 1.0
        let perkMultiplier = perks.contains(.masterRancher) ? 0.90 : 1.0
        let raw = Double(animal.productionDurationSeconds) * tierMultiplier * perkMultiplier
        return max(10, Int(raw.rounded()))
    }

    public static func snapshot(
        for instance: AnimalInstanceState,
        pen: AnimalPenState,
        catalog: GameCatalog,
        perks: Set<PerkID>,
        at now: Date
    ) -> AnimalProductionSnapshot? {
        guard let animalDef = catalog.animal(id: pen.animalId) else { return nil }
        let duration = Double(effectiveProductionDuration(for: animalDef, penTier: pen.tier, perks: perks))

        switch instance.status {
        case .hungry:
            return AnimalProductionSnapshot(
                animalInstanceId: instance.id,
                progress: 0,
                remainingSeconds: duration,
                isReady: false
            )
        case .producing(let startedAt):
            let elapsed = max(0, now.timeIntervalSince(startedAt))
            let progress = min(1.0, elapsed / duration)
            let remaining = max(0, duration - elapsed)
            return AnimalProductionSnapshot(
                animalInstanceId: instance.id,
                progress: progress,
                remainingSeconds: remaining,
                isReady: remaining <= 0
            )
        case .readyToCollect:
            return AnimalProductionSnapshot(
                animalInstanceId: instance.id,
                progress: 1.0,
                remainingSeconds: 0,
                isReady: true
            )
        }
    }

    public static func advanceAnimals(
        state: inout FarmState,
        catalog: GameCatalog,
        now: Date
    ) {
        let perks = state.player.unlockedPerks
        for (penId, pen) in state.world.pens {
            guard let animalDef = catalog.animal(id: pen.animalId) else { continue }
            let duration = Double(effectiveProductionDuration(for: animalDef, penTier: pen.tier, perks: perks))
            var updatedPen = pen
            var changed = false

            for idx in updatedPen.animals.indices {
                if case .producing(let startedAt) = updatedPen.animals[idx].status {
                    let elapsed = max(0, now.timeIntervalSince(startedAt))
                    if elapsed >= duration {
                        updatedPen.animals[idx].status = .readyToCollect
                        changed = true
                    }
                }
            }

            if changed {
                state.world.pens[penId] = updatedPen
            }
        }
    }

    public static func buildPen(
        animalId: String,
        origin: GridCoord,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard let animalDef = catalog.animal(id: animalId) else {
            return .failure(.animalNotFound(animalId))
        }
        guard state.player.level >= animalDef.unlockLevel else {
            return .failure(.itemLocked(requiredLevel: animalDef.unlockLevel))
        }
        if state.world.pens.values.contains(where: { $0.animalId == animalId }) {
            return .failure(.alreadyBuilt(animalDef.penId))
        }

        let rect = GridRect(origin: origin, size: animalDef.penFootprint)
        if case .failure(let error) = WorldLayoutQueries.validatePlacement(rect: rect, in: state, catalog: catalog) {
            return .failure(error)
        }
        if case .failure(let error) = EconomyLedger.spendCoins(animalDef.penBuildCost, state: &state) {
            return .failure(error)
        }

        let pen = AnimalPenState(id: UUID(), animalId: animalId, origin: origin, tier: 1, animals: [])
        state.world.pens[pen.id] = pen
        return .success([.penBuilt(penId: pen.id, animalId: animalId)])
    }

    public static func buyAnimal(
        penId: UUID,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard var pen = state.world.pens[penId] else {
            return .failure(.entityNotFound(penId))
        }
        guard let animalDef = catalog.animal(id: pen.animalId) else {
            return .failure(.animalNotFound(pen.animalId))
        }
        let capacity = animalDef.tierSpec(for: pen.tier)?.capacity ?? 3
        guard pen.animals.count < capacity else {
            return .failure(.penFull(capacity: capacity))
        }
        if case .failure(let error) = EconomyLedger.spendCoins(animalDef.animalCost, state: &state) {
            return .failure(error)
        }

        pen.animals.append(AnimalInstanceState(id: UUID(), status: .hungry))
        state.world.pens[penId] = pen
        return .success([.animalPurchased(penId: penId, animalId: animalDef.id)])
    }

    public static func feedAnimal(
        penId: UUID,
        animalInstanceId: UUID,
        now: Date,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        advanceAnimals(state: &state, catalog: catalog, now: now)

        guard var pen = state.world.pens[penId] else {
            return .failure(.entityNotFound(penId))
        }
        guard let animalDef = catalog.animal(id: pen.animalId) else {
            return .failure(.animalNotFound(pen.animalId))
        }
        guard let index = pen.animals.firstIndex(where: { $0.id == animalInstanceId }) else {
            return .failure(.entityNotFound(animalInstanceId))
        }
        guard pen.animals[index].status == .hungry else {
            return .failure(.animalNotHungry)
        }

        if case .failure(let error) = EconomyLedger.removeItem(animalDef.feedItemId, quantity: 1, state: &state) {
            return .failure(error)
        }

        pen.animals[index].status = .producing(startedAt: now)
        state.world.pens[penId] = pen
        return .success([.animalFed(penId: penId, animalId: animalDef.id, count: 1)])
    }

    public static func feedAllHungryAnimals(
        penId: UUID,
        now: Date,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        advanceAnimals(state: &state, catalog: catalog, now: now)

        guard var pen = state.world.pens[penId] else {
            return .failure(.entityNotFound(penId))
        }
        guard let animalDef = catalog.animal(id: pen.animalId) else {
            return .failure(.animalNotFound(pen.animalId))
        }

        let hungryIndices = pen.animals.indices.filter { pen.animals[$0].status == .hungry }
        guard !hungryIndices.isEmpty else {
            return .failure(.animalNotHungry)
        }

        let availableFeed = state.storage.quantity(of: animalDef.feedItemId)
        guard availableFeed > 0 else {
            return .failure(.insufficientItems(itemId: animalDef.feedItemId, required: 1, available: 0))
        }

        let feedCount = min(hungryIndices.count, availableFeed)
        if case .failure(let error) = EconomyLedger.removeItem(animalDef.feedItemId, quantity: feedCount, state: &state) {
            return .failure(error)
        }

        for idx in hungryIndices.prefix(feedCount) {
            pen.animals[idx].status = .producing(startedAt: now)
        }
        state.world.pens[penId] = pen
        return .success([.animalFed(penId: penId, animalId: animalDef.id, count: feedCount)])
    }

    public static func collectProduct(
        penId: UUID,
        animalInstanceId: UUID,
        now: Date,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        advanceAnimals(state: &state, catalog: catalog, now: now)

        guard var pen = state.world.pens[penId] else {
            return .failure(.entityNotFound(penId))
        }
        guard let animalDef = catalog.animal(id: pen.animalId) else {
            return .failure(.animalNotFound(pen.animalId))
        }
        guard let index = pen.animals.firstIndex(where: { $0.id == animalInstanceId }) else {
            return .failure(.entityNotFound(animalInstanceId))
        }
        guard pen.animals[index].status == .readyToCollect else {
            return .failure(.animalNotReady)
        }

        // Deposit into Barn BEFORE resetting status so full storage never loses product
        if case .failure(let error) = EconomyLedger.addItem(
            animalDef.productItemId,
            quantity: 1,
            state: &state,
            catalog: catalog
        ) {
            return .failure(error)
        }

        pen.animals[index].status = .hungry
        state.world.pens[penId] = pen

        var events: [GameEvent] = [
            .animalProductCollected(
                penId: penId,
                itemId: animalDef.productItemId,
                quantity: 1,
                xpGained: animalDef.collectXP
            )
        ]
        events.append(contentsOf: EconomyLedger.grantXP(animalDef.collectXP, state: &state, catalog: catalog))
        return .success(events)
    }

    public static func collectAllReadyProducts(
        penId: UUID,
        now: Date,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        advanceAnimals(state: &state, catalog: catalog, now: now)

        guard var pen = state.world.pens[penId] else {
            return .failure(.entityNotFound(penId))
        }
        guard let animalDef = catalog.animal(id: pen.animalId) else {
            return .failure(.animalNotFound(pen.animalId))
        }

        let readyIndices = pen.animals.indices.filter { pen.animals[$0].status == .readyToCollect }
        guard !readyIndices.isEmpty else {
            return .failure(.animalNotReady)
        }

        let usedBarn = state.storage.usedCapacity(for: .barn, catalog: catalog)
        let availableSpace = max(0, state.storage.barnCapacity - usedBarn)
        guard availableSpace > 0 else {
            return .failure(.storageFull(bucket: .barn, needed: 1, available: 0))
        }

        let collectCount = min(readyIndices.count, availableSpace)
        if case .failure(let error) = EconomyLedger.addItem(
            animalDef.productItemId,
            quantity: collectCount,
            state: &state,
            catalog: catalog
        ) {
            return .failure(error)
        }

        for idx in readyIndices.prefix(collectCount) {
            pen.animals[idx].status = .hungry
        }
        state.world.pens[penId] = pen

        let totalXP = animalDef.collectXP * collectCount
        var events: [GameEvent] = [
            .animalProductCollected(
                penId: penId,
                itemId: animalDef.productItemId,
                quantity: collectCount,
                xpGained: totalXP
            )
        ]
        events.append(contentsOf: EconomyLedger.grantXP(totalXP, state: &state, catalog: catalog))
        return .success(events)
    }

    public static func upgradePen(
        penId: UUID,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard var pen = state.world.pens[penId] else {
            return .failure(.entityNotFound(penId))
        }
        guard let animalDef = catalog.animal(id: pen.animalId) else {
            return .failure(.animalNotFound(pen.animalId))
        }
        let nextTierNumber = pen.tier + 1
        guard let nextTier = animalDef.tierSpec(for: nextTierNumber) else {
            return .failure(.maxUpgradeReached)
        }
        guard state.player.level >= nextTier.requiredLevel else {
            return .failure(.itemLocked(requiredLevel: nextTier.requiredLevel))
        }
        if case .failure(let error) = EconomyLedger.spendCoins(nextTier.upgradeCostCoins, state: &state) {
            return .failure(error)
        }

        pen.tier = nextTierNumber
        state.world.pens[penId] = pen
        return .success([])
    }
}

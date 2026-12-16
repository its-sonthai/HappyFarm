import Foundation

public enum ExpansionEngine {
    public static func upgradeStorage(
        bucket: StorageBucket,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard bucket == .silo || bucket == .barn else {
            return .failure(.invalidQuantity)
        }

        let currentLevel = bucket == .silo ? state.storage.siloUpgradeLevel : state.storage.barnUpgradeLevel
        guard currentLevel < catalog.world.maxStorageUpgradeLevel else {
            return .failure(.maxUpgradeReached)
        }

        let cost = catalog.world.storageUpgradeCost(currentUpgradeLevel: currentLevel)
        if case .failure(let error) = EconomyLedger.spendCoins(cost, state: &state) {
            return .failure(error)
        }

        let step = catalog.world.storageUpgradeStep
        let newCapacity: Int
        if bucket == .silo {
            state.storage.siloUpgradeLevel += 1
            state.storage.siloCapacity += step
            newCapacity = state.storage.siloCapacity
        } else {
            state.storage.barnUpgradeLevel += 1
            state.storage.barnCapacity += step
            newCapacity = state.storage.barnCapacity
        }

        return .success([.storageUpgraded(bucket: bucket, newCapacity: newCapacity)])
    }

    public static func unlockLandZone(
        zoneId: String,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard let zone = catalog.landZone(id: zoneId) else {
            return .failure(.zoneNotFound(zoneId))
        }
        guard !state.world.unlockedZoneIds.contains(zoneId) else {
            return .failure(.zoneAlreadyUnlocked(zoneId))
        }
        guard state.player.level >= zone.unlockLevel else {
            return .failure(.itemLocked(requiredLevel: zone.unlockLevel))
        }
        if case .failure(let error) = EconomyLedger.spendCoins(zone.costCoins, state: &state) {
            return .failure(error)
        }

        state.world.unlockedZoneIds.insert(zoneId)
        // Clear any perimeter boundary obstacles assigned to this newly unlocked zone
        for (obsId, obs) in state.world.naturalObstacles where obs.zoneId == zoneId {
            state.world.naturalObstacles.removeValue(forKey: obsId)
        }
        return .success([.zoneUnlocked(zoneId: zoneId)])
    }

    public static func buyDecoration(
        decorationId: String,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard let deco = catalog.decoration(id: decorationId) else {
            return .failure(.decorationNotFound(decorationId))
        }
        guard state.player.level >= deco.unlockLevel else {
            return .failure(.itemLocked(requiredLevel: deco.unlockLevel))
        }

        if deco.costCoins > 0 {
            if case .failure(let error) = EconomyLedger.spendCoins(deco.costCoins, state: &state) {
                return .failure(error)
            }
        }
        if deco.costGems > 0 {
            if case .failure(let error) = EconomyLedger.spendGems(deco.costGems, state: &state) {
                if deco.costCoins > 0 {
                    EconomyLedger.earnCoins(deco.costCoins, state: &state)
                }
                return .failure(error)
            }
        }

        state.storage.storedDecorations[decorationId, default: 0] += 1
        return .success([])
    }

    public static func placeDecoration(
        decorationId: String,
        origin: GridCoord,
        rotation: Int = 0,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard let deco = catalog.decoration(id: decorationId) else {
            return .failure(.decorationNotFound(decorationId))
        }
        let owned = state.storage.storedDecorations[decorationId, default: 0]
        guard owned > 0 else {
            return .failure(.insufficientItems(itemId: decorationId, required: 1, available: 0))
        }

        let candidate = PlacedDecorationState(id: UUID(), decorationId: decorationId, origin: origin, rotation: rotation)
        let rect = WorldLayoutQueries.decorationRect(for: candidate, definition: deco)
        if case .failure(let error) = WorldLayoutQueries.validatePlacement(rect: rect, in: state, catalog: catalog) {
            return .failure(error)
        }

        let remaining = owned - 1
        if remaining == 0 {
            state.storage.storedDecorations.removeValue(forKey: decorationId)
        } else {
            state.storage.storedDecorations[decorationId] = remaining
        }

        state.world.decorations[candidate.id] = candidate
        return .success([.decorationPlaced(decorationId: decorationId, charmAdded: deco.charmScore)])
    }

    public static func moveDecoration(
        instanceId: UUID,
        to origin: GridCoord,
        rotation: Int? = nil,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard var placed = state.world.decorations[instanceId],
              let deco = catalog.decoration(id: placed.decorationId) else {
            return .failure(.entityNotFound(instanceId))
        }
        placed.origin = origin
        if let rotation {
            placed.rotation = ((rotation % 4) + 4) % 4
        }
        let rect = WorldLayoutQueries.decorationRect(for: placed, definition: deco)
        if case .failure(let error) = WorldLayoutQueries.validatePlacement(
            rect: rect,
            in: state,
            catalog: catalog,
            ignoringEntityId: instanceId
        ) {
            return .failure(error)
        }
        state.world.decorations[instanceId] = placed
        return .success([.structureMoved(instanceId: instanceId, origin: origin)])
    }

    public static func rotateDecoration(
        instanceId: UUID,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard let placed = state.world.decorations[instanceId] else {
            return .failure(.entityNotFound(instanceId))
        }
        return moveDecoration(
            instanceId: instanceId,
            to: placed.origin,
            rotation: (placed.rotation + 1) % 4,
            state: &state,
            catalog: catalog
        )
    }

    public static func moveBuilding(
        instanceId: UUID,
        to origin: GridCoord,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard var building = state.world.buildings[instanceId],
              let def = catalog.building(id: building.buildingId) else {
            return .failure(.entityNotFound(instanceId))
        }
        let rect = GridRect(origin: origin, size: def.footprint)
        if case .failure(let error) = WorldLayoutQueries.validatePlacement(
            rect: rect,
            in: state,
            catalog: catalog,
            ignoringEntityId: instanceId
        ) {
            return .failure(error)
        }
        building.origin = origin
        state.world.buildings[instanceId] = building
        return .success([.structureMoved(instanceId: instanceId, origin: origin)])
    }

    public static func movePen(
        penId: UUID,
        to origin: GridCoord,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard var pen = state.world.pens[penId],
              let def = catalog.animal(id: pen.animalId) else {
            return .failure(.entityNotFound(penId))
        }
        let rect = GridRect(origin: origin, size: def.penFootprint)
        if case .failure(let error) = WorldLayoutQueries.validatePlacement(
            rect: rect,
            in: state,
            catalog: catalog,
            ignoringEntityId: penId
        ) {
            return .failure(error)
        }
        pen.origin = origin
        state.world.pens[penId] = pen
        return .success([.structureMoved(instanceId: penId, origin: origin)])
    }

    public static func removePlacedDecoration(
        instanceId: UUID,
        state: inout FarmState
    ) -> Result<[GameEvent], GameError> {
        guard let placed = state.world.decorations.removeValue(forKey: instanceId) else {
            return .failure(.entityNotFound(instanceId))
        }
        state.storage.storedDecorations[placed.decorationId, default: 0] += 1
        return .success([])
    }
}

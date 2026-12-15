import Foundation

public enum EconomyLedger {
    public static func spendCoins(_ amount: Int, state: inout FarmState) -> Result<Void, GameError> {
        guard amount > 0 else { return .failure(.invalidQuantity) }
        guard state.player.coins >= amount else {
            return .failure(.insufficientCoins(required: amount, available: state.player.coins))
        }
        state.player.coins -= amount
        return .success(())
    }

    public static func earnCoins(_ amount: Int, state: inout FarmState) {
        guard amount > 0 else { return }
        state.player.coins += amount
    }

    public static func spendGems(_ amount: Int, state: inout FarmState) -> Result<Void, GameError> {
        guard amount > 0 else { return .failure(.invalidQuantity) }
        guard state.player.gems >= amount else {
            return .failure(.insufficientGems(required: amount, available: state.player.gems))
        }
        state.player.gems -= amount
        return .success(())
    }

    public static func earnGems(_ amount: Int, state: inout FarmState) {
        guard amount > 0 else { return }
        state.player.gems += amount
    }

    public static func canFit(
        items stacks: [ItemStack],
        in state: FarmState,
        catalog: GameCatalog
    ) -> Result<Void, GameError> {
        var addedByBucket: [StorageBucket: Int] = [:]
        for stack in stacks {
            guard stack.quantity > 0 else { return .failure(.invalidQuantity) }
            guard let def = catalog.item(id: stack.itemId) else {
                return .failure(.itemNotFound(stack.itemId))
            }
            if def.storageBucket != .inventory {
                addedByBucket[def.storageBucket, default: 0] += stack.quantity
            }
        }

        for (bucket, needed) in addedByBucket {
            let used = state.storage.usedCapacity(for: bucket, catalog: catalog)
            let capacity = state.storage.capacity(for: bucket)
            let available = max(0, capacity - used)
            if needed > available {
                return .failure(.storageFull(bucket: bucket, needed: needed, available: available))
            }
        }
        return .success(())
    }

    public static func addItem(
        _ itemId: String,
        quantity: Int,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<Void, GameError> {
        switch canFit(items: [ItemStack(itemId: itemId, quantity: quantity)], in: state, catalog: catalog) {
        case .failure(let error):
            return .failure(error)
        case .success:
            state.storage.items[itemId, default: 0] += quantity
            return .success(())
        }
    }

    public static func removeItem(
        _ itemId: String,
        quantity: Int,
        state: inout FarmState
    ) -> Result<Void, GameError> {
        guard quantity > 0 else { return .failure(.invalidQuantity) }
        let available = state.storage.quantity(of: itemId)
        guard available >= quantity else {
            return .failure(.insufficientItems(itemId: itemId, required: quantity, available: available))
        }
        let remaining = available - quantity
        if remaining == 0 {
            state.storage.items.removeValue(forKey: itemId)
        } else {
            state.storage.items[itemId] = remaining
        }
        return .success(())
    }

    public static func grantXP(
        _ amount: Int,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> [GameEvent] {
        guard amount > 0 else { return [] }
        state.player.xp += amount

        var events: [GameEvent] = []
        let maxLevel = catalog.maxLevel

        while state.player.level < maxLevel {
            guard let currentLevelDef = catalog.level(state.player.level),
                  currentLevelDef.xpRequiredForNext > 0 else {
                break
            }
            guard state.player.xp >= currentLevelDef.xpRequiredForNext else {
                break
            }

            state.player.xp -= currentLevelDef.xpRequiredForNext
            state.player.level += 1

            if let nextLevelDef = catalog.level(state.player.level) {
                earnCoins(nextLevelDef.rewardCoins, state: &state)
                earnGems(nextLevelDef.rewardGems, state: &state)
                state.world.availablePlotsToPlace += nextLevelDef.additionalPlots
                for perk in nextLevelDef.perks {
                    state.player.unlockedPerks.insert(perk)
                }
                events.append(
                    .leveledUp(
                        newLevel: nextLevelDef.level,
                        rewardCoins: nextLevelDef.rewardCoins,
                        rewardGems: nextLevelDef.rewardGems,
                        addedPlots: nextLevelDef.additionalPlots
                    )
                )
            }
        }

        if state.player.level >= maxLevel {
            state.player.xp = 0
        }

        return events
    }

    public static func speedUpGemCost(remainingSeconds: TimeInterval, freeThresholdSeconds: Int) -> Int {
        let clamped = max(0, remainingSeconds)
        if clamped <= Double(freeThresholdSeconds) {
            return 0
        }
        let remainingMinutes = clamped / 60.0
        return max(1, Int(ceil(remainingMinutes / 10.0)))
    }
}

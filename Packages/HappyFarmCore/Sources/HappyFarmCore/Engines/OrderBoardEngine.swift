import Foundation

public enum OrderBoardEngine {
    public static let trashCooldownSeconds: TimeInterval = 600

    private static let villagerNames: [String] = [
        "Mina", "Milo", "Bác Năm", "Cô Lan", "Ông Tám", "Bé Na", "Chef Bơ", "Cô Hoa"
    ]

    public static func charmCoinBonusRatio(in state: FarmState, catalog: GameCatalog) -> Double {
        let charm = WorldLayoutQueries.totalCharmScore(in: state, catalog: catalog)
        return min(0.10, Double(charm) / 500.0)
    }

    public static func ensureOrdersPopulated(
        state: inout FarmState,
        catalog: GameCatalog,
        now: Date
    ) {
        let targetCount = catalog.world.orderBoardSlotCount
        var seedCounter = state.orders.totalDeliveredCount + state.orders.orders.count + state.player.level * 13

        // Refresh expired cooldown orders
        for idx in state.orders.orders.indices {
            if let cooldownUntil = state.orders.orders[idx].cooldownUntil, cooldownUntil <= now {
                seedCounter += 1
                state.orders.orders[idx] = makeOrder(
                    state: state,
                    catalog: catalog,
                    seed: seedCounter,
                    slotIndex: idx
                )
            }
        }

        // Fill up to targetCount
        while state.orders.orders.count < targetCount {
            let slotIdx = state.orders.orders.count
            seedCounter += 1
            state.orders.orders.append(
                makeOrder(state: state, catalog: catalog, seed: seedCounter, slotIndex: slotIdx)
            )
        }
    }

    public static func deliverOrder(
        orderId: UUID,
        now: Date,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        ensureOrdersPopulated(state: &state, catalog: catalog, now: now)

        guard let idx = state.orders.orders.firstIndex(where: { $0.id == orderId }) else {
            return .failure(.entityNotFound(orderId))
        }
        let order = state.orders.orders[idx]
        if let cooldownUntil = order.cooldownUntil, cooldownUntil > now {
            return .failure(.orderOnCooldown)
        }
        guard !order.requirements.isEmpty else {
            return .failure(.orderOnCooldown)
        }

        // Validate ALL required items before deducting any
        for req in order.requirements {
            let available = state.storage.quantity(of: req.itemId)
            guard available >= req.quantity else {
                return .failure(.insufficientItems(itemId: req.itemId, required: req.quantity, available: available))
            }
        }

        for req in order.requirements {
            _ = EconomyLedger.removeItem(req.itemId, quantity: req.quantity, state: &state)
        }

        EconomyLedger.earnCoins(order.rewardCoins, state: &state)
        state.orders.totalDeliveredCount += 1

        var events: [GameEvent] = [
            .orderDelivered(orderId: order.id, coinsEarned: order.rewardCoins, xpGained: order.rewardXP)
        ]
        events.append(contentsOf: EconomyLedger.grantXP(order.rewardXP, state: &state, catalog: catalog))

        // Immediately replace the delivered slot with a fresh villager order
        let seed = state.orders.totalDeliveredCount * 17 + idx + state.player.level * 7
        state.orders.orders[idx] = makeOrder(state: state, catalog: catalog, seed: seed, slotIndex: idx)
        return .success(events)
    }

    public static func trashOrder(
        orderId: UUID,
        now: Date,
        state: inout FarmState
    ) -> Result<[GameEvent], GameError> {
        guard let idx = state.orders.orders.firstIndex(where: { $0.id == orderId }) else {
            return .failure(.entityNotFound(orderId))
        }
        if let cooldownUntil = state.orders.orders[idx].cooldownUntil, cooldownUntil > now {
            return .failure(.orderOnCooldown)
        }

        state.orders.orders[idx] = VillageOrder(
            id: state.orders.orders[idx].id,
            villagerName: state.orders.orders[idx].villagerName,
            requirements: [],
            rewardCoins: 0,
            rewardXP: 0,
            isVIP: false,
            cooldownUntil: now.addingTimeInterval(trashCooldownSeconds)
        )
        return .success([])
    }

    // MARK: - Deterministic Balanced Order Generator

    private static func makeOrder(
        state: FarmState,
        catalog: GameCatalog,
        seed: Int,
        slotIndex: Int
    ) -> VillageOrder {
        let level = state.player.level
        let unlockedSellables = catalog.items.filter {
            $0.sellable && $0.unlockLevel <= level && $0.category != .feed
        }.sorted { $0.id < $1.id }

        let pool = unlockedSellables.isEmpty
            ? catalog.items.filter { $0.id == "crop_wheat" }
            : unlockedSellables

        let isVIP = state.player.unlockedPerks.contains(.vipOrders) && (slotIndex == 0 || seed % 5 == 0)
        let distinctCount = min(pool.count, isVIP ? 3 : (level >= 4 ? (seed % 2 == 0 ? 2 : 3) : (slotIndex % 2 == 0 ? 1 : 2)))

        var chosen: [ItemDefinition] = []
        var cursor = abs(seed)
        while chosen.count < distinctCount {
            let candidate = pool[cursor % pool.count]
            if !chosen.contains(where: { $0.id == candidate.id }) {
                chosen.append(candidate)
            }
            cursor += 3
        }

        var requirements: [ItemStack] = []
        var baseValue = 0
        for (i, item) in chosen.enumerated() {
            let qty: Int
            switch item.category {
            case .crop:
                qty = isVIP ? 4 + ((seed + i) % 3) : 2 + ((seed + i) % 3)
            case .animalProduct:
                qty = isVIP ? 2 + ((seed + i) % 2) : 1 + ((seed + i) % 2)
            default:
                qty = isVIP ? 2 : 1
            }
            requirements.append(ItemStack(itemId: item.id, quantity: qty))
            baseValue += item.baseSellPrice * qty
        }

        let charmBonus = charmCoinBonusRatio(in: state, catalog: catalog)
        let goldenHarvestBonus = state.player.unlockedPerks.contains(.goldenHarvest) ? 0.10 : 0.0
        let vipMultiplier = isVIP ? 1.25 : 1.0

        let coinMult = catalog.world.orderBoardBonusMultiplier * (1.0 + charmBonus + goldenHarvestBonus) * vipMultiplier
        let rewardCoins = max(10, Int((Double(baseValue) * coinMult).rounded()))
        let xpMult = catalog.world.orderBoardXPMultiplier * (isVIP ? 1.5 : 1.0)
        let rewardXP = max(8, Int((Double(baseValue) * 0.35 * xpMult).rounded()))

        let villager = villagerNames[abs(seed + slotIndex) % villagerNames.count]
        return VillageOrder(
            id: UUID(),
            villagerName: villager,
            requirements: requirements,
            rewardCoins: rewardCoins,
            rewardXP: rewardXP,
            isVIP: isVIP,
            cooldownUntil: nil
        )
    }
}

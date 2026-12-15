import Foundation

public enum QuestEngine {
    public static func refreshDailyIfNeeded(
        state: inout FarmState,
        catalog: GameCatalog,
        now: Date,
        calendar: Calendar = .current
    ) {
        let todayKey = DayKeyFormatter.dayKey(for: now, calendar: calendar)
        guard state.quests.lastDailyResetDayKey != todayKey else { return }

        let eligible = catalog.dailyMissionTemplates.filter { $0.minLevel <= state.player.level }
        let pool = eligible.isEmpty ? catalog.dailyMissionTemplates : eligible

        // Deterministic daily selection seeded by dayKey UTF-8 bytes
        let deterministicHash = todayKey.utf8.reduce(0) { ($0 &* 31 &+ Int($1)) & 0x7FFF_FFFF }
        let startIdx = deterministicHash % max(1, pool.count)
        var picked: [DailyMissionTemplate] = []
        var offset = 0
        while picked.count < min(4, pool.count) && offset < pool.count * 2 {
            let candidate = pool[(startIdx + offset) % pool.count]
            if !picked.contains(where: { $0.id == candidate.id }) {
                picked.append(candidate)
            }
            offset += 1
        }

        state.quests.dailyMissions = picked.map {
            DailyMissionProgress(id: "\(todayKey)_\($0.id)", templateId: $0.id, progress: 0, claimed: false)
        }
        state.quests.dailyBonusClaimed = false
        state.quests.lastDailyResetDayKey = todayKey
    }

    public static func record(
        events: [GameEvent],
        state: inout FarmState,
        catalog: GameCatalog
    ) {
        guard !events.isEmpty else { return }

        // 1. Update Active Main Quest
        if let activeId = state.quests.activeMainQuestId,
           let questDef = catalog.mainQuest(id: activeId) {
            for event in events {
                let delta = matchingDelta(for: questDef.objective, event: event, catalog: catalog)
                if delta > 0 {
                    state.quests.activeMainQuestProgress = min(
                        questDef.objective.targetCount,
                        state.quests.activeMainQuestProgress + delta
                    )
                }
            }
        }

        // 2. Update Daily Missions
        for idx in state.quests.dailyMissions.indices where !state.quests.dailyMissions[idx].claimed {
            let templateId = state.quests.dailyMissions[idx].templateId
            guard let template = catalog.dailyMissionTemplate(id: templateId) else { continue }
            for event in events {
                let delta = matchingDelta(for: template.objective, event: event, catalog: catalog)
                if delta > 0 {
                    state.quests.dailyMissions[idx].progress = min(
                        template.objective.targetCount,
                        state.quests.dailyMissions[idx].progress + delta
                    )
                }
            }
        }
    }

    public static func claimMainQuest(
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard let activeId = state.quests.activeMainQuestId,
              let quest = catalog.mainQuest(id: activeId) else {
            return .failure(.questNotCompleted)
        }
        guard state.quests.activeMainQuestProgress >= quest.objective.targetCount else {
            return .failure(.questNotCompleted)
        }

        if !quest.rewardItems.isEmpty {
            if case .failure(let error) = EconomyLedger.canFit(items: quest.rewardItems, in: state, catalog: catalog) {
                return .failure(error)
            }
            for stack in quest.rewardItems {
                _ = EconomyLedger.addItem(stack.itemId, quantity: stack.quantity, state: &state, catalog: catalog)
            }
        }

        EconomyLedger.earnCoins(quest.rewardCoins, state: &state)
        EconomyLedger.earnGems(quest.rewardGems, state: &state)

        state.quests.completedMainQuestIds.insert(quest.id)
        let nextQuest = catalog.nextMainQuest(after: state.quests.completedMainQuestIds)
        state.quests.activeMainQuestId = nextQuest?.id
        state.quests.activeMainQuestProgress = 0

        var events: [GameEvent] = [.mainQuestClaimed(questId: quest.id)]
        events.append(contentsOf: EconomyLedger.grantXP(quest.rewardXP, state: &state, catalog: catalog))
        return .success(events)
    }

    public static func claimDailyMission(
        missionId: String,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard let idx = state.quests.dailyMissions.firstIndex(where: { $0.id == missionId }) else {
            return .failure(.questNotCompleted)
        }
        let mission = state.quests.dailyMissions[idx]
        guard !mission.claimed else {
            return .failure(.alreadyClaimed)
        }
        guard let template = catalog.dailyMissionTemplate(id: mission.templateId) else {
            return .failure(.questNotCompleted)
        }
        guard mission.progress >= template.objective.targetCount else {
            return .failure(.questNotCompleted)
        }

        state.quests.dailyMissions[idx].claimed = true
        EconomyLedger.earnCoins(template.rewardCoins, state: &state)

        var events: [GameEvent] = [.dailyMissionClaimed(missionId: missionId)]
        events.append(contentsOf: EconomyLedger.grantXP(template.rewardXP, state: &state, catalog: catalog))
        return .success(events)
    }

    public static func claimDailyCompletionBonus(
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard !state.quests.dailyBonusClaimed else {
            return .failure(.alreadyClaimed)
        }
        guard !state.quests.dailyMissions.isEmpty,
              state.quests.dailyMissions.allSatisfy({ $0.claimed }) else {
            return .failure(.questNotCompleted)
        }

        let bonus = catalog.dailyCompletionBonus
        state.quests.dailyBonusClaimed = true
        EconomyLedger.earnCoins(bonus.rewardCoins, state: &state)
        EconomyLedger.earnGems(bonus.rewardGems, state: &state)

        var events: [GameEvent] = [.dailyBonusClaimed]
        events.append(contentsOf: EconomyLedger.grantXP(bonus.rewardXP, state: &state, catalog: catalog))
        return .success(events)
    }

    public static func canClaimDailyReward(
        state: FarmState,
        now: Date,
        calendar: Calendar = .current
    ) -> Bool {
        let todayKey = DayKeyFormatter.dayKey(for: now, calendar: calendar)
        return state.quests.lastDailyRewardClaimDayKey != todayKey
    }

    public static func nextDailyRewardDay(
        state: FarmState,
        now: Date,
        calendar: Calendar = .current
    ) -> Int {
        let yesterdayKey = DayKeyFormatter.previousDayKey(before: now, calendar: calendar)
        if state.quests.lastDailyRewardClaimDayKey == yesterdayKey {
            return (state.quests.dailyRewardStreak % 7) + 1
        }
        if state.quests.lastDailyRewardClaimDayKey == DayKeyFormatter.dayKey(for: now, calendar: calendar) {
            return max(1, state.quests.dailyRewardStreak)
        }
        return 1
    }

    public static func claimDailyReward(
        now: Date,
        state: inout FarmState,
        catalog: GameCatalog,
        calendar: Calendar = .current
    ) -> Result<[GameEvent], GameError> {
        let todayKey = DayKeyFormatter.dayKey(for: now, calendar: calendar)
        guard state.quests.lastDailyRewardClaimDayKey != todayKey else {
            return .failure(.alreadyClaimed)
        }

        let targetDay = nextDailyRewardDay(state: state, now: now, calendar: calendar)
        guard let reward = catalog.dailyRewards.first(where: { $0.day == targetDay }) else {
            return .failure(.questNotCompleted)
        }

        if !reward.rewardItems.isEmpty {
            if case .failure(let error) = EconomyLedger.canFit(items: reward.rewardItems, in: state, catalog: catalog) {
                return .failure(error)
            }
            for stack in reward.rewardItems {
                _ = EconomyLedger.addItem(stack.itemId, quantity: stack.quantity, state: &state, catalog: catalog)
            }
        }

        EconomyLedger.earnCoins(reward.rewardCoins, state: &state)
        EconomyLedger.earnGems(reward.rewardGems, state: &state)
        state.quests.dailyRewardStreak = targetDay
        state.quests.lastDailyRewardClaimDayKey = todayKey

        return .success([.dailyRewardClaimed(day: targetDay)])
    }

    // MARK: - Objective Matching

    private static func matchingDelta(
        for objective: QuestObjective,
        event: GameEvent,
        catalog: GameCatalog
    ) -> Int {
        switch (objective.kind, event) {
        case (.harvestCrop, .cropHarvested(_, _, let itemId, let qty, _)):
            return (objective.targetId == nil || objective.targetId == itemId) ? qty : 0

        case (.buildPen, .penBuilt(_, let animalId)):
            let penId = catalog.animal(id: animalId)?.penId
            return (objective.targetId == nil || objective.targetId == penId) ? 1 : 0

        case (.collectAnimalProduct, .animalProductCollected(_, let itemId, let qty, _)):
            return (objective.targetId == nil || objective.targetId == itemId) ? qty : 0

        case (.craftItem, .productionCollected(_, _, let itemId, let qty, _)):
            return (objective.targetId == nil || objective.targetId == itemId) ? qty : 0

        case (.craftAtBuilding, .productionCollected(_, let buildingId, _, let qty, _)):
            return (objective.targetId == nil || objective.targetId == buildingId) ? qty : 0

        case (.deliverOrder, .orderDelivered):
            return 1

        case (.unlockZone, .zoneUnlocked(let zoneId)):
            return (objective.targetId == nil || objective.targetId == zoneId) ? 1 : 0

        case (.placeDecoration, .decorationPlaced(let decoId, _)):
            return (objective.targetId == nil || objective.targetId == decoId) ? 1 : 0

        case (.sellItems, .itemSold(let itemId, let qty, _)):
            return (objective.targetId == nil || objective.targetId == itemId) ? qty : 0

        default:
            return 0
        }
    }
}

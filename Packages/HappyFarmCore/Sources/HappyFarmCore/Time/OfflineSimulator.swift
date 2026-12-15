import Foundation

public struct OfflineProgressSummary: Equatable, Sendable {
    public let elapsedSeconds: TimeInterval
    public let maturedCropsCount: Int
    public let readyAnimalProductsCount: Int
    public let completedFactoryItemsCount: Int
    public let didResetDailyMissions: Bool
    public let clockMovedBackwards: Bool

    public init(
        elapsedSeconds: TimeInterval,
        maturedCropsCount: Int,
        readyAnimalProductsCount: Int,
        completedFactoryItemsCount: Int,
        didResetDailyMissions: Bool,
        clockMovedBackwards: Bool = false
    ) {
        self.elapsedSeconds = elapsedSeconds
        self.maturedCropsCount = maturedCropsCount
        self.readyAnimalProductsCount = readyAnimalProductsCount
        self.completedFactoryItemsCount = completedFactoryItemsCount
        self.didResetDailyMissions = didResetDailyMissions
        self.clockMovedBackwards = clockMovedBackwards
    }

    public var hasNotableProgress: Bool {
        elapsedSeconds >= 60 && (
            maturedCropsCount > 0 ||
            readyAnimalProductsCount > 0 ||
            completedFactoryItemsCount > 0 ||
            didResetDailyMissions
        )
    }
}

public enum OfflineSimulator {
    /// Simulates elapsed offline time accurately against `FarmState`, protecting against backwards system clock skew,
    /// and summarizes every crop, animal product, factory item, and daily reset that finished while away.
    public static func simulateOfflineReturn(
        state: inout FarmState,
        catalog: GameCatalog,
        now: Date,
        calendar: Calendar = .current
    ) -> OfflineProgressSummary {
        let rawElapsed = now.timeIntervalSince(state.timestamps.lastSimulatedAt)
        let clockMovedBackwards = rawElapsed < -5.0
        let elapsedSeconds = max(0, rawElapsed)

        let beforeCrops = countReadyCrops(in: state)
        let beforeAnimals = countReadyAnimals(in: state)
        let beforeFactoryItems = countCompletedFactoryItems(in: state)
        let beforeDayKey = state.quests.lastDailyResetDayKey

        GameEngine.tick(state: &state, catalog: catalog, now: now, calendar: calendar)

        let afterCrops = countReadyCrops(in: state)
        let afterAnimals = countReadyAnimals(in: state)
        let afterFactoryItems = countCompletedFactoryItems(in: state)
        let didResetDaily = state.quests.lastDailyResetDayKey != beforeDayKey

        return OfflineProgressSummary(
            elapsedSeconds: elapsedSeconds,
            maturedCropsCount: max(0, afterCrops - beforeCrops),
            readyAnimalProductsCount: max(0, afterAnimals - beforeAnimals),
            completedFactoryItemsCount: max(0, afterFactoryItems - beforeFactoryItems),
            didResetDailyMissions: didResetDaily,
            clockMovedBackwards: clockMovedBackwards
        )
    }

    private static func countReadyCrops(in state: FarmState) -> Int {
        state.world.plots.values.reduce(into: 0) { count, plot in
            if case .readyToHarvest = plot.stage { count += 1 }
        }
    }

    private static func countReadyAnimals(in state: FarmState) -> Int {
        state.world.pens.values.reduce(into: 0) { total, pen in
            total += pen.animals.filter { $0.status == .readyToCollect }.count
        }
    }

    private static func countCompletedFactoryItems(in state: FarmState) -> Int {
        state.world.buildings.values.reduce(into: 0) { total, building in
            total += building.completedOutputs.reduce(0) { $0 + $1.quantity }
        }
    }
}

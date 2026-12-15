import Foundation

public struct PlannedNotification: Equatable, Sendable {
    public let identifier: String
    public let title: String
    public let body: String
    public let delaySeconds: TimeInterval

    public init(identifier: String, title: String, body: String, delaySeconds: TimeInterval) {
        self.identifier = identifier
        self.title = title
        self.body = body
        self.delaySeconds = delaySeconds
    }
}

public enum NotificationPlanBuilder {
    public static let cropIdentifier = "happyfarm.crop.ready"
    public static let animalIdentifier = "happyfarm.animal.ready"
    public static let factoryIdentifier = "happyfarm.factory.ready"
    public static let allIdentifiers: [String] = [cropIdentifier, animalIdentifier, factoryIdentifier]

    public static let minimumLeadSeconds: TimeInterval = 30

    /// Computes up to 3 non-spammy local notifications for crops, animals, and factories finishing while backgrounded.
    public static func plannedNotifications(
        for state: FarmState,
        catalog: GameCatalog,
        now: Date
    ) -> [PlannedNotification] {
        var simulated = state
        GameEngine.tick(state: &simulated, catalog: catalog, now: now)

        let lang = simulated.player.language
        var plans: [PlannedNotification] = []

        // 1. Crop batch completion (fires when the slowest growing crop finishes so player harvests in one visit)
        var maxCropRemaining: TimeInterval = 0
        var growingCropCount = 0
        for plot in simulated.world.plots.values {
            if case .growing = plot.stage,
               let snap = FarmingEngine.growthSnapshot(for: plot, catalog: catalog, at: now),
               snap.remainingSeconds > 0 {
                growingCropCount += 1
                maxCropRemaining = max(maxCropRemaining, snap.remainingSeconds)
            }
        }
        if growingCropCount > 0 && maxCropRemaining >= minimumLeadSeconds {
            plans.append(
                PlannedNotification(
                    identifier: cropIdentifier,
                    title: lang == .vi ? "Mùa màng đã chín vàng!" : "Your Crops Are Ready!",
                    body: lang == .vi
                        ? "\(growingCropCount) ô ruộng tại \(simulated.player.farmName) đã sẵn sàng thu hoạch."
                        : "\(growingCropCount) fields at \(simulated.player.farmName) are ripe and ready to harvest.",
                    delaySeconds: maxCropRemaining
                )
            )
        }

        // 2. Animal products ready
        var earliestAnimalRemaining: TimeInterval?
        for pen in simulated.world.pens.values {
            for animal in pen.animals {
                if case .producing = animal.status,
                   let snap = AnimalEngine.snapshot(
                       for: animal,
                       pen: pen,
                       catalog: catalog,
                       perks: simulated.player.unlockedPerks,
                       at: now
                   ),
                   snap.remainingSeconds >= minimumLeadSeconds {
                    earliestAnimalRemaining = min(earliestAnimalRemaining ?? snap.remainingSeconds, snap.remainingSeconds)
                }
            }
        }
        if let animalDelay = earliestAnimalRemaining {
            plans.append(
                PlannedNotification(
                    identifier: animalIdentifier,
                    title: lang == .vi ? "Nông sản chăn nuôi tươi mới!" : "Fresh Farm Products Ready!",
                    body: lang == .vi
                        ? "Các bạn thú trong chuồng đã chuẩn bị xong sữa, trứng và len rồi nè."
                        : "Your animals have fresh eggs, milk, and goods waiting to be collected.",
                    delaySeconds: animalDelay
                )
            )
        }

        // 3. Factory production completion (earliest full queue completion across active factories)
        var earliestFactoryRemaining: TimeInterval?
        var readyBuildingName: String?
        for building in simulated.world.buildings.values {
            guard let def = catalog.building(id: building.buildingId),
                  let activeSnap = ProductionEngine.activeJobSnapshot(for: building, catalog: catalog, at: now),
                  !activeSnap.isPausedForFullTray else { continue }

            let availableTraySlots = max(0, def.maxOutputTray - building.completedOutputs.count)
            guard availableTraySlots > 0 else { continue }

            let runnableJobs = min(building.queue.count, availableTraySlots)
            var totalDelay = activeSnap.remainingSeconds
            if runnableJobs > 1 {
                for idx in 1..<runnableJobs {
                    totalDelay += Double(max(1, building.queue[idx].effectiveDurationSeconds))
                }
            }

            if totalDelay >= minimumLeadSeconds {
                if earliestFactoryRemaining == nil || totalDelay < earliestFactoryRemaining! {
                    earliestFactoryRemaining = totalDelay
                    readyBuildingName = def.name.text(for: lang)
                }
            }
        }

        if let factoryDelay = earliestFactoryRemaining, let buildingName = readyBuildingName {
            plans.append(
                PlannedNotification(
                    identifier: factoryIdentifier,
                    title: lang == .vi ? "Xưởng chế biến đã hoàn tất!" : "Production Complete!",
                    body: lang == .vi
                        ? "\(buildingName) vừa ra lò thành phẩm thơm ngon — ghé thu hoạch ngay nhé."
                        : "\(buildingName) finished crafting fresh artisan goods for your village.",
                    delaySeconds: factoryDelay
                )
            )
        }

        return plans.sorted { $0.delaySeconds < $1.delaySeconds }
    }
}

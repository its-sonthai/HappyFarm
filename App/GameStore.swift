import CoreGraphics
import Foundation
import HappyFarmCore
import HappyFarmMonetization
import HappyFarmPersistence
import HappyFarmSpriteKit
import HappyFarmUI
import Observation

@MainActor
@Observable
public final class GameStore {
    public let catalog: GameCatalog
    public let preferences: FarmPreferences
    public let storeManager: StoreKitManager
    public private(set) var state: FarmState
    public private(set) var currentTime: Date
    public var activeTool: FarmInteractionTool = .inspect {
        didSet {
            scene.activeTool = activeTool
            if activeTool != .inspect {
                clearSelections()
            }
        }
    }
    public var selectedPlotId: UUID?
    public var selectedPenId: UUID?
    public var selectedBuildingId: UUID?

    // Phase 6: Interactive Build Mode State (Select / Place / Move / Rotate / Remove / Demolish / Confirm / Cancel)
    public var buildModeCatalogDecorationId: String?
    public var buildModeSelectedPlacedId: UUID?
    public var buildModeSelectedBuildingId: UUID?
    public var buildModeSelectedPenId: UUID?
    public var buildModePreviewOrigin: GridCoord?
    public var buildModePreviewRotation: Int = 0
    public var buildModePreviewValid: Bool = false
    public private(set) var storageOpenSignal: Int = 0
    public private(set) var marketOpenSignal: Int = 0
    public private(set) var settingsOpenSignal: Int = 0
    public private(set) var expansionOpenSignal: Int = 0
    public private(set) var offlineSummary: OfflineProgressSummary?
    public private(set) var hasUnsavedChanges: Bool = false

    public private(set) var toastMessage: String?
    public private(set) var toastIsError: Bool = false

    public let scene: FarmScene

    private let repository: FarmRepository
    private let baseClock: GameClock
    private let controllableClock: ControllableGameClock
    private let notificationScheduler: FarmNotificationScheduling
    private let rewardedAdService: RewardedAdService
    private var toastDismissTask: Task<Void, Never>?
    private var autoSaveTask: Task<Void, Never>?

    #if DEBUG
    public private(set) var isTesterSandboxActive: Bool = false
    public private(set) var testerDebugOptions = SceneDebugOverlayOptions()
    private var stashedProductionState: FarmState?
    #endif

    private var clock: GameClock {
        #if DEBUG
        return isTesterSandboxActive ? controllableClock : baseClock
        #else
        return baseClock
        #endif
    }

    public init(
        catalog: GameCatalog,
        repository: FarmRepository = InMemoryFarmRepository(),
        clock: GameClock = SystemGameClock(),
        preferences: FarmPreferences? = nil,
        notificationScheduler: FarmNotificationScheduling? = nil,
        storeManager: StoreKitManager? = nil,
        rewardedAdService: RewardedAdService = MockRewardedAdService()
    ) {
        self.catalog = catalog
        self.repository = repository
        self.baseClock = clock
        self.controllableClock = ControllableGameClock(baseClock: clock)
        self.preferences = preferences ?? FarmPreferences()
        self.notificationScheduler = notificationScheduler ?? SystemFarmNotificationScheduler()
        self.storeManager = storeManager ?? StoreKitManager()
        self.rewardedAdService = rewardedAdService

        let now = clock.now()
        self.currentTime = now

        let initialState: FarmState
        let initialOfflineSummary: OfflineProgressSummary?
        if var loaded = try? repository.load() {
            let summary = OfflineSimulator.simulateOfflineReturn(state: &loaded, catalog: catalog, now: now)
            initialState = loaded
            initialOfflineSummary = summary.hasNotableProgress ? summary : nil
        } else {
            initialState = InitialFarmStateFactory.makeInitialState(
                catalog: catalog,
                now: now,
                language: AppLanguage.systemDefault()
            )
            initialOfflineSummary = nil
            try? repository.save(initialState, at: now)
        }
        self.state = initialState
        self.offlineSummary = initialOfflineSummary

        self.scene = FarmScene(size: CGSize(width: 852, height: 393))
        self.scene.sync(state: self.state, catalog: self.catalog, now: now)
        self.scene.onInteraction = { [weak self] event in
            self?.handleSceneInteraction(event)
        }
        self.scene.atmosphere.onThunderClap = { [weak self] in
            guard let self else { return }
            if self.preferences.ambientSoundEnabled && self.preferences.rainSoundEnabled {
                CozyAudioService.shared.play(.thunder)
            }
        }
        self.scene.atmosphere.onWeatherAutoChanged = { [weak self] nextWeather in
            guard let self else { return }
            self.preferences.syncAudioAmbience(activeWeather: nextWeather)
        }
        self.preferences.onEnvironmentPreferenceChanged = { [weak self] in
            self?.syncEnvironmentFromPreferences()
        }
        syncEnvironmentFromPreferences()
        if self.preferences.cameraFollowByDefault {
            self.scene.isCameraFollowingPlayer = true
        }

        self.storeManager.onVerifiedReceipt = { [weak self] receipt in
            self?.applyVerifiedReceipt(receipt)
        }
        self.storeManager.start()
    }

    public func syncEnvironmentFromPreferences() {
        let now = clock.now()
        let activeTime = preferences.autoDayNightEnabled
            ? FarmTimeOfDay.from(date: now)
            : preferences.manualTimeOfDay
        scene.environmentEffectsEnabled = preferences.environmentEffectsEnabled
        scene.configureEnvironment(
            timeOfDay: activeTime,
            weather: preferences.manualWeather,
            intensity: preferences.weatherIntensity,
            autoDayNight: preferences.autoDayNightEnabled,
            autoWeather: preferences.autoWeatherEnabled,
            weatherEffectsEnabled: preferences.weatherEffectsEnabled
        )
        preferences.syncAudioAmbience(activeWeather: scene.atmosphere.weather)
    }

    public func applyEnvironmentSettings(
        timeOfDay: FarmTimeOfDay,
        weather: FarmWeather,
        intensity: FarmWeatherIntensity,
        autoDayNight: Bool,
        autoWeather: Bool,
        weatherEffectsEnabled: Bool
    ) {
        preferences.autoDayNightEnabled = autoDayNight
        preferences.autoWeatherEnabled = autoWeather
        preferences.weatherEffectsEnabled = weatherEffectsEnabled
        preferences.weatherIntensity = intensity
        preferences.manualTimeOfDay = timeOfDay
        preferences.manualWeather = weather
        syncEnvironmentFromPreferences()
    }

    public func restorePreviousWeather() {
        let prev = preferences.previousWeather
        preferences.autoWeatherEnabled = false
        preferences.manualWeather = prev
        syncEnvironmentFromPreferences()
    }

    public func clearSelections() {
        selectedPlotId = nil
        selectedPenId = nil
        selectedBuildingId = nil
        if activeTool != .buildMode {
            exitBuildMode()
        }
    }

    public func enterBuildMode(selecting decorationId: String? = nil) {
        activeTool = .buildMode
        buildModeCatalogDecorationId = decorationId
        buildModeSelectedPlacedId = nil
        buildModeSelectedBuildingId = nil
        buildModeSelectedPenId = nil
        buildModePreviewOrigin = nil
        buildModePreviewRotation = 0
        buildModePreviewValid = false
        scene.hideBuildPreview()
    }

    public func exitBuildMode() {
        buildModeCatalogDecorationId = nil
        buildModeSelectedPlacedId = nil
        buildModeSelectedBuildingId = nil
        buildModeSelectedPenId = nil
        buildModePreviewOrigin = nil
        buildModePreviewRotation = 0
        buildModePreviewValid = false
        scene.hideBuildPreview()
        if activeTool == .buildMode {
            activeTool = .inspect
        }
    }

    public func selectBuildCatalogDecoration(_ decorationId: String) {
        activeTool = .buildMode
        buildModeCatalogDecorationId = decorationId
        buildModeSelectedPlacedId = nil
        buildModeSelectedBuildingId = nil
        buildModeSelectedPenId = nil
        buildModePreviewRotation = 0
        if let origin = buildModePreviewOrigin {
            refreshBuildPreview(at: origin)
        } else {
            scene.hideBuildPreview()
        }
    }

    public func rotateBuildSelection() {
        guard buildModeSelectedBuildingId == nil && buildModeSelectedPenId == nil else { return }
        if let placedId = buildModeSelectedPlacedId, buildModePreviewOrigin == nil {
            _ = dispatch(.rotateDecoration(instanceId: placedId))
            if let updated = state.world.decorations[placedId] {
                buildModePreviewRotation = updated.rotation
            }
            return
        }
        buildModePreviewRotation = (buildModePreviewRotation + 1) % 4
        if let origin = buildModePreviewOrigin {
            refreshBuildPreview(at: origin)
        }
    }

    public func confirmBuildPreview() {
        guard let origin = buildModePreviewOrigin, buildModePreviewValid else { return }
        if let buildingId = buildModeSelectedBuildingId {
            let res = dispatch(.moveBuilding(instanceId: buildingId, to: origin))
            if case .success = res {
                buildModeSelectedBuildingId = nil
                buildModePreviewOrigin = nil
                scene.hideBuildPreview()
            }
        } else if let penId = buildModeSelectedPenId {
            let res = dispatch(.movePen(penId: penId, to: origin))
            if case .success = res {
                buildModeSelectedPenId = nil
                buildModePreviewOrigin = nil
                scene.hideBuildPreview()
            }
        } else if let placedId = buildModeSelectedPlacedId {
            let res = dispatch(.moveDecoration(instanceId: placedId, to: origin, rotation: buildModePreviewRotation))
            if case .success = res {
                buildModeSelectedPlacedId = nil
                buildModePreviewOrigin = nil
                scene.hideBuildPreview()
            }
        } else if let decoId = buildModeCatalogDecorationId {
            let res = dispatch(.placeDecoration(decorationId: decoId, origin: origin, rotation: buildModePreviewRotation))
            if case .success = res {
                buildModePreviewOrigin = nil
                scene.hideBuildPreview()
                if state.storage.storedDecorations[decoId, default: 0] == 0 {
                    buildModeCatalogDecorationId = nil
                }
            }
        }
    }

    public func removeSelectedBuildDecoration() {
        guard let placedId = buildModeSelectedPlacedId else { return }
        _ = dispatch(.removePlacedDecoration(instanceId: placedId))
        buildModeSelectedPlacedId = nil
        buildModePreviewOrigin = nil
        scene.hideBuildPreview()
    }

    public func demolishSelectedBuildStructure() {
        if let buildingId = buildModeSelectedBuildingId {
            let res = dispatch(.demolishBuilding(instanceId: buildingId))
            if case .success(let outcome) = res {
                let refund = outcome.events.compactMap { event -> Int? in
                    if case .structureDemolished(_, let coins) = event { return coins }
                    return nil
                }.first ?? 0
                let isVi = state.player.language == .vi
                showToast(
                    isVi ? "Đã phá hủy công trình • Hoàn +\(refund) Xu" : "Structure demolished • Refunded +\(refund) Coins",
                    isError: false
                )
                buildModeSelectedBuildingId = nil
                buildModePreviewOrigin = nil
                scene.hideBuildPreview()
            }
        } else if let penId = buildModeSelectedPenId {
            let res = dispatch(.demolishPen(penId: penId))
            if case .success(let outcome) = res {
                let refund = outcome.events.compactMap { event -> Int? in
                    if case .structureDemolished(_, let coins) = event { return coins }
                    return nil
                }.first ?? 0
                let isVi = state.player.language == .vi
                showToast(
                    isVi ? "Đã phá hủy chuồng nuôi • Hoàn +\(refund) Xu" : "Animal pen demolished • Refunded +\(refund) Coins",
                    isError: false
                )
                buildModeSelectedPenId = nil
                buildModePreviewOrigin = nil
                scene.hideBuildPreview()
            }
        }
    }

    private func refreshBuildPreview(at origin: GridCoord) {
        if let buildingId = buildModeSelectedBuildingId,
           let building = state.world.buildings[buildingId],
           let def = catalog.building(id: building.buildingId) {
            let rect = GridRect(origin: origin, size: def.footprint)
            let valid: Bool
            if case .success = WorldLayoutQueries.validatePlacement(rect: rect, in: state, catalog: catalog, ignoringEntityId: buildingId) {
                valid = true
            } else {
                valid = false
            }
            buildModePreviewOrigin = origin
            buildModePreviewValid = valid
            scene.showBuildPreview(
                spriteName: FarmArtCatalog.buildingSpriteName(buildingId: building.buildingId),
                origin: origin,
                footprint: def.footprint,
                rotation: 0,
                isValid: valid,
                usesDirectionalTexture: true
            )
            return
        }

        if let penId = buildModeSelectedPenId,
           let pen = state.world.pens[penId],
           let def = catalog.animal(id: pen.animalId) {
            let rect = GridRect(origin: origin, size: def.penFootprint)
            let valid: Bool
            if case .success = WorldLayoutQueries.validatePlacement(rect: rect, in: state, catalog: catalog, ignoringEntityId: penId) {
                valid = true
            } else {
                valid = false
            }
            buildModePreviewOrigin = origin
            buildModePreviewValid = valid
            scene.showBuildPreview(
                spriteName: FarmArtCatalog.penSpriteName(animalId: pen.animalId),
                origin: origin,
                footprint: def.penFootprint,
                rotation: 0,
                isValid: valid,
                usesDirectionalTexture: true
            )
            return
        }

        let decoId: String?
        let ignoringId: UUID?
        if let placedId = buildModeSelectedPlacedId, let placed = state.world.decorations[placedId] {
            decoId = placed.decorationId
            ignoringId = placedId
        } else {
            decoId = buildModeCatalogDecorationId
            ignoringId = nil
        }

        guard let decoId, let def = catalog.decoration(id: decoId) else {
            scene.hideBuildPreview()
            buildModePreviewOrigin = nil
            buildModePreviewValid = false
            return
        }

        let probe = PlacedDecorationState(id: ignoringId ?? UUID(), decorationId: decoId, origin: origin, rotation: buildModePreviewRotation)
        let rect = WorldLayoutQueries.decorationRect(for: probe, definition: def)
        let valid: Bool
        if case .success = WorldLayoutQueries.validatePlacement(rect: rect, in: state, catalog: catalog, ignoringEntityId: ignoringId) {
            valid = true
        } else {
            valid = false
        }

        buildModePreviewOrigin = origin
        buildModePreviewValid = valid
        scene.showBuildPreview(
            spriteName: FarmArtCatalog.decorationSpriteName(decorationId: decoId, rotation: buildModePreviewRotation),
            origin: origin,
            footprint: def.footprint,
            rotation: buildModePreviewRotation,
            isValid: valid,
            usesDirectionalTexture: FarmArtCatalog.decorationUsesDirectionalTextures(decorationId: decoId)
        )
    }

    public func openBuilding(_ instanceId: UUID) {
        clearSelections()
        selectedBuildingId = instanceId
    }

    public func dismissOfflineSummary() {
        offlineSummary = nil
    }

    // MARK: - Monetization (StoreKit 2 & Opt-in Rewarded Ads)

    public func applyVerifiedReceipt(_ receipt: VerifiedPurchaseReceipt) {
        guard let spec = StoreProductCatalog.spec(for: receipt.productId) else { return }
        _ = dispatch(
            .grantVerifiedPurchase(
                productId: spec.productId.rawValue,
                transactionId: receipt.transactionId,
                coins: spec.rewardCoins,
                gems: spec.rewardGems,
                decorationIds: spec.rewardDecorationIds,
                isNonConsumable: spec.isNonConsumable
            )
        )
    }

    public func purchaseProduct(_ productId: FarmProductID) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let outcome = await self.storeManager.purchase(productId)
            let lang = self.state.player.language
            switch outcome {
            case .purchased:
                self.showToast(
                    lang == .vi ? "Cảm ơn bạn đã ủng hộ ngôi làng!" : "Thank you for supporting the village!",
                    isError: false
                )
            case .userCancelled:
                break
            case .pendingApproval:
                self.showToast(
                    lang == .vi ? "Giao dịch đang chờ phê duyệt từ App Store." : "Purchase is pending App Store approval.",
                    isError: false
                )
            case .storeUnavailable:
                self.showToast(
                    lang == .vi ? "Cửa hàng App Store chưa khả dụng lúc này." : "App Store products are currently unavailable.",
                    isError: true
                )
            case .verificationFailed:
                self.showToast(
                    lang == .vi ? "Không thể xác thực giao dịch App Store." : "Could not verify App Store transaction.",
                    isError: true
                )
            case .failed(let reason):
                self.showToast(reason, isError: true)
            }
        }
    }

    public func restorePurchases() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let outcome = await self.storeManager.restorePurchases()
            let lang = self.state.player.language
            switch outcome {
            case .restored(let receipts):
                self.showToast(
                    lang == .vi
                        ? "Đã kiểm tra & đồng bộ \(receipts.count) gói đã mua!"
                        : "Synced \(receipts.count) restored purchase(s)!",
                    isError: false
                )
            case .nothingToRestore:
                self.showToast(
                    lang == .vi ? "Không tìm thấy gói mua trước đó." : "No previous purchases found to restore.",
                    isError: false
                )
            case .failed(let reason):
                self.showToast(reason, isError: true)
            }
        }
    }

    public func watchRewardedAd(for kind: RewardedAdBonusKind) {
        let placement: RewardedAdPlacement
        switch kind {
        case .cozyCoinsAndGem:
            placement = .doubleDailyReward
        case .mysterySeedBox:
            placement = .mysterySeedBox
        case .speedUpPlot15Min, .speedUpProduction15Min:
            placement = .speedUpTimer15Min
        }

        Task { @MainActor [weak self] in
            guard let self else { return }
            let outcome = await self.rewardedAdService.showAd(for: placement)
            let lang = self.state.player.language
            switch outcome {
            case .rewarded:
                let res = self.dispatch(.claimRewardedAdBonus(kind: kind))
                if case .success = res {
                    self.showToast(
                        lang == .vi ? "Đã nhận quà hỗ trợ tự nguyện!" : "Voluntary cozy gift claimed!",
                        isError: false
                    )
                }
            case .dismissedWithoutReward:
                self.showToast(
                    lang == .vi ? "Bạn đã đóng trước khi nhận thưởng." : "Closed before reward completed.",
                    isError: false
                )
            case .unavailable:
                self.showToast(
                    lang == .vi ? "Quà hỗ trợ hiện chưa sẵn sàng, thử lại sau nhé." : "Bonus gift is temporarily unavailable.",
                    isError: true
                )
            }
        }
    }

    // MARK: - Lifecycle & Simulation Loop

    public func onSceneBecameActive() {
        scene.isPaused = false
        preferences.applyToSubsystems()
        notificationScheduler.clearPendingOnForeground()
        CozyAudioService.shared.resumeFromBackground()
        CozyAudioService.shared.startBGMIfReady()

        if !storeManager.isStoreLoaded {
            Task { @MainActor [weak self] in
                await self?.storeManager.loadProducts()
            }
        }

        let now = clock.now()
        currentTime = now
        let summary = OfflineSimulator.simulateOfflineReturn(state: &state, catalog: catalog, now: now)
        scene.sync(state: state, catalog: catalog, now: now)

        if summary.hasNotableProgress {
            offlineSummary = summary
            persistNow()
        }
    }

    public func onSceneEnteredBackground() {
        scene.isPaused = true
        CozyAudioService.shared.pauseForBackground()
        persistNow()
        notificationScheduler.scheduleOnBackground(
            state: state,
            catalog: catalog,
            now: clock.now(),
            enabled: preferences.notificationsEnabled
        )
    }

    public func tickNow() {
        let now = clock.now()
        currentTime = now
        let previousWorld = state.world
        let previousLanguage = state.player.language
        GameEngine.tick(state: &state, catalog: catalog, now: now)
        if state.world != previousWorld || state.player.language != previousLanguage || hasActiveTimers(in: state) {
            scene.sync(state: state, catalog: catalog, now: now)
        }
    }

    private func hasActiveTimers(in state: FarmState) -> Bool {
        if state.world.plots.values.contains(where: { if case .growing = $0.stage { return true }; return false }) {
            return true
        }
        if state.world.buildings.values.contains(where: { !$0.queue.isEmpty }) {
            return true
        }
        if state.world.pens.values.contains(where: { pen in
            pen.animals.contains { if case .producing = $0.status { return true }; return false }
        }) {
            return true
        }
        return false
    }

    public func recenterCamera() {
        scene.centerCameraOnFarm(catalog: catalog)
    }

    public func persistNow() {
        autoSaveTask?.cancel()
        autoSaveTask = nil
        #if DEBUG
        if isTesterSandboxActive {
            // Strictly isolate Tester Mode — NEVER overwrite production SwiftData saves!
            hasUnsavedChanges = false
            return
        }
        #endif
        let now = clock.now()
        state.timestamps.lastSavedAt = now
        try? repository.save(state, at: now)
        hasUnsavedChanges = false
    }

    private func scheduleDebouncedAutoSave() {
        hasUnsavedChanges = true
        autoSaveTask?.cancel()
        autoSaveTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            self?.persistNow()
        }
    }

    private func requiresImmediatePersist(command: FarmCommand, events: [GameEvent]) -> Bool {
        if events.contains(where: { if case .leveledUp = $0 { return true }; return false }) {
            return true
        }
        switch command {
        case .upgradeStorage, .unlockLandZone, .buildAnimalPen, .upgradeAnimalPen,
             .buildProductionBuilding, .upgradeProductionBuilding, .unlockProductionQueueSlot,
             .claimMainQuest, .claimDailyCompletionBonus, .claimDailyReward,
             .renameFarm, .setLanguage, .grantVerifiedPurchase, .claimRewardedAdBonus:
            return true
        default:
            return false
        }
    }

    public func resetFarm() {
        let now = clock.now()
        let keepLanguage = state.player.language
        autoSaveTask?.cancel()
        autoSaveTask = nil
        try? repository.reset()

        clearSelections()
        offlineSummary = nil
        activeTool = .inspect
        currentTime = now
        state = InitialFarmStateFactory.makeInitialState(
            catalog: catalog,
            now: now,
            language: keepLanguage
        )
        try? repository.save(state, at: now)
        hasUnsavedChanges = false
        scene.sync(state: state, catalog: catalog, now: now)
        scene.centerCameraOnFarm(catalog: catalog)
        CozyAudioService.shared.play(.tap)
        showToast(
            keepLanguage == .vi ? "Đã tạo mới ngôi làng của bạn!" : "Fresh village started!",
            isError: false
        )
    }

    // MARK: - Command Dispatch

    @discardableResult
    public func dispatch(_ command: FarmCommand, silentOnInvalidPlotState: Bool = false) -> Result<CommandOutcome, GameError> {
        let now = clock.now()
        currentTime = now

        let outcome = GameEngine.apply(command, to: &state, catalog: catalog, now: now)
        switch outcome {
        case .success(let result):
            advanceOnboardingIfNeeded(for: result.events, now: now)
            scene.sync(state: state, catalog: catalog, now: now)
            scene.playEffects(for: result.events, state: state, catalog: catalog)
            handleSuccessFeedback(events: result.events, command: command)

            if requiresImmediatePersist(command: command, events: result.events) {
                persistNow()
            } else {
                scheduleDebouncedAutoSave()
            }
            return .success(result)

        case .failure(let error):
            if !(silentOnInvalidPlotState && error == .invalidPlotState) {
                CozyHaptics.warning()
                CozyAudioService.shared.play(.error)
                showToast(error.message(for: state.player.language), isError: true)
            }
            return .failure(error)
        }
    }

    private func advanceOnboardingIfNeeded(for events: [GameEvent], now: Date) {
        let current = state.player.ftueStep
        guard OnboardingGuide.isActive(ftueStep: current) else { return }

        var targetStep: Int?
        for event in events {
            switch event {
            case .cropPlanted where current == 0:
                targetStep = max(targetStep ?? 0, 1)
            case .cropWatered where current <= 1:
                targetStep = max(targetStep ?? 0, 2)
            case .cropHarvested where current <= 2:
                targetStep = max(targetStep ?? 0, 3)
            case .itemSold, .orderDelivered, .mainQuestClaimed:
                if current == 3 {
                    targetStep = max(targetStep ?? 0, 4)
                }
            default:
                break
            }
        }

        if let targetStep, targetStep > current {
            _ = GameEngine.apply(.advanceFTUE(step: targetStep), to: &state, catalog: catalog, now: now)
        }
    }

    // MARK: - Scene Interaction Coordinator

    public func handleSceneInteraction(_ event: SceneInteractionEvent) {
        switch event {
        case .tappedPlot(let plotId):
            handlePlotTap(plotId: plotId)

        case .sweptPlot(let plotId, let tool):
            handlePlotSweep(plotId: plotId, tool: tool)

        case .tappedPen(let penId):
            if activeTool == .buildMode {
                CozyHaptics.lightTap()
                CozyAudioService.shared.play(.tap)
                buildModeSelectedPenId = penId
                buildModeSelectedBuildingId = nil
                buildModeSelectedPlacedId = nil
                buildModeCatalogDecorationId = nil
                buildModePreviewOrigin = nil
                scene.hideBuildPreview()
                return
            }
            clearSelections()
            CozyHaptics.lightTap()
            CozyAudioService.shared.play(.tap)
            selectedPenId = penId

        case .tappedBuilding(let buildingId):
            if activeTool == .buildMode {
                CozyHaptics.lightTap()
                CozyAudioService.shared.play(.tap)
                buildModeSelectedBuildingId = buildingId
                buildModeSelectedPenId = nil
                buildModeSelectedPlacedId = nil
                buildModeCatalogDecorationId = nil
                buildModePreviewOrigin = nil
                scene.hideBuildPreview()
                return
            }
            clearSelections()
            CozyHaptics.lightTap()
            CozyAudioService.shared.play(.tap)
            selectedBuildingId = buildingId

        case .tappedTile(let coord):
            handleTilePlacementOrDismiss(coord: coord)

        case .tappedLandmark(let landmark):
            clearSelections()
            CozyHaptics.lightTap()
            CozyAudioService.shared.play(.tap)
            switch landmark {
            case .farmhouse:
                settingsOpenSignal += 1
            case .orderBoard, .marketStall:
                marketOpenSignal += 1
            case .storageBarn:
                storageOpenSignal += 1
            }

        case .tappedCompanionPet(let petId):
            clearSelections()
            _ = dispatch(.petCompanion(petId: petId))

        case .tappedObstacle(let obstacleId):
            handleObstacleTap(obstacleId: obstacleId)

        case .tappedDecoration(let instanceId):
            if activeTool == .buildMode, let placed = state.world.decorations[instanceId] {
                CozyHaptics.lightTap()
                CozyAudioService.shared.play(.tap)
                buildModeSelectedPlacedId = instanceId
                buildModeSelectedBuildingId = nil
                buildModeSelectedPenId = nil
                buildModeCatalogDecorationId = nil
                buildModePreviewRotation = placed.rotation
                buildModePreviewOrigin = nil
                scene.hideBuildPreview()
            }

        case .tappedLockedZone(let zoneId):
            clearSelections()
            CozyHaptics.lightTap()
            CozyAudioService.shared.play(.tap)
            if let zone = catalog.landZone(id: zoneId) {
                let lang = state.player.language
                let zoneName = zone.name.text(for: lang)
                showToast(
                    lang == .vi
                        ? "Khu đất \(zoneName) • Mở từ Cấp \(zone.unlockLevel) (\(zone.costCoins) Xu)"
                        : "\(zoneName) • Unlocks at Lv \(zone.unlockLevel) (\(zone.costCoins) Coins)",
                    isError: false
                )
            }
            expansionOpenSignal += 1
        }
    }

    private func handleObstacleTap(obstacleId: UUID) {
        guard let obs = state.world.naturalObstacles[obstacleId] else { return }
        let lang = state.player.language
        switch activeTool {
        case .axe:
            if obs.kind.requiredTool == .axe {
                _ = dispatch(.clearObstacle(obstacleId: obstacleId, tool: .axe))
            } else {
                showToast(lang == .vi ? "Hãy dùng Cuốc Chim để đập đá lớn!" : "Use the Pickaxe to break boulders!", isError: true)
            }
        case .pickaxe:
            if obs.kind.requiredTool == .pickaxe {
                _ = dispatch(.clearObstacle(obstacleId: obstacleId, tool: .pickaxe))
            } else {
                showToast(lang == .vi ? "Hãy dùng Rìu để dọn bụi cây & gỗ!" : "Use the Axe to chop bushes & logs!", isError: true)
            }
        default:
            let toolName = obs.kind.requiredTool == .pickaxe
                ? (lang == .vi ? "Cuốc Chim" : "Pickaxe")
                : (lang == .vi ? "Rìu" : "Axe")
            showToast(
                lang == .vi ? "Chọn \(toolName) để dọn chướng ngại vật này!" : "Select the \(toolName) tool to clear this obstacle!",
                isError: false
            )
        }
    }

    private func handleTilePlacementOrDismiss(coord: GridCoord) {
        switch activeTool {
        case .hoe:
            let res = dispatch(.tillTile(at: coord))
            if case .success = res {
                CozyHaptics.success()
                if state.world.availablePlotsToPlace == 0 {
                    activeTool = .inspect
                }
            }

        case .placeNewPlot:
            let res = dispatch(.placeNewPlot(at: coord))
            if case .success = res {
                CozyHaptics.success()
                if state.world.availablePlotsToPlace == 0 {
                    activeTool = .inspect
                }
            }

        case .placeAnimalPen(let animalId):
            let res = dispatch(.buildAnimalPen(animalId: animalId, origin: coord))
            if case .success = res {
                CozyHaptics.success()
                activeTool = .inspect
            }

        case .placeProductionBuilding(let buildingId):
            let res = dispatch(.buildProductionBuilding(buildingId: buildingId, origin: coord))
            if case .success = res {
                CozyHaptics.success()
                activeTool = .inspect
            }

        case .placeDecoration(let decorationId):
            let res = dispatch(.placeDecoration(decorationId: decorationId, origin: coord))
            if case .success = res {
                CozyHaptics.success()
                if state.storage.storedDecorations[decorationId, default: 0] == 0 {
                    activeTool = .inspect
                }
            }

        case .buildMode:
            if buildModeCatalogDecorationId != nil
                || buildModeSelectedPlacedId != nil
                || buildModeSelectedBuildingId != nil
                || buildModeSelectedPenId != nil {
                CozyHaptics.lightTap()
                refreshBuildPreview(at: coord)
            }

        default:
            clearSelections()
        }
    }

    private func handlePlotTap(plotId: UUID) {
        guard let plot = state.world.plots[plotId] else { return }

        switch activeTool {
        case .inspect:
            switch plot.stage {
            case .readyToHarvest:
                dispatch(.harvestPlot(plotId: plotId))
                clearSelections()
            case .planted:
                dispatch(.waterPlot(plotId: plotId))
                clearSelections()
            case .emptySoil, .growing:
                CozyHaptics.lightTap()
                CozyAudioService.shared.play(.tap)
                clearSelections()
                selectedPlotId = plotId
            }

        case .plant(let cropId):
            let res = dispatch(.plantCrop(plotId: plotId, cropId: cropId))
            if case .failure(.insufficientItems) = res {
                activeTool = .inspect
            }

        case .water:
            dispatch(.waterPlot(plotId: plotId))

        case .harvest:
            dispatch(.harvestPlot(plotId: plotId))

        case .shovel:
            _ = dispatch(.untillPlot(plotId: plotId))

        case .hoe, .axe, .pickaxe, .buildMode, .placeNewPlot, .placeAnimalPen, .placeProductionBuilding, .placeDecoration:
            break
        }
    }

    private func handlePlotSweep(plotId: UUID, tool: FarmInteractionTool) {
        guard let plot = state.world.plots[plotId] else { return }

        switch tool {
        case .plant(let cropId):
            guard plot.stage == .emptySoil else { return }
            let res = dispatch(.plantCrop(plotId: plotId, cropId: cropId), silentOnInvalidPlotState: true)
            if case .failure(.insufficientItems) = res {
                activeTool = .inspect
            }

        case .water:
            guard case .planted = plot.stage else { return }
            dispatch(.waterPlot(plotId: plotId), silentOnInvalidPlotState: true)

        case .harvest:
            guard case .readyToHarvest = plot.stage else { return }
            dispatch(.harvestPlot(plotId: plotId), silentOnInvalidPlotState: true)

        default:
            break
        }
    }

    private func handleSuccessFeedback(events: [GameEvent], command: FarmCommand) {
        let lang = state.player.language
        var playedSound: CozySoundEffect?

        for event in events {
            switch event {
            case .cropPlanted, .tileTilled:
                CozyHaptics.lightTap()
                playedSound = playedSound ?? .plant
            case .plotUntilled, .obstacleCleared:
                CozyHaptics.success()
                playedSound = playedSound ?? .buildThud
            case .cropWatered:
                CozyHaptics.lightTap()
                playedSound = playedSound ?? .water
            case .cropHarvested, .animalProductCollected, .productionCollected:
                CozyHaptics.success()
                playedSound = playedSound ?? .harvest
            case .itemSold, .orderDelivered, .mainQuestClaimed, .dailyMissionClaimed, .dailyBonusClaimed, .dailyRewardClaimed, .purchaseGranted, .rewardedAdClaimed:
                CozyHaptics.success()
                playedSound = .coin
            case .animalFed, .petAdopted, .companionPetSelected, .companionPetted:
                CozyHaptics.success()
                playedSound = playedSound ?? .animalHappy
            case .penBuilt, .productionBuildingBuilt, .decorationPlaced, .storageUpgraded:
                CozyHaptics.success()
                playedSound = playedSound ?? .buildThud
            case .zoneUnlocked:
                CozyHaptics.success()
                playedSound = .unlockFanfare
            case .recipeEnqueued:
                CozyHaptics.success()
                playedSound = playedSound ?? .craft
            case .leveledUp(let newLevel, let coins, let gems, let plots):
                CozyHaptics.success()
                playedSound = .levelUp
                let plotBonus = plots > 0 ? (lang == .vi ? ", +\(plots) Ô Đất" : ", +\(plots) Plots") : ""
                let msg = lang == .vi
                    ? "Lên Cấp \(newLevel)! +\(coins) Xu, +\(gems) Kim Cương\(plotBonus)"
                    : "Level \(newLevel)! +\(coins) Coins, +\(gems) Gems\(plotBonus)"
                showToast(msg, isError: false)
            default:
                break
            }
        }

        if let sound = playedSound {
            CozyAudioService.shared.play(sound)
        } else if case .renameFarm = command {
            CozyHaptics.success()
            CozyAudioService.shared.play(.tap)
            showToast(lang == .vi ? "Đã đổi tên nông trại!" : "Farm renamed!", isError: false)
        }

        if case .plantCrop(let plotId, _) = command, selectedPlotId == plotId {
            selectedPlotId = nil
        } else if case .harvestPlot(let plotId) = command, selectedPlotId == plotId {
            selectedPlotId = nil
        }
    }

    private func showToast(_ message: String, isError: Bool) {
        toastMessage = message
        toastIsError = isError
        toastDismissTask?.cancel()
        toastDismissTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.4))
            guard !Task.isCancelled else { return }
            self?.toastMessage = nil
        }
    }

    // MARK: - #if DEBUG Isolated Tester Mode Sandbox

    #if DEBUG
    private static let testerSnapshotDefaultsKey = "happyfarm.debug.savedTestStateJSON"

    public var testerTimeScale: Double { controllableClock.speedMultiplier }
    public var isTesterTimePaused: Bool { controllableClock.isPaused }
    public var hasSavedTesterState: Bool {
        UserDefaults.standard.data(forKey: Self.testerSnapshotDefaultsKey) != nil
    }

    public func setTesterSandbox(enabled: Bool) {
        guard enabled != isTesterSandboxActive else { return }
        let isVi = state.player.language == .vi
        if enabled {
            persistNow()
            stashedProductionState = state
            isTesterSandboxActive = true
            controllableClock.resetToRealtime()
            showToast(
                isVi ? "Đã bật Sandbox Test (save thật được bảo vệ)" : "Tester Sandbox ON (real save protected)",
                isError: false
            )
        } else {
            isTesterSandboxActive = false
            controllableClock.resetToRealtime()
            if let restored = stashedProductionState {
                state = restored
                stashedProductionState = nil
            }
            let now = clock.now()
            currentTime = now
            scene.sync(state: state, catalog: catalog, now: now)
            showToast(
                isVi ? "Đã tắt Sandbox Test (khôi phục save thật)" : "Tester Sandbox OFF (real save restored)",
                isError: false
            )
        }
    }

    public func runTesterAction(_ mutation: (inout FarmState, GameCatalog, Date) -> Void) {
        if !isTesterSandboxActive {
            setTesterSandbox(enabled: true)
        }
        let now = clock.now()
        mutation(&state, catalog, now)
        currentTime = now
        scene.sync(state: state, catalog: catalog, now: now)
    }

    public func setTesterTimeScale(_ multiplier: Double) {
        if !isTesterSandboxActive { setTesterSandbox(enabled: true) }
        controllableClock.setSpeedMultiplier(multiplier)
    }

    public func toggleTesterTimePause() {
        if !isTesterSandboxActive { setTesterSandbox(enabled: true) }
        controllableClock.setPaused(!controllableClock.isPaused)
    }

    public func updateTesterDebugOptions(_ options: SceneDebugOverlayOptions) {
        testerDebugOptions = options
        scene.setDebugOverlayOptions(options)
    }

    public func saveCurrentTesterState() {
        if !isTesterSandboxActive { setTesterSandbox(enabled: true) }
        let isVi = state.player.language == .vi
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(state) {
            UserDefaults.standard.set(data, forKey: Self.testerSnapshotDefaultsKey)
            showToast(
                isVi ? "Đã lưu trạng thái Test (tách biệt khỏi save thật)" : "Saved current test state (isolated from production save)",
                isError: false
            )
        }
    }

    public func loadSavedTesterState() {
        let isVi = state.player.language == .vi
        guard let data = UserDefaults.standard.data(forKey: Self.testerSnapshotDefaultsKey) else {
            showToast(isVi ? "Chưa có bản lưu Test nào" : "No saved test snapshot yet", isError: true)
            return
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let loaded = try? decoder.decode(FarmState.self, from: data) {
            if !isTesterSandboxActive { setTesterSandbox(enabled: true) }
            state = loaded
            let now = clock.now()
            currentTime = now
            scene.sync(state: state, catalog: catalog, now: now)
            showToast(isVi ? "Đã tải lại trạng thái Test đã lưu" : "Loaded saved test state", isError: false)
        }
    }

    public func resetTesterSandboxData() {
        UserDefaults.standard.removeObject(forKey: Self.testerSnapshotDefaultsKey)
        if !isTesterSandboxActive { setTesterSandbox(enabled: true) }
        let isVi = state.player.language == .vi
        let now = clock.now()
        state = InitialFarmStateFactory.makeInitialState(
            catalog: catalog,
            now: now,
            language: state.player.language
        )
        scene.sync(state: state, catalog: catalog, now: now)
        scene.centerCameraOnFarm(catalog: catalog)
        showToast(isVi ? "Đã đặt lại Sandbox Test về Cấp 1" : "Test sandbox reset to Level 1", isError: false)
    }

    public func restoreDefaultGameState() {
        setTesterSandbox(enabled: false)
        resetFarm()
    }

    public func forceTesterWeather(_ weather: FarmWeather) {
        let lang = state.player.language
        preferences.environmentEffectsEnabled = true
        preferences.weatherEffectsEnabled = true
        preferences.autoWeatherEnabled = false
        preferences.manualWeather = weather
        syncEnvironmentFromPreferences()
        if weather == .storm && preferences.ambientSoundEnabled && preferences.rainSoundEnabled {
            CozyAudioService.shared.play(.thunder)
        } else {
            CozyAudioService.shared.play(.atmosphereShift)
        }
        let name = weather.localizedTitle(language: lang)
        showToast(lang == .vi ? "Đã ép thời tiết: \(name)" : "Forced Weather: \(name)", isError: false)
    }

    public func forceTesterTimeOfDay(_ time: FarmTimeOfDay) {
        let lang = state.player.language
        preferences.environmentEffectsEnabled = true
        preferences.autoDayNightEnabled = false
        preferences.manualTimeOfDay = time
        syncEnvironmentFromPreferences()
        CozyAudioService.shared.play(.atmosphereShift)
        let name = time.localizedTitle(language: lang)
        showToast(lang == .vi ? "Đã ép thời gian: \(name)" : "Forced Time: \(name)", isError: false)
    }

    public func testWeatherTransitions() {
        let isVi = state.player.language == .vi
        preferences.environmentEffectsEnabled = true
        preferences.weatherEffectsEnabled = true
        preferences.autoWeatherEnabled = false
        scene.environmentEffectsEnabled = true
        scene.atmosphere.weatherEffectsEnabled = true
        scene.atmosphere.startWeatherTransitionDemo()
        preferences.syncAudioAmbience(activeWeather: scene.atmosphere.weather)
        showToast(
            isVi ? "Đang chạy thử chuyển cảnh 7 kiểu thời tiết!" : "Testing live weather transitions across all 7 states!",
            isError: false
        )
    }

    public func testAutomaticWeatherCycle() {
        let lang = state.player.language
        preferences.environmentEffectsEnabled = true
        preferences.weatherEffectsEnabled = true
        preferences.autoWeatherEnabled = true
        scene.environmentEffectsEnabled = true
        scene.atmosphere.weatherEffectsEnabled = true
        scene.atmosphere.autoWeatherEnabled = true
        let next = scene.atmosphere.advanceAutomaticWeatherCycle()
        preferences.syncAudioAmbience(activeWeather: next)
        let name = next.localizedTitle(language: lang)
        showToast(
            lang == .vi ? "Chu kỳ thời tiết tự động → \(name)" : "Auto Weather Cycle -> \(name)",
            isError: false
        )
    }

    public func resetTesterWeatherToDefault() {
        let isVi = state.player.language == .vi
        let now = clock.now()
        preferences.resetEnvironmentToDefault(now: now)
        scene.atmosphere.resetToDefaultAtmosphere(now: now)
        syncEnvironmentFromPreferences()
        showToast(
            isVi ? "Đã đặt lại Thời tiết & Bầu không khí mặc định" : "Weather & Atmosphere reset to default",
            isError: false
        )
    }

    public func triggerTesterCompanionAITest() {
        let dest = scene.projection.gridToWorld(GridCoord(x: 19, y: 18))
        scene.farmerNode.walkTo(dest)
        scene.callCompanionToFarmer()
    }

    public func testerDebugReport() -> String {
        let base = TesterEngine.exportDebugSummary(state: state, catalog: catalog, now: currentTime)
        return """
        \(base)
        Weather: \(scene.atmosphere.weather.rawValue) (Auto: \(scene.atmosphere.autoWeatherEnabled), Intensity: \(scene.atmosphere.weatherIntensity.rawValue))
        TimeOfDay: \(scene.atmosphere.timeOfDay.rawValue) (Auto: \(scene.atmosphere.autoDayNightEnabled))
        """
    }
    #endif
}

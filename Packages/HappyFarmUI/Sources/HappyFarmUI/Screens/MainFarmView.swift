import HappyFarmCore
import HappyFarmMonetization
import HappyFarmSpriteKit
import SwiftUI

public struct MainFarmView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    public let state: FarmState
    public let catalog: GameCatalog
    public let scene: FarmScene
    public let now: Date
    public let activeTool: FarmInteractionTool
    public let selectedPlotId: UUID?
    public let selectedPenId: UUID?
    public let selectedBuildingId: UUID?
    public let storageOpenSignal: Int
    public let marketOpenSignal: Int
    public let settingsOpenSignal: Int
    public let expansionOpenSignal: Int
    public let offlineSummary: OfflineProgressSummary?
    public let preferences: FarmPreferences
    public let storeManager: StoreKitManager
    public let toastMessage: String?
    public let toastIsError: Bool

    public let onSelectTool: (FarmInteractionTool) -> Void
    public let onDispatch: (FarmCommand) -> Void
    public let onOpenBuilding: (UUID) -> Void
    public let onDismissSelection: () -> Void
    public let onRecenterCamera: () -> Void
    public let onSaveNow: () -> Void
    public let onResetFarm: () -> Void
    public let onDismissOfflineSummary: () -> Void
    public let onPurchaseProduct: (FarmProductID) -> Void
    public let onRestorePurchases: () -> Void
    public let onWatchRewardedAd: (RewardedAdBonusKind) -> Void

    // Phase 6 & 7: Build Mode & Landscape Camera / Tester Mode hooks
    public let buildModeCatalogDecorationId: String?
    public let buildModeSelectedPlacedId: UUID?
    public let buildModeSelectedBuildingId: UUID?
    public let buildModeSelectedPenId: UUID?
    public let buildModePreviewOrigin: GridCoord?
    public let buildModePreviewRotation: Int
    public let buildModePreviewValid: Bool
    public let onEnterBuildMode: () -> Void
    public let onSelectBuildDecoration: (String) -> Void
    public let onRotateBuildSelection: () -> Void
    public let onConfirmBuildPreview: () -> Void
    public let onRemoveSelectedBuildDecoration: () -> Void
    public let onDemolishSelectedBuildStructure: () -> Void
    public let onExitBuildMode: () -> Void
    public let onApplyEnvironment: ((FarmTimeOfDay, FarmWeather, FarmWeatherIntensity, Bool, Bool, Bool) -> Void)?
    public let onRestorePreviousWeather: (() -> Void)?
    public let isTesterSandboxActive: Bool
    public let onOpenTesterMode: (() -> Void)?

    @State private var showSeedShop = false
    @State private var showAnimalShop = false
    @State private var showFactoryDirectory = false
    @State private var showStorage = false
    @State private var showInventory = false
    @State private var showMarket = false
    @State private var showQuests = false
    @State private var showDailyRewards = false
    @State private var showExpansion = false
    @State private var showPets = false
    @State private var showSettings = false
    @State private var showGemShop = false
    @State private var isLeftDockExpanded = true
    @State private var isRightDockExpanded = true
    @State private var isFollowingCamera = false

    public init(
        state: FarmState,
        catalog: GameCatalog,
        scene: FarmScene,
        now: Date,
        activeTool: FarmInteractionTool,
        selectedPlotId: UUID?,
        selectedPenId: UUID?,
        selectedBuildingId: UUID?,
        storageOpenSignal: Int = 0,
        marketOpenSignal: Int = 0,
        settingsOpenSignal: Int = 0,
        expansionOpenSignal: Int = 0,
        offlineSummary: OfflineProgressSummary? = nil,
        preferences: FarmPreferences,
        storeManager: StoreKitManager,
        toastMessage: String?,
        toastIsError: Bool,
        onSelectTool: @escaping (FarmInteractionTool) -> Void,
        onDispatch: @escaping (FarmCommand) -> Void,
        onOpenBuilding: @escaping (UUID) -> Void,
        onDismissSelection: @escaping () -> Void,
        onRecenterCamera: @escaping () -> Void,
        onSaveNow: @escaping () -> Void = {},
        onResetFarm: @escaping () -> Void = {},
        onDismissOfflineSummary: @escaping () -> Void = {},
        onPurchaseProduct: @escaping (FarmProductID) -> Void = { _ in },
        onRestorePurchases: @escaping () -> Void = {},
        onWatchRewardedAd: @escaping (RewardedAdBonusKind) -> Void = { _ in },
        buildModeCatalogDecorationId: String? = nil,
        buildModeSelectedPlacedId: UUID? = nil,
        buildModeSelectedBuildingId: UUID? = nil,
        buildModeSelectedPenId: UUID? = nil,
        buildModePreviewOrigin: GridCoord? = nil,
        buildModePreviewRotation: Int = 0,
        buildModePreviewValid: Bool = false,
        onEnterBuildMode: @escaping () -> Void = {},
        onSelectBuildDecoration: @escaping (String) -> Void = { _ in },
        onRotateBuildSelection: @escaping () -> Void = {},
        onConfirmBuildPreview: @escaping () -> Void = {},
        onRemoveSelectedBuildDecoration: @escaping () -> Void = {},
        onDemolishSelectedBuildStructure: @escaping () -> Void = {},
        onExitBuildMode: @escaping () -> Void = {},
        onApplyEnvironment: ((FarmTimeOfDay, FarmWeather, FarmWeatherIntensity, Bool, Bool, Bool) -> Void)? = nil,
        onRestorePreviousWeather: (() -> Void)? = nil,
        isTesterSandboxActive: Bool = false,
        onOpenTesterMode: (() -> Void)? = nil
    ) {
        self.state = state
        self.catalog = catalog
        self.scene = scene
        self.now = now
        self.activeTool = activeTool
        self.selectedPlotId = selectedPlotId
        self.selectedPenId = selectedPenId
        self.selectedBuildingId = selectedBuildingId
        self.storageOpenSignal = storageOpenSignal
        self.marketOpenSignal = marketOpenSignal
        self.settingsOpenSignal = settingsOpenSignal
        self.expansionOpenSignal = expansionOpenSignal
        self.offlineSummary = offlineSummary
        self.preferences = preferences
        self.storeManager = storeManager
        self.toastMessage = toastMessage
        self.toastIsError = toastIsError
        self.onSelectTool = onSelectTool
        self.onDispatch = onDispatch
        self.onOpenBuilding = onOpenBuilding
        self.onDismissSelection = onDismissSelection
        self.onRecenterCamera = onRecenterCamera
        self.onSaveNow = onSaveNow
        self.onResetFarm = onResetFarm
        self.onDismissOfflineSummary = onDismissOfflineSummary
        self.onPurchaseProduct = onPurchaseProduct
        self.onRestorePurchases = onRestorePurchases
        self.onWatchRewardedAd = onWatchRewardedAd
        self.buildModeCatalogDecorationId = buildModeCatalogDecorationId
        self.buildModeSelectedPlacedId = buildModeSelectedPlacedId
        self.buildModeSelectedBuildingId = buildModeSelectedBuildingId
        self.buildModeSelectedPenId = buildModeSelectedPenId
        self.buildModePreviewOrigin = buildModePreviewOrigin
        self.buildModePreviewRotation = buildModePreviewRotation
        self.buildModePreviewValid = buildModePreviewValid
        self.onEnterBuildMode = onEnterBuildMode
        self.onSelectBuildDecoration = onSelectBuildDecoration
        self.onRotateBuildSelection = onRotateBuildSelection
        self.onConfirmBuildPreview = onConfirmBuildPreview
        self.onRemoveSelectedBuildDecoration = onRemoveSelectedBuildDecoration
        self.onDemolishSelectedBuildStructure = onDemolishSelectedBuildStructure
        self.onExitBuildMode = onExitBuildMode
        self.onApplyEnvironment = onApplyEnvironment
        self.onRestorePreviousWeather = onRestorePreviousWeather
        self.isTesterSandboxActive = isTesterSandboxActive
        self.onOpenTesterMode = onOpenTesterMode
    }

    private var language: AppLanguage { state.player.language }
    private var isRegularWidth: Bool { horizontalSizeClass == .regular }
    private var sideButtonSize: CGFloat { isRegularWidth ? 50 : 44 }
    private var bottomHeroSize: CGFloat { isRegularWidth ? 58 : 48 }

    private var plotsNeedingWater: Int {
        state.world.plots.values.reduce(into: 0) { count, plot in
            if case .planted = plot.stage { count += 1 }
        }
    }

    private var plotsReadyToHarvest: Int {
        state.world.plots.values.reduce(into: 0) { count, plot in
            if case .readyToHarvest = plot.stage { count += 1 }
        }
    }

    private var readyProductionCount: Int {
        state.world.buildings.values.reduce(into: 0) { $0 += $1.completedOutputs.count }
    }

    private var readyAnimalCount: Int {
        state.world.pens.values.reduce(into: 0) { total, pen in
            total += pen.animals.filter { $0.status == .readyToCollect }.count
        }
    }

    private var deliverableOrderCount: Int {
        state.orders.orders.filter { order in
            if let cd = order.cooldownUntil, cd > now { return false }
            return !order.requirements.isEmpty && order.requirements.allSatisfy {
                state.storage.quantity(of: $0.itemId) >= $0.quantity
            }
        }.count
    }

    private var claimableQuestCount: Int {
        var total = 0
        if let activeId = state.quests.activeMainQuestId,
           let quest = catalog.mainQuest(id: activeId),
           state.quests.activeMainQuestProgress >= quest.objective.targetCount {
            total += 1
        }
        for mission in state.quests.dailyMissions where !mission.claimed {
            if let template = catalog.dailyMissionTemplate(id: mission.templateId),
               mission.progress >= template.objective.targetCount {
                total += 1
            }
        }
        if !state.quests.dailyBonusClaimed && !state.quests.dailyMissions.isEmpty && state.quests.dailyMissions.allSatisfy({ $0.claimed }) {
            total += 1
        }
        return total
    }

    private var dailyRewardBadge: Int {
        QuestEngine.canClaimDailyReward(state: state, now: now) ? 1 : 0
    }

    private var xpFraction: Double {
        guard let lv = catalog.level(state.player.level), lv.xpRequiredForNext > 0 else { return 1.0 }
        return min(1.0, Double(state.player.xp) / Double(lv.xpRequiredForNext))
    }

    private var buildingSheetBinding: Binding<Bool> {
        Binding(
            get: {
                if let id = selectedBuildingId {
                    return state.world.buildings[id] != nil
                }
                return false
            },
            set: { isPresented in
                if !isPresented { onDismissSelection() }
            }
        )
    }

    public var body: some View {
        ZStack {
            FarmCanvasView(scene: scene, activeTool: activeTool)
                .ignoresSafeArea()

            VStack(spacing: 6) {
                topHUD

                HStack(alignment: .top) {
                    if activeTool.isPlacementTool && activeTool != .buildMode {
                        placementBanner
                            .transition(.move(edge: .top).combined(with: .opacity))
                    } else if let toastMessage {
                        CozyToastBanner(message: toastMessage, isError: toastIsError)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    } else if OnboardingGuide.isActive(ftueStep: state.player.ftueStep) {
                        OnboardingOverlay(
                            step: state.player.ftueStep,
                            language: language,
                            onSelectTool: onSelectTool,
                            onOpenQuests: { showQuests = true },
                            onOpenMarket: { showMarket = true },
                            onAdvanceStep: { nextStep in
                                onDispatch(.advanceFTUE(step: nextStep))
                            }
                        )
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    Spacer()
                }
                .padding(.horizontal, isRegularWidth ? 16 : 8)

                Spacer(minLength: 0)

                HStack(alignment: .center) {
                    HStack(alignment: .center, spacing: 6) {
                        if isLeftDockExpanded {
                            VStack(spacing: 7) {
                                GlossyHeroButton(
                                    title: language == .vi ? "Nhiệm vụ" : "Quests",
                                    artName: "fx_sparkle",
                                    palette: .honeyAmber,
                                    size: sideButtonSize,
                                    badgeCount: claimableQuestCount
                                ) {
                                    showQuests = true
                                }

                                GlossyHeroButton(
                                    title: language == .vi ? "Quà" : "Daily",
                                    artName: "ui_gem",
                                    palette: .gemViolet,
                                    size: sideButtonSize,
                                    badgeCount: dailyRewardBadge
                                ) {
                                    showDailyRewards = true
                                }

                                GlossyHeroButton(
                                    title: language == .vi ? "Thú cưng" : "Pets",
                                    artName: state.pets.activePetId ?? "pet_corgi",
                                    palette: .skyBlue,
                                    size: sideButtonSize
                                ) {
                                    showPets = true
                                }
                            }
                            .transition(.move(edge: .leading).combined(with: .opacity))
                        }

                        dockToggleTab(isExpanded: isLeftDockExpanded, isLeft: true) {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                isLeftDockExpanded.toggle()
                            }
                        }
                    }
                    .padding(.leading, isRegularWidth ? 14 : 6)

                    Spacer()

                    HStack(alignment: .center, spacing: 6) {
                        dockToggleTab(isExpanded: isRightDockExpanded, isLeft: false) {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                isRightDockExpanded.toggle()
                            }
                        }

                        if isRightDockExpanded {
                            VStack(spacing: 7) {
                                GlossyHeroButton(
                                    title: language == .vi ? "Túi" : "Bag",
                                    artName: "ui_seed_pouch",
                                    palette: .skyBlue,
                                    size: sideButtonSize
                                ) {
                                    showInventory = true
                                }

                                GlossyHeroButton(
                                    title: language == .vi ? "Kho" : "Barn",
                                    artName: "ui_barn",
                                    palette: .honeyAmber,
                                    size: sideButtonSize
                                ) {
                                    showStorage = true
                                }

                                GlossyHeroButton(
                                    title: language == .vi ? "Chợ" : "Market",
                                    artName: "landmark_order_truck",
                                    palette: .leafGreen,
                                    size: sideButtonSize,
                                    badgeCount: deliverableOrderCount
                                ) {
                                    showMarket = true
                                }

                                GlossyHeroButton(
                                    title: language == .vi ? "Mở đất" : "Expand",
                                    artName: "prop_oak_tree",
                                    palette: .leafGreen,
                                    size: sideButtonSize
                                ) {
                                    showExpansion = true
                                }
                            }
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                        }
                    }
                    .padding(.trailing, isRegularWidth ? 14 : 6)
                }

                if let selectedPlotId, let plot = state.world.plots[selectedPlotId] {
                    PlotInspectorCard(
                        plot: plot,
                        state: state,
                        catalog: catalog,
                        now: now,
                        onPlant: { cropId in
                            onDispatch(.plantCrop(plotId: plot.id, cropId: cropId))
                        },
                        onWater: {
                            onDispatch(.waterPlot(plotId: plot.id))
                        },
                        onHarvest: {
                            onDispatch(.harvestPlot(plotId: plot.id))
                        },
                        onSpeedUp: {
                            onDispatch(.speedUpPlot(plotId: plot.id))
                        },
                        onOpenSeedShop: {
                            showSeedShop = true
                        },
                        onDismiss: onDismissSelection
                    )
                    .frame(maxWidth: 480)
                    .padding(.horizontal)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if let selectedPenId, let pen = state.world.pens[selectedPenId] {
                    PenInspectorCard(
                        pen: pen,
                        state: state,
                        catalog: catalog,
                        now: now,
                        onFeedAll: {
                            onDispatch(.feedAllHungryAnimals(penId: pen.id))
                        },
                        onCollectAll: {
                            onDispatch(.collectAllAnimalProducts(penId: pen.id))
                        },
                        onBuyAnimal: {
                            onDispatch(.buyAnimal(penId: pen.id))
                        },
                        onUpgradePen: {
                            onDispatch(.upgradeAnimalPen(penId: pen.id))
                        },
                        onPetPen: {
                            scene.petAnimalsInPen(penId: pen.id)
                        },
                        onDismiss: onDismissSelection
                    )
                    .frame(maxWidth: 480)
                    .padding(.horizontal)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                if activeTool == .buildMode {
                    BuildModeBar(
                        state: state,
                        catalog: catalog,
                        selectedDecorationIdToPlace: buildModeCatalogDecorationId,
                        selectedPlacedDecorationId: buildModeSelectedPlacedId,
                        selectedPlacedBuildingId: buildModeSelectedBuildingId,
                        selectedPlacedPenId: buildModeSelectedPenId,
                        previewOrigin: buildModePreviewOrigin,
                        previewRotation: buildModePreviewRotation,
                        isPreviewValid: buildModePreviewValid,
                        onSelectCatalogDecoration: onSelectBuildDecoration,
                        onBuyDecoration: { decoId in
                            onDispatch(.buyDecoration(decorationId: decoId))
                        },
                        onRotate: onRotateBuildSelection,
                        onConfirm: onConfirmBuildPreview,
                        onRemoveSelected: onRemoveSelectedBuildDecoration,
                        onDemolishSelectedStructure: onDemolishSelectedBuildStructure,
                        onCancel: onExitBuildMode
                    )
                    .padding(.horizontal, isRegularWidth ? 20 : 10)
                    .padding(.bottom, 4)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    cozyBottomHUD
                        .frame(maxWidth: isRegularWidth ? 960 : .infinity)
                }
            }
            .padding(.top, 6)
            .padding(.bottom, 4)
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: selectedPlotId)
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: selectedPenId)
            .animation(.easeInOut(duration: 0.22), value: toastMessage)
            .animation(.easeInOut(duration: 0.22), value: activeTool)
            .animation(.easeInOut(duration: 0.25), value: state.player.ftueStep)

            if let offlineSummary {
                WelcomeBackBanner(
                    summary: offlineSummary,
                    language: language,
                    onDismiss: onDismissOfflineSummary
                )
                .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }
        }
        .animation(.easeInOut(duration: 0.24), value: offlineSummary)
        .onChange(of: storageOpenSignal) { _, newValue in
            if newValue > 0 { showStorage = true }
        }
        .onChange(of: marketOpenSignal) { _, newValue in
            if newValue > 0 { showMarket = true }
        }
        .onChange(of: settingsOpenSignal) { _, newValue in
            if newValue > 0 { showSettings = true }
        }
        .onChange(of: expansionOpenSignal) { _, newValue in
            if newValue > 0 { showExpansion = true }
        }
        .onChange(of: preferences.environmentEffectsEnabled) { _, enabled in
            scene.environmentEffectsEnabled = enabled
        }
        .onAppear {
            scene.environmentEffectsEnabled = preferences.environmentEffectsEnabled
        }
        .sheet(isPresented: $showSeedShop) {
            SeedShopSheet(
                state: state,
                catalog: catalog,
                onBuySeed: { cropId, qty in
                    onDispatch(.buySeed(cropId: cropId, quantity: qty))
                },
                onClose: { showSeedShop = false }
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showAnimalShop) {
            AnimalShopSheet(
                state: state,
                catalog: catalog,
                onStartPlacePen: { animalId in
                    showAnimalShop = false
                    onSelectTool(.placeAnimalPen(animalId: animalId))
                },
                onBuyAnimal: { penId in
                    onDispatch(.buyAnimal(penId: penId))
                },
                onUpgradePen: { penId in
                    onDispatch(.upgradeAnimalPen(penId: penId))
                },
                onClose: { showAnimalShop = false }
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showFactoryDirectory) {
            FactoryDirectorySheet(
                state: state,
                catalog: catalog,
                onStartPlaceBuilding: { buildingId in
                    showFactoryDirectory = false
                    onSelectTool(.placeProductionBuilding(buildingId: buildingId))
                },
                onOpenBuilding: { instanceId in
                    showFactoryDirectory = false
                    onOpenBuilding(instanceId)
                },
                onClose: { showFactoryDirectory = false }
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showStorage) {
            StorageSheet(
                state: state,
                catalog: catalog,
                onSellItem: { itemId, qty in
                    onDispatch(.sellItemDirectly(itemId: itemId, quantity: qty))
                },
                onUpgradeStorage: { bucket in
                    onDispatch(.upgradeStorage(bucket: bucket))
                },
                onClose: { showStorage = false }
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showInventory) {
            InventorySheet(
                state: state,
                catalog: catalog,
                onSelectPlantSeed: { cropId in
                    showInventory = false
                    onSelectTool(.plant(cropId: cropId))
                },
                onOpenSeedShop: {
                    showInventory = false
                    showSeedShop = true
                },
                onStartPlaceDecoration: { decoId in
                    showInventory = false
                    onSelectTool(.placeDecoration(decorationId: decoId))
                },
                onRemovePlacedDecoration: { instanceId in
                    onDispatch(.removePlacedDecoration(instanceId: instanceId))
                },
                onOpenExpansionShop: {
                    showInventory = false
                    showExpansion = true
                },
                onClose: { showInventory = false }
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showMarket) {
            MarketSheet(
                state: state,
                catalog: catalog,
                now: now,
                onDeliverOrder: { orderId in
                    onDispatch(.deliverOrder(orderId: orderId))
                },
                onTrashOrder: { orderId in
                    onDispatch(.trashOrder(orderId: orderId))
                },
                onSellDirectly: { itemId, qty in
                    onDispatch(.sellItemDirectly(itemId: itemId, quantity: qty))
                },
                onClose: { showMarket = false }
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showQuests) {
            QuestBoardSheet(
                state: state,
                catalog: catalog,
                onClaimMainQuest: {
                    onDispatch(.claimMainQuest)
                },
                onClaimDailyMission: { missionId in
                    onDispatch(.claimDailyMission(missionId: missionId))
                },
                onClaimDailyBonus: {
                    onDispatch(.claimDailyCompletionBonus)
                },
                onClose: { showQuests = false }
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showDailyRewards) {
            DailyRewardsSheet(
                state: state,
                catalog: catalog,
                now: now,
                onClaim: {
                    onDispatch(.claimDailyReward)
                },
                onClose: { showDailyRewards = false }
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showExpansion) {
            ExpansionAndDecorSheet(
                state: state,
                catalog: catalog,
                onUnlockZone: { zoneId in
                    onDispatch(.unlockLandZone(zoneId: zoneId))
                },
                onBuyExtraPlot: {
                    onDispatch(.buyExtraPlotPermit)
                },
                onBuyDecoration: { decoId in
                    onDispatch(.buyDecoration(decorationId: decoId))
                },
                onStartPlaceDecoration: { decoId in
                    showExpansion = false
                    onEnterBuildMode()
                    onSelectBuildDecoration(decoId)
                },
                onClose: { showExpansion = false }
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showPets) {
            PetCompanionSheet(
                state: state,
                catalog: catalog,
                onAdoptPet: { petId in
                    onDispatch(.adoptPet(petId: petId))
                },
                onSelectCompanion: { petId in
                    onDispatch(.selectCompanionPet(petId: petId))
                },
                onDeselectCompanion: {
                    onDispatch(.deselectCompanionPet)
                },
                onPetCompanion: { petId in
                    onDispatch(.petCompanion(petId: petId))
                },
                onCallCompanion: {
                    scene.callCompanionToFarmer()
                },
                onClose: { showPets = false }
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet(
                state: state,
                catalog: catalog,
                preferences: preferences,
                onRenameFarm: { newName in
                    onDispatch(.renameFarm(newName))
                },
                onSetLanguage: { lang in
                    onDispatch(.setLanguage(lang))
                },
                onSaveNow: onSaveNow,
                onRestorePurchases: onRestorePurchases,
                onResetFarm: onResetFarm,
                onClose: { showSettings = false },
                currentTimeOfDay: scene.atmosphere.timeOfDay,
                currentWeather: scene.atmosphere.weather,
                isAutoAtmosphere: scene.atmosphere.autoDayNightEnabled,
                onSetAtmosphere: { timeOfDay, weather, autoSync in
                    scene.setAtmosphere(timeOfDay: timeOfDay, weather: weather, autoSync: autoSync)
                },
                onApplyEnvironment: onApplyEnvironment,
                onRestorePreviousWeather: onRestorePreviousWeather,
                onOpenTesterMode: onOpenTesterMode
            )
            .presentationDetents([.large])
        }
        .sheet(isPresented: $showGemShop) {
            GemShopSheet(
                state: state,
                now: now,
                storeManager: storeManager,
                onPurchaseProduct: onPurchaseProduct,
                onRestorePurchases: onRestorePurchases,
                onWatchRewardedAd: onWatchRewardedAd,
                onClose: { showGemShop = false }
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: buildingSheetBinding) {
            if let buildingId = selectedBuildingId, let building = state.world.buildings[buildingId] {
                ProductionBuildingSheet(
                    building: building,
                    state: state,
                    catalog: catalog,
                    now: now,
                    onEnqueue: { recipeId in
                        onDispatch(.enqueueRecipe(buildingInstanceId: building.id, recipeId: recipeId))
                    },
                    onCollect: {
                        onDispatch(.collectProductionOutput(buildingInstanceId: building.id))
                    },
                    onSpeedUp: {
                        onDispatch(.speedUpProduction(buildingInstanceId: building.id))
                    },
                    onUnlockSlot: {
                        onDispatch(.unlockProductionQueueSlot(buildingInstanceId: building.id))
                    },
                    onUpgrade: {
                        onDispatch(.upgradeProductionBuilding(buildingInstanceId: building.id))
                    },
                    onClose: onDismissSelection
                )
                .presentationDetents([.medium, .large])
            }
        }
    }

    private func compactCreamCircleButton(artName: String, action: @escaping () -> Void) -> some View {
        Button {
            CozyHaptics.lightTap()
            CozyAudioService.shared.play(.tap)
            action()
        } label: {
            ZStack {
                Circle()
                    .fill(Color(hex: "#B98B56"))
                    .offset(y: 2.5)
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "#FFF8E7"), Color(hex: "#F2DFB4")],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(Circle().stroke(Color(hex: "#5A3825"), lineWidth: 2))
                FarmArtImage(name: artName, size: isRegularWidth ? 30 : 26)
            }
            .frame(width: isRegularWidth ? 46 : 42, height: isRegularWidth ? 46 : 42)
        }
        .buttonStyle(CozyPressButtonStyle())
    }

    private func dockToggleTab(isExpanded: Bool, isLeft: Bool, action: @escaping () -> Void) -> some View {
        Button {
            CozyHaptics.lightTap()
            action()
        } label: {
            Text(isLeft ? (isExpanded ? "‹" : "›") : (isExpanded ? "›" : "‹"))
                .font(.system(size: 14, weight: .black, design: .rounded))
                .foregroundStyle(Color(hex: "#5A3825"))
                .frame(width: 22, height: 42)
                .background(Color(hex: "#FFF8E7").opacity(0.88))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(Color(hex: "#5A3825").opacity(0.65), lineWidth: 1.4))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Top Landscape Minimalist HUD

    private var topHUD: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    CozyHaptics.lightTap()
                    CozyAudioService.shared.play(.tap)
                    showSettings = true
                } label: {
                    HStack(spacing: 7) {
                        ZStack(alignment: .bottomTrailing) {
                            Circle()
                                .fill(Color(hex: "#F6E2B3"))
                                .frame(width: 34, height: 34)
                                .overlay(Circle().stroke(Color(hex: "#5A3825"), lineWidth: 1.8))
                            FarmArtImage(name: "char_boy", size: 30)
                                .clipShape(Circle())
                                .frame(width: 34, height: 34)
                            Text("\(state.player.level)")
                                .font(.system(size: 10, weight: .black, design: .rounded))
                                .foregroundStyle(Color(hex: "#5A3825"))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(Color(hex: "#FFE074"))
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(Color(hex: "#5A3825"), lineWidth: 1.2))
                                .offset(x: 4, y: 2)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            Text(state.player.farmName)
                                .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(Color(hex: "#5A3825"))
                                .lineLimit(1)

                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(Color(hex: "#DFC89E"))
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [Color(hex: "#8CE063"), Color(hex: "#52AA3B")],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .frame(width: max(8, geo.size.width * xpFraction))
                                }
                            }
                            .frame(width: isRegularWidth ? 110 : 88, height: 7)
                        }
                    }
                    .padding(.leading, 6)
                    .padding(.trailing, 12)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: "#FFF9E8"), Color(hex: "#F5E4BE")],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .overlay(Capsule().stroke(Color(hex: "#6B4326").opacity(0.75), lineWidth: 1.6))
                    )
                }
                .buttonStyle(CozyPressButtonStyle())

                CozyResourcePill(artName: "ui_coin", value: "\(state.player.coins)")

                Button {
                    CozyHaptics.lightTap()
                    CozyAudioService.shared.play(.tap)
                    showGemShop = true
                } label: {
                    CozyResourcePill(artName: "ui_gem", value: "\(state.player.gems)")
                }
                .buttonStyle(CozyPressButtonStyle())
            }

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                Button {
                    CozyHaptics.lightTap()
                    scene.toggleCameraFollow()
                    isFollowingCamera = scene.isCameraFollowingPlayer
                } label: {
                    Text(isFollowingCamera ? (language == .vi ? "Theo NV" : "Follow") : (language == .vi ? "Tự do" : "Free"))
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundStyle(isFollowingCamera ? .white : Color(hex: "#5A3825"))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(isFollowingCamera ? Color(hex: "#52AA3B") : Color(hex: "#FFF8E7"))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color(hex: "#5A3825"), lineWidth: 1.6))
                }
                .buttonStyle(CozyPressButtonStyle())

                compactCreamCircleButton(artName: "ui_recenter") {
                    isFollowingCamera = false
                    scene.isCameraFollowingPlayer = false
                    onRecenterCamera()
                }

                compactCreamCircleButton(artName: "ui_hammer") {
                    showSettings = true
                }

                Button {
                    CozyHaptics.lightTap()
                    CozyAudioService.shared.play(.tap)
                    onDispatch(.setLanguage(language == .vi ? .en : .vi))
                } label: {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: "#FFE074"), Color(hex: "#F2A127")],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .overlay(Circle().stroke(Color(hex: "#5A3825"), lineWidth: 1.6))
                        Text(language == .vi ? "VI" : "EN")
                            .font(.system(size: 10.5, weight: .black, design: .rounded))
                            .foregroundStyle(Color(hex: "#5A3825"))
                    }
                    .frame(width: 34, height: 34)
                }
                .buttonStyle(CozyPressButtonStyle())

                #if DEBUG
                if preferences.testerModeEnabled, let onOpenTesterMode {
                    Button {
                        CozyHaptics.lightTap()
                        onOpenTesterMode()
                    } label: {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(isTesterSandboxActive ? Color(hex: "#7CFC00") : Color(hex: "#FFE074"))
                                .frame(width: 7, height: 7)
                            Text(language == .vi ? "CHẾ ĐỘ TEST" : "TEST MODE")
                                .font(.system(size: 10, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: "#D64550"), Color(hex: "#A82834")],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color(hex: "#5A3825"), lineWidth: 1.6))
                        .shadow(color: Color.black.opacity(0.22), radius: 3, x: 0, y: 1.5)
                    }
                    .buttonStyle(CozyPressButtonStyle())
                }
                #endif
            }
        }
        .padding(.horizontal, isRegularWidth ? 16 : 8)
        .padding(.top, 2)
    }

    // MARK: - Bottom Cozy Game Bar

    private var cozyBottomHUD: some View {
        HStack(alignment: .bottom, spacing: isRegularWidth ? 12 : 8) {
            GlossyHeroButton(
                title: language == .vi ? "Hạt" : "Seeds",
                artName: "ui_seed_pouch",
                palette: .skyBlue,
                size: bottomHeroSize + 2
            ) {
                showSeedShop = true
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .bottom, spacing: isRegularWidth ? 12 : 8) {
                    WoodenPedestalItem(
                        artName: "ui_tool_hoe",
                        countText: language == .vi ? "Cuốc" : "Hoe",
                        isSelected: activeTool == .hoe,
                        badgeCount: state.world.availablePlotsToPlace
                    ) {
                        onSelectTool(activeTool == .hoe ? .inspect : .hoe)
                    }

                    WoodenPedestalItem(
                        artName: "ui_water_can",
                        countText: language == .vi ? "Tưới" : "Water",
                        isSelected: activeTool == .water,
                        badgeCount: plotsNeedingWater
                    ) {
                        onSelectTool(activeTool == .water ? .inspect : .water)
                    }

                    WoodenPedestalItem(
                        artName: "ui_harvest_basket",
                        countText: language == .vi ? "Thu" : "Harvest",
                        isSelected: activeTool == .harvest,
                        badgeCount: plotsReadyToHarvest
                    ) {
                        onSelectTool(activeTool == .harvest ? .inspect : .harvest)
                    }

                    WoodenPedestalItem(
                        artName: "ui_tool_axe",
                        countText: language == .vi ? "Rìu" : "Axe",
                        isSelected: activeTool == .axe
                    ) {
                        onSelectTool(activeTool == .axe ? .inspect : .axe)
                    }

                    WoodenPedestalItem(
                        artName: "ui_tool_pickaxe",
                        countText: language == .vi ? "C.Chim" : "Pick",
                        isSelected: activeTool == .pickaxe
                    ) {
                        onSelectTool(activeTool == .pickaxe ? .inspect : .pickaxe)
                    }

                    WoodenPedestalItem(
                        artName: "ui_tool_shovel",
                        countText: language == .vi ? "Xẻng" : "Shovel",
                        isSelected: activeTool == .shovel
                    ) {
                        onSelectTool(activeTool == .shovel ? .inspect : .shovel)
                    }

                    ForEach(catalog.crops.filter { state.player.level >= $0.unlockLevel }) { crop in
                        let qty = state.storage.quantity(of: crop.seedItemId)
                        let isSelected = activeTool == .plant(cropId: crop.id)
                        WoodenPedestalItem(
                            artName: FarmArtCatalog.cropSpriteName(cropId: crop.id),
                            countText: "×\(qty)",
                            isSelected: isSelected,
                            isDimmed: qty == 0
                        ) {
                            if qty > 0 {
                                onSelectTool(isSelected ? .inspect : .plant(cropId: crop.id))
                            } else {
                                showSeedShop = true
                            }
                        }
                    }
                }
                .padding(.horizontal, 4)
                .padding(.top, 8)
            }

            GlossyHeroButton(
                title: language == .vi ? "Xây" : "Build",
                artName: "ui_hammer",
                palette: .leafGreen,
                size: bottomHeroSize
            ) {
                onEnterBuildMode()
            }

            GlossyHeroButton(
                title: language == .vi ? "Thú" : "Animals",
                artName: "ui_chick",
                palette: .honeyAmber,
                size: bottomHeroSize,
                badgeCount: readyAnimalCount
            ) {
                showAnimalShop = true
            }

            GlossyHeroButton(
                title: language == .vi ? "Xưởng" : "Craft",
                artName: "ui_craft",
                palette: .honeyAmber,
                size: bottomHeroSize,
                badgeCount: readyProductionCount
            ) {
                showFactoryDirectory = true
            }
        }
        .padding(.horizontal, isRegularWidth ? 20 : 10)
        .padding(.bottom, 6)
    }

    private var placementBanner: some View {
        HStack(spacing: 10) {
            FarmArtImage(name: "ui_hammer", size: 20)
            Text(placementHintText)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(CozyTheme.espressoOutline)
            CozyGlossyActionButton(title: language == .vi ? "Hủy" : "Cancel", palette: .softCoral) {
                onSelectTool(.inspect)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(CozyTheme.vanillaCream.opacity(0.97))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(CozyTheme.honeyAmber, lineWidth: 2.2))
        .shadow(color: CozyTheme.espressoOutline.opacity(0.2), radius: 6, y: 3)
    }

    private var placementHintText: String {
        switch activeTool {
        case .placeNewPlot:
            return language == .vi ? "Chạm ô sáng để đặt Ô Đất mới" : "Tap a highlighted tile to place Plot"
        case .placeAnimalPen(let animalId):
            let name = catalog.animal(id: animalId)?.penName.text(for: language) ?? animalId
            return language == .vi ? "Chạm ô sáng để xây \(name)" : "Tap highlighted tile to build \(name)"
        case .placeProductionBuilding(let buildingId):
            let name = catalog.building(id: buildingId)?.name.text(for: language) ?? buildingId
            return language == .vi ? "Chạm ô sáng để xây \(name)" : "Tap highlighted tile to build \(name)"
        case .placeDecoration(let decoId):
            let name = catalog.decoration(id: decoId)?.name.text(for: language) ?? decoId
            return language == .vi ? "Chạm ô sáng để đặt \(name)" : "Tap highlighted tile to place \(name)"
        default:
            return ""
        }
    }
}

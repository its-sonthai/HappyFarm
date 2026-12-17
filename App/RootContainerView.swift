import HappyFarmCore
import HappyFarmUI
import SwiftUI

struct RootContainerView: View {
    @Environment(\.scenePhase) private var scenePhase
    let store: GameStore
    #if DEBUG
    @State private var showTesterMode = false
    #endif

    var body: some View {
        MainFarmView(
            state: store.state,
            catalog: store.catalog,
            scene: store.scene,
            now: store.currentTime,
            activeTool: store.activeTool,
            selectedPlotId: store.selectedPlotId,
            selectedPenId: store.selectedPenId,
            selectedBuildingId: store.selectedBuildingId,
            storageOpenSignal: store.storageOpenSignal,
            marketOpenSignal: store.marketOpenSignal,
            settingsOpenSignal: store.settingsOpenSignal,
            expansionOpenSignal: store.expansionOpenSignal,
            offlineSummary: store.offlineSummary,
            preferences: store.preferences,
            storeManager: store.storeManager,
            toastMessage: store.toastMessage,
            toastIsError: store.toastIsError,
            onSelectTool: { tool in
                store.activeTool = tool
            },
            onDispatch: { command in
                store.dispatch(command)
            },
            onOpenBuilding: { instanceId in
                store.openBuilding(instanceId)
            },
            onDismissSelection: {
                store.clearSelections()
            },
            onRecenterCamera: {
                store.recenterCamera()
            },
            onSaveNow: {
                store.persistNow()
            },
            onResetFarm: {
                store.resetFarm()
            },
            onDismissOfflineSummary: {
                store.dismissOfflineSummary()
            },
            onPurchaseProduct: { productId in
                store.purchaseProduct(productId)
            },
            onRestorePurchases: {
                store.restorePurchases()
            },
            onWatchRewardedAd: { kind in
                store.watchRewardedAd(for: kind)
            },
            buildModeCatalogDecorationId: store.buildModeCatalogDecorationId,
            buildModeSelectedPlacedId: store.buildModeSelectedPlacedId,
            buildModeSelectedBuildingId: store.buildModeSelectedBuildingId,
            buildModeSelectedPenId: store.buildModeSelectedPenId,
            buildModePreviewOrigin: store.buildModePreviewOrigin,
            buildModePreviewRotation: store.buildModePreviewRotation,
            buildModePreviewValid: store.buildModePreviewValid,
            onEnterBuildMode: {
                store.enterBuildMode()
            },
            onSelectBuildDecoration: { decoId in
                store.selectBuildCatalogDecoration(decoId)
            },
            onRotateBuildSelection: {
                store.rotateBuildSelection()
            },
            onConfirmBuildPreview: {
                store.confirmBuildPreview()
            },
            onRemoveSelectedBuildDecoration: {
                store.removeSelectedBuildDecoration()
            },
            onDemolishSelectedBuildStructure: {
                store.demolishSelectedBuildStructure()
            },
            onExitBuildMode: {
                store.exitBuildMode()
            },
            onApplyEnvironment: { timeOfDay, weather, intensity, autoDayNight, autoWeather, weatherFX in
                store.applyEnvironmentSettings(
                    timeOfDay: timeOfDay,
                    weather: weather,
                    intensity: intensity,
                    autoDayNight: autoDayNight,
                    autoWeather: autoWeather,
                    weatherEffectsEnabled: weatherFX
                )
            },
            onRestorePreviousWeather: {
                store.restorePreviousWeather()
            },
            isTesterSandboxActive: testerSandboxFlag,
            onOpenTesterMode: testerOpenHandler
        )
        .preferredColorScheme(.light)
        #if DEBUG
        .sheet(isPresented: $showTesterMode) {
            TesterModeSheet(
                state: store.state,
                catalog: store.catalog,
                isSandboxActive: store.isTesterSandboxActive,
                timeScale: store.testerTimeScale,
                isTimePaused: store.isTesterTimePaused,
                currentWeather: store.scene.atmosphere.weather,
                currentTimeOfDay: store.scene.atmosphere.timeOfDay,
                debugOptions: store.testerDebugOptions,
                debugReport: store.testerDebugReport(),
                hasSavedTestState: store.hasSavedTesterState,
                onToggleSandbox: { store.setTesterSandbox(enabled: $0) },
                onAddLevels: { delta in
                    store.runTesterAction { s, c, _ in TesterEngine.addLevels(delta, to: &s, catalog: c) }
                },
                onSetLevel: { lv in
                    store.runTesterAction { s, c, _ in TesterEngine.setLevel(lv, to: &s, catalog: c) }
                },
                onUnlockAllLevels: {
                    store.runTesterAction { s, c, _ in TesterEngine.unlockAllLevels(state: &s, catalog: c) }
                },
                onUnlockAllBuildings: {
                    store.runTesterAction { s, c, _ in TesterEngine.unlockAllBuildings(state: &s, catalog: c) }
                },
                onUnlockAllCrops: {
                    store.runTesterAction { s, c, _ in TesterEngine.unlockAllCrops(state: &s, catalog: c) }
                },
                onUnlockAllAnimals: {
                    store.runTesterAction { s, c, _ in TesterEngine.unlockAllAnimals(state: &s, catalog: c) }
                },
                onUnlockAllContent: {
                    store.runTesterAction { s, c, _ in TesterEngine.unlockAllContent(state: &s, catalog: c) }
                },
                onAddCoins: { amt in
                    store.runTesterAction { s, _, _ in TesterEngine.addCoins(amt, to: &s) }
                },
                onAddGems: { amt in
                    store.runTesterAction { s, _, _ in TesterEngine.addGems(amt, to: &s) }
                },
                onAddAllSeeds: {
                    store.runTesterAction { s, c, _ in TesterEngine.addAllSeeds(to: &s, catalog: c) }
                },
                onAddAllMaterials: {
                    store.runTesterAction { s, c, _ in TesterEngine.addAllMaterials(to: &s, catalog: c) }
                },
                onAddAllProducts: {
                    store.runTesterAction { s, c, _ in TesterEngine.addAllProducts(to: &s, catalog: c) }
                },
                onFillInventory: {
                    store.runTesterAction { s, c, _ in TesterEngine.fillInventory(state: &s, catalog: c) }
                },
                onSetTimeScale: { store.setTesterTimeScale($0) },
                onTogglePauseTime: { store.toggleTesterTimePause() },
                onInstantCrops: {
                    store.runTesterAction { s, _, _ in TesterEngine.instantCropGrowth(state: &s) }
                },
                onInstantProduction: {
                    store.runTesterAction { s, c, _ in TesterEngine.instantProduction(state: &s, catalog: c) }
                },
                onCompleteAllTimers: {
                    store.runTesterAction { s, c, _ in TesterEngine.completeAllTimers(state: &s, catalog: c) }
                },
                onUnlockAllLand: {
                    store.runTesterAction { s, c, _ in TesterEngine.unlockAllLand(state: &s, catalog: c) }
                },
                onResetLand: {
                    store.runTesterAction { s, c, now in TesterEngine.resetLand(state: &s, catalog: c, now: now) }
                },
                onFillTerrain: {
                    store.runTesterAction { s, c, _ in TesterEngine.fillTerrainWithTilledPlots(state: &s, catalog: c) }
                },
                onClearObstacles: {
                    store.runTesterAction { s, _, _ in TesterEngine.clearAllObstacles(state: &s) }
                },
                onEnableBuildMode: { store.enterBuildMode() },
                onUpdateDebugOptions: { store.updateTesterDebugOptions($0) },
                onForceWeather: { weather in
                    store.forceTesterWeather(weather)
                },
                onForceTimeOfDay: { tod in
                    store.forceTesterTimeOfDay(tod)
                },
                onTestWeatherTransitions: {
                    store.testWeatherTransitions()
                },
                onTestAutoWeatherCycle: {
                    store.testAutomaticWeatherCycle()
                },
                onResetWeather: {
                    store.resetTesterWeatherToDefault()
                },
                onSpawnAllAnimals: {
                    store.runTesterAction { s, c, _ in TesterEngine.spawnAllAnimals(state: &s, catalog: c) }
                },
                onUnlockAllPets: {
                    store.runTesterAction { s, c, _ in TesterEngine.unlockAllPets(state: &s, catalog: c) }
                },
                onForceCropStage: { stage in
                    store.runTesterAction { s, c, now in TesterEngine.forceAllCrops(to: stage, now: now, state: &s, catalog: c) }
                },
                onCompleteQuest: {
                    store.runTesterAction { s, c, _ in TesterEngine.completeCurrentQuest(state: &s, catalog: c) }
                },
                onResetDailyMissions: {
                    store.runTesterAction { s, c, now in TesterEngine.resetDailyMissions(state: &s, catalog: c, now: now) }
                },
                onTriggerRewards: {
                    store.runTesterAction { s, c, _ in TesterEngine.triggerBonusRewards(state: &s, catalog: c) }
                },
                onTestCompanionAI: { store.triggerTesterCompanionAITest() },
                onSaveTestState: { store.saveCurrentTesterState() },
                onLoadTestState: { store.loadSavedTesterState() },
                onResetTestData: { store.resetTesterSandboxData() },
                onRestoreDefaultState: { store.restoreDefaultGameState() },
                onClose: { showTesterMode = false }
            )
            .presentationDetents([.large])
        }
        #endif
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            store.onSceneBecameActive()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { break }
                store.tickNow()
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .inactive || newPhase == .background {
                store.onSceneEnteredBackground()
            }
        }
    }

    private var testerSandboxFlag: Bool {
        #if DEBUG
        return store.isTesterSandboxActive
        #else
        return false
        #endif
    }

    private var testerOpenHandler: (() -> Void)? {
        #if DEBUG
        return { showTesterMode = true }
        #else
        return nil
        #endif
    }
}

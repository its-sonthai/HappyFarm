import HappyFarmUI
import SwiftUI

struct RootContainerView: View {
    @Environment(\.scenePhase) private var scenePhase
    let store: GameStore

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
            onExitBuildMode: {
                store.exitBuildMode()
            }
        )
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
}

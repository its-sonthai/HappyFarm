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
            }
        )
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            store.scene.isPaused = false
            store.tickNow()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { break }
                store.tickNow()
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .inactive || newPhase == .background {
                store.scene.isPaused = true
                store.persistNow()
            }
        }
    }
}

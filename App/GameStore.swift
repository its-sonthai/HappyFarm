import CoreGraphics
import Foundation
import HappyFarmCore
import HappyFarmPersistence
import HappyFarmSpriteKit
import HappyFarmUI
import Observation

@MainActor
@Observable
public final class GameStore {
    public let catalog: GameCatalog
    public private(set) var state: FarmState
    public private(set) var currentTime: Date
    public var activeTool: FarmInteractionTool = .inspect {
        didSet {
            scene.activeTool = activeTool
            if activeTool != .inspect {
                selectedPlotId = nil
            }
        }
    }
    public var selectedPlotId: UUID?
    public private(set) var toastMessage: String?
    public private(set) var toastIsError: Bool = false

    public let scene: FarmScene

    private let repository: FarmRepository
    private let clock: GameClock
    private var toastDismissTask: Task<Void, Never>?

    public init(
        catalog: GameCatalog,
        repository: FarmRepository = InMemoryFarmRepository(),
        clock: GameClock = SystemGameClock()
    ) {
        self.catalog = catalog
        self.repository = repository
        self.clock = clock

        let now = clock.now()
        self.currentTime = now

        if var loaded = try? repository.load() {
            GameEngine.tick(state: &loaded, catalog: catalog, now: now)
            self.state = loaded
        } else {
            self.state = InitialFarmStateFactory.makeInitialState(
                catalog: catalog,
                now: now,
                language: AppLanguage.systemDefault()
            )
        }

        self.scene = FarmScene(size: CGSize(width: 390, height: 844))
        self.scene.sync(state: self.state, catalog: self.catalog, now: now)
        self.scene.onInteraction = { [weak self] event in
            self?.handleSceneInteraction(event)
        }
    }

    // MARK: - Simulation Loop

    public func tickNow() {
        let now = clock.now()
        currentTime = now
        GameEngine.tick(state: &state, catalog: catalog, now: now)
        scene.sync(state: state, catalog: catalog, now: now)
    }

    public func recenterCamera() {
        scene.centerCameraOnFarm(catalog: catalog)
    }

    public func persistNow() {
        let now = clock.now()
        state.timestamps.lastSavedAt = now
        try? repository.save(state, at: now)
    }

    // MARK: - Command Dispatch

    @discardableResult
    public func dispatch(_ command: FarmCommand, silentOnInvalidPlotState: Bool = false) -> Result<CommandOutcome, GameError> {
        let now = clock.now()
        currentTime = now

        let outcome = GameEngine.apply(command, to: &state, catalog: catalog, now: now)
        switch outcome {
        case .success(let result):
            scene.sync(state: state, catalog: catalog, now: now)
            scene.playEffects(for: result.events, state: state, catalog: catalog)
            handleSuccessFeedback(events: result.events, command: command)
            return .success(result)

        case .failure(let error):
            if !(silentOnInvalidPlotState && error == .invalidPlotState) {
                CozyHaptics.warning()
                showToast(error.message(for: state.player.language), isError: true)
            }
            return .failure(error)
        }
    }

    // MARK: - Scene Interaction Coordinator

    public func handleSceneInteraction(_ event: SceneInteractionEvent) {
        switch event {
        case .tappedPlot(let plotId):
            handlePlotTap(plotId: plotId)

        case .sweptPlot(let plotId, let tool):
            handlePlotSweep(plotId: plotId, tool: tool)

        case .tappedTile(let coord):
            if activeTool == .placeNewPlot {
                let res = dispatch(.placeNewPlot(at: coord))
                if case .success = res {
                    CozyHaptics.success()
                    if state.world.availablePlotsToPlace == 0 {
                        activeTool = .inspect
                    }
                }
            } else {
                selectedPlotId = nil
            }

        case .tappedLandmark(let landmark):
            selectedPlotId = nil
            let lang = state.player.language
            switch landmark {
            case .farmhouse:
                showToast(
                    lang == .vi ? "Nhà Chính — \(state.player.farmName)" : "Farmhouse — \(state.player.farmName)",
                    isError: false
                )
            case .orderBoard:
                showToast(
                    lang == .vi ? "Bảng Đơn Hàng Làng — Sẵn sàng đón dân làng!" : "Village Order Board — Welcome to \(state.player.farmName)!",
                    isError: false
                )
            }
        }
    }

    private func handlePlotTap(plotId: UUID) {
        guard let plot = state.world.plots[plotId] else { return }

        switch activeTool {
        case .inspect:
            switch plot.stage {
            case .readyToHarvest:
                dispatch(.harvestPlot(plotId: plotId))
                selectedPlotId = nil
            case .planted:
                dispatch(.waterPlot(plotId: plotId))
                selectedPlotId = nil
            case .emptySoil, .growing:
                CozyHaptics.lightTap()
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

        case .placeNewPlot:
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

        case .inspect, .placeNewPlot:
            break
        }
    }

    private func handleSuccessFeedback(events: [GameEvent], command: FarmCommand) {
        let lang = state.player.language

        for event in events {
            switch event {
            case .cropPlanted:
                CozyHaptics.lightTap()
            case .cropWatered:
                CozyHaptics.lightTap()
            case .cropHarvested:
                CozyHaptics.success()
            case .leveledUp(let newLevel, let coins, let gems, let plots):
                CozyHaptics.success()
                let plotBonus = plots > 0 ? (lang == .vi ? ", +\(plots) Ô Đất" : ", +\(plots) Plots") : ""
                let msg = lang == .vi
                    ? "Lên Cấp \(newLevel)! +\(coins) Xu, +\(gems) 💎\(plotBonus)"
                    : "Level \(newLevel)! +\(coins) Coins, +\(gems) 💎\(plotBonus)"
                showToast(msg, isError: false)
            default:
                break
            }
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
}

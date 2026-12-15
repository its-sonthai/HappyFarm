import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit

public final class FarmScene: SKScene {
    public let projection = IsometricProjection(tileWidth: 96, tileHeight: 48)
    public var onInteraction: (@MainActor (SceneInteractionEvent) -> Void)?
    public var activeTool: FarmInteractionTool = .inspect {
        didSet {
            updatePlacementOverlayVisibility()
        }
    }

    private let terrainLayer = SKNode()
    private let landmarkLayer = SKNode()
    private let placementHighlightLayer = SKNode()
    private let plotLayer = SKNode()
    private let fxLayer = SKNode()
    private let cameraNode = SKCameraNode()

    private var plotNodes: [UUID: PlotNode] = [:]
    private var plotIdByCoord: [GridCoord: UUID] = [:]
    private var lastUnlockedZonesSignature: Set<String> = []
    private var lastLanguage: AppLanguage = .vi
    private var hasBuiltTerrain = false
    private var hasCenteredCamera = false
    private var sweptPlotIds: Set<UUID> = []

    private var currentState: FarmState?
    private var currentCatalog: GameCatalog?

    private let minCameraScale: CGFloat = 0.55
    private let maxCameraScale: CGFloat = 1.95

    public override init(size: CGSize) {
        super.init(size: size)
        self.scaleMode = .resizeFill
        self.backgroundColor = SKColor(happyFarmHex: "#76A84E")

        addChild(terrainLayer)
        addChild(placementHighlightLayer)
        addChild(landmarkLayer)
        addChild(plotLayer)
        addChild(fxLayer)

        camera = cameraNode
        addChild(cameraNode)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Differential Sync

    public func sync(state: FarmState, catalog: GameCatalog, now: Date) {
        currentState = state
        currentCatalog = catalog

        let needsTerrainRebuild = !hasBuiltTerrain
            || lastUnlockedZonesSignature != state.world.unlockedZoneIds
            || lastLanguage != state.player.language

        if needsTerrainRebuild {
            rebuildTerrainAndLandmarks(state: state, catalog: catalog)
            lastUnlockedZonesSignature = state.world.unlockedZoneIds
            lastLanguage = state.player.language
            hasBuiltTerrain = true
        }

        // Remove stale plot nodes
        let currentPlotIds = Set(state.world.plots.keys)
        for (existingId, node) in plotNodes where !currentPlotIds.contains(existingId) {
            node.removeFromParent()
            plotNodes.removeValue(forKey: existingId)
        }

        // Rebuild coordinate lookup & differentially update plots
        var nextCoordMap: [GridCoord: UUID] = [:]
        nextCoordMap.reserveCapacity(state.world.plots.count)

        for (plotId, plot) in state.world.plots {
            nextCoordMap[plot.coord] = plotId
            let node: PlotNode
            if let existing = plotNodes[plotId] {
                node = existing
            } else {
                let created = PlotNode(plotId: plotId, projection: projection)
                plotLayer.addChild(created)
                plotNodes[plotId] = created
                node = created
            }
            node.position = projection.gridToWorld(plot.coord)
            node.zPosition = projection.zPosition(for: plot.coord, layer: .farmPlot)
            node.sync(with: plot, catalog: catalog, now: now)
        }
        plotIdByCoord = nextCoordMap

        if activeTool == .placeNewPlot {
            rebuildPlacementHighlights()
        }

        if !hasCenteredCamera {
            centerCameraOnFarm(catalog: catalog)
            hasCenteredCamera = true
        }
    }

    public func centerCameraOnFarm(catalog: GameCatalog) {
        let starter = catalog.world.startingUnlockedRect
        let centerCoord = GridCoord(
            x: starter.x + starter.width / 2,
            y: starter.y + starter.height / 2
        )
        cameraNode.position = projection.gridToWorld(centerCoord)
        cameraNode.setScale(1.05)
    }

    // MARK: - Camera Controls

    public func panCamera(byViewDelta delta: CGPoint) {
        let scale = cameraNode.xScale
        let nextX = cameraNode.position.x - delta.x * scale
        let nextY = cameraNode.position.y + delta.y * scale
        cameraNode.position = clampedCameraPosition(CGPoint(x: nextX, y: nextY))
    }

    public func zoomCamera(byPinchScale factor: CGFloat) {
        guard factor > 0 else { return }
        let target = min(maxCameraScale, max(minCameraScale, cameraNode.xScale / factor))
        cameraNode.setScale(target)
        cameraNode.position = clampedCameraPosition(cameraNode.position)
    }

    private func clampedCameraPosition(_ candidate: CGPoint) -> CGPoint {
        guard let catalog = currentCatalog else { return candidate }
        let topCorner = projection.gridToWorld(GridCoord(x: 0, y: 0))
        let bottomCorner = projection.gridToWorld(GridCoord(x: catalog.world.gridWidth, y: catalog.world.gridHeight))
        let leftCorner = projection.gridToWorld(GridCoord(x: 0, y: catalog.world.gridHeight))
        let rightCorner = projection.gridToWorld(GridCoord(x: catalog.world.gridWidth, y: 0))

        let clampedX = min(rightCorner.x * 0.72, max(leftCorner.x * 0.72, candidate.x))
        let clampedY = min(topCorner.y - 120, max(bottomCorner.y + 120, candidate.y))
        return CGPoint(x: clampedX, y: clampedY)
    }

    // MARK: - Touch & Sweep Interaction

    public func plotId(atScenePoint point: CGPoint) -> UUID? {
        let coord = projection.worldToGrid(point)
        return plotIdByCoord[coord]
    }

    public func resetSweepSession() {
        sweptPlotIds.removeAll()
    }

    public func handleTap(atScenePoint point: CGPoint) {
        let coord = projection.worldToGrid(point)

        if activeTool == .placeNewPlot {
            onInteraction?(.tappedTile(coord))
            return
        }

        if let plotId = plotIdByCoord[coord] {
            onInteraction?(.tappedPlot(plotId))
            return
        }

        if let catalog = currentCatalog {
            if catalog.world.farmhouseRect.contains(coord) {
                onInteraction?(.tappedLandmark(.farmhouse))
                return
            }
            if catalog.world.orderBoardRect.contains(coord) {
                onInteraction?(.tappedLandmark(.orderBoard))
                return
            }
        }

        onInteraction?(.tappedTile(coord))
    }

    public func handleSweep(atScenePoint point: CGPoint) {
        guard activeTool.supportsSweepGesture else { return }
        let coord = projection.worldToGrid(point)
        guard let plotId = plotIdByCoord[coord], !sweptPlotIds.contains(plotId) else {
            return
        }
        sweptPlotIds.insert(plotId)
        onInteraction?(.sweptPlot(plotId, tool: activeTool))
    }

    // MARK: - FX Triggers

    public func playEffects(for events: [GameEvent], state: FarmState, catalog: GameCatalog) {
        for event in events {
            switch event {
            case .cropPlanted(let plotId, _, _):
                if let plot = state.world.plots[plotId] {
                    FarmEffects.spawnPlantPuff(in: fxLayer, at: projection.gridToWorld(plot.coord))
                }
            case .cropWatered(let plotId, _):
                if let plot = state.world.plots[plotId] {
                    FarmEffects.spawnWaterSplash(in: fxLayer, at: projection.gridToWorld(plot.coord))
                }
            case .cropHarvested(let plotId, let cropId, _, let quantity, let xpGained):
                if let plot = state.world.plots[plotId] {
                    let accent = catalog.crop(id: cropId)?.accentColorHex ?? "#F6AE2D"
                    FarmEffects.spawnHarvestBurst(
                        in: fxLayer,
                        at: projection.gridToWorld(plot.coord),
                        accentHex: accent,
                        floatingText: "+\(quantity)  +\(xpGained) XP"
                    )
                }
            case .leveledUp(let newLevel, _, _, _):
                FarmEffects.spawnFloatingBanner(
                    in: fxLayer,
                    at: cameraNode.position,
                    text: "LEVEL \(newLevel)!",
                    colorHex: "#FFE156"
                )
            default:
                break
            }
        }
    }

    // MARK: - Private Builders

    private func rebuildTerrainAndLandmarks(state: FarmState, catalog: GameCatalog) {
        terrainLayer.removeAllChildren()
        landmarkLayer.removeAllChildren()

        // Render starter + expandable zone tiles (focus on active 2..29 bounds to keep node count low)
        let minTile = 2
        let maxTile = min(30, catalog.world.gridWidth)
        for y in minTile..<maxTile {
            for x in minTile..<maxTile {
                let coord = GridCoord(x: x, y: y)
                let unlocked = WorldLayoutQueries.isTileUnlocked(coord, state: state, catalog: catalog)
                let tile = CozyArtworkFactory.makeGrassTile(coord: coord, isUnlocked: unlocked, projection: projection)
                tile.position = projection.gridToWorld(coord)
                tile.zPosition = projection.zPosition(for: coord, layer: .terrain)
                terrainLayer.addChild(tile)
            }
        }

        // Render Farmhouse at center of farmhouseRect
        let fhRect = catalog.world.farmhouseRect
        let fhCenter = GridCoord(x: fhRect.x + fhRect.width / 2, y: fhRect.y + fhRect.height / 2)
        let farmhouse = CozyArtworkFactory.makeFarmhouseNode()
        farmhouse.position = projection.gridToWorld(fhCenter)
        farmhouse.zPosition = projection.zPosition(for: GridCoord(x: fhRect.maxXExclusive - 1, y: fhRect.maxYExclusive - 1), layer: .cropOrEntity)
        landmarkLayer.addChild(farmhouse)

        // Cozy farm pup beside farmhouse
        let pupCoord = GridCoord(x: fhRect.maxXExclusive, y: fhRect.minY + 1)
        let pup = CozyArtworkFactory.makeFarmPupNode()
        pup.position = projection.gridToWorld(pupCoord)
        pup.zPosition = projection.zPosition(for: pupCoord, layer: .cropOrEntity, subOffset: 0.5)
        landmarkLayer.addChild(pup)

        // Render Order Board landmark
        let obRect = catalog.world.orderBoardRect
        let obCenter = GridCoord(x: obRect.x + obRect.width / 2, y: obRect.y + obRect.height / 2)
        let orderBoard = CozyArtworkFactory.makeOrderBoardNode()
        orderBoard.position = projection.gridToWorld(obCenter)
        orderBoard.zPosition = projection.zPosition(for: GridCoord(x: obRect.maxXExclusive - 1, y: obRect.maxYExclusive - 1), layer: .cropOrEntity)
        landmarkLayer.addChild(orderBoard)

        // Render locked zone signposts
        for zone in catalog.world.landZones where !state.world.unlockedZoneIds.contains(zone.id) {
            let center = GridCoord(x: zone.rect.x + zone.rect.width / 2, y: zone.rect.y + zone.rect.height / 2)
            let sign = CozyArtworkFactory.makeLockedZoneSign(zone: zone, language: state.player.language)
            sign.position = projection.gridToWorld(center)
            sign.zPosition = projection.zPosition(for: center, layer: .cropOrEntity, subOffset: 1.0)
            landmarkLayer.addChild(sign)
        }
    }

    private func updatePlacementOverlayVisibility() {
        if activeTool == .placeNewPlot {
            rebuildPlacementHighlights()
        } else {
            placementHighlightLayer.removeAllChildren()
        }
    }

    private func rebuildPlacementHighlights() {
        placementHighlightLayer.removeAllChildren()
        guard let state = currentState, let catalog = currentCatalog else { return }

        var unlockedRects: [GridRect] = [catalog.world.startingUnlockedRect]
        for zoneId in state.world.unlockedZoneIds {
            if let zone = catalog.landZone(id: zoneId) {
                unlockedRects.append(zone.rect)
            }
        }

        let diamondPath = CozyArtworkFactory.makeDiamondPath(projection: projection, scale: 0.82)
        for rect in unlockedRects {
            for coord in rect.allCoords {
                let single = GridRect(origin: coord, size: GridSize(width: 1, height: 1))
                if case .success = WorldLayoutQueries.validatePlacement(rect: single, in: state, catalog: catalog) {
                    let marker = SKShapeNode(path: diamondPath)
                    marker.fillColor = SKColor(happyFarmHex: "#FFF8E7", alpha: 0.25)
                    marker.strokeColor = SKColor(happyFarmHex: "#F6AE2D", alpha: 0.9)
                    marker.lineWidth = 1.6
                    marker.position = projection.gridToWorld(coord)
                    marker.zPosition = projection.zPosition(for: coord, layer: .groundOverlay)
                    placementHighlightLayer.addChild(marker)
                }
            }
        }
    }
}

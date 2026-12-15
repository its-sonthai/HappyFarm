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
    private let structureLayer = SKNode()
    private let fxLayer = SKNode()
    private let cameraNode = SKCameraNode()

    private var plotNodes: [UUID: PlotNode] = [:]
    private var penNodes: [UUID: AnimalPenNode] = [:]
    private var buildingNodes: [UUID: ProductionBuildingNode] = [:]

    private var plotIdByCoord: [GridCoord: UUID] = [:]
    private var penIdByCoord: [GridCoord: UUID] = [:]
    private var buildingIdByCoord: [GridCoord: UUID] = [:]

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
        addChild(structureLayer)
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

        syncPlots(state: state, catalog: catalog, now: now)
        syncAnimalPens(state: state, catalog: catalog)
        syncProductionBuildings(state: state, catalog: catalog, now: now)

        if activeTool.isPlacementTool {
            rebuildPlacementHighlights()
        }

        if !hasCenteredCamera {
            centerCameraOnFarm(catalog: catalog)
            hasCenteredCamera = true
        }
    }

    private func syncPlots(state: FarmState, catalog: GameCatalog, now: Date) {
        let currentPlotIds = Set(state.world.plots.keys)
        for (existingId, node) in plotNodes where !currentPlotIds.contains(existingId) {
            node.removeFromParent()
            plotNodes.removeValue(forKey: existingId)
        }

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
    }

    private func syncAnimalPens(state: FarmState, catalog: GameCatalog) {
        let currentPenIds = Set(state.world.pens.keys)
        for (existingId, node) in penNodes where !currentPenIds.contains(existingId) {
            node.removeFromParent()
            penNodes.removeValue(forKey: existingId)
        }

        var nextPenCoords: [GridCoord: UUID] = [:]
        for (penId, pen) in state.world.pens {
            guard let animalDef = catalog.animal(id: pen.animalId) else { continue }
            let rect = GridRect(origin: pen.origin, size: animalDef.penFootprint)
            for coord in rect.allCoords {
                nextPenCoords[coord] = penId
            }

            let node: AnimalPenNode
            if let existing = penNodes[penId] {
                node = existing
            } else {
                let created = AnimalPenNode(penId: penId, animalDef: animalDef, projection: projection)
                structureLayer.addChild(created)
                penNodes[penId] = created
                node = created
            }

            node.position = worldCenter(for: rect)
            let frontCorner = GridCoord(x: rect.maxXExclusive - 1, y: rect.maxYExclusive - 1)
            node.zPosition = projection.zPosition(for: frontCorner, layer: .cropOrEntity)
            node.sync(with: pen, language: state.player.language)
        }
        penIdByCoord = nextPenCoords
    }

    private func syncProductionBuildings(state: FarmState, catalog: GameCatalog, now: Date) {
        let currentIds = Set(state.world.buildings.keys)
        for (existingId, node) in buildingNodes where !currentIds.contains(existingId) {
            node.removeFromParent()
            buildingNodes.removeValue(forKey: existingId)
        }

        var nextBuildingCoords: [GridCoord: UUID] = [:]
        for (instanceId, building) in state.world.buildings {
            guard let def = catalog.building(id: building.buildingId) else { continue }
            let rect = GridRect(origin: building.origin, size: def.footprint)
            for coord in rect.allCoords {
                nextBuildingCoords[coord] = instanceId
            }

            let node: ProductionBuildingNode
            if let existing = buildingNodes[instanceId] {
                node = existing
            } else {
                let created = ProductionBuildingNode(instanceId: instanceId, buildingDef: def, projection: projection)
                structureLayer.addChild(created)
                buildingNodes[instanceId] = created
                node = created
            }

            node.position = worldCenter(for: rect)
            let frontCorner = GridCoord(x: rect.maxXExclusive - 1, y: rect.maxYExclusive - 1)
            node.zPosition = projection.zPosition(for: frontCorner, layer: .cropOrEntity, subOffset: 0.2)
            node.sync(with: building, catalog: catalog, now: now)
        }
        buildingIdByCoord = nextBuildingCoords
    }

    private func worldCenter(for rect: GridRect) -> CGPoint {
        let topLeft = projection.gridToWorld(rect.origin)
        let bottomRight = projection.gridToWorld(GridCoord(x: rect.maxXExclusive - 1, y: rect.maxYExclusive - 1))
        return CGPoint(x: (topLeft.x + bottomRight.x) * 0.5, y: (topLeft.y + bottomRight.y) * 0.5)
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

        if activeTool.isPlacementTool {
            onInteraction?(.tappedTile(coord))
            return
        }

        if let plotId = plotIdByCoord[coord] {
            onInteraction?(.tappedPlot(plotId))
            return
        }

        if let penId = penIdByCoord[coord] {
            onInteraction?(.tappedPen(penId))
            return
        }

        if let buildingId = buildingIdByCoord[coord] {
            onInteraction?(.tappedBuilding(buildingId))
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
            case .penBuilt(let penId, let animalId):
                if let pen = state.world.pens[penId], let def = catalog.animal(id: animalId) {
                    let center = worldCenter(for: GridRect(origin: pen.origin, size: def.penFootprint))
                    FarmEffects.spawnConstructionDust(in: fxLayer, at: center)
                }
            case .animalFed(let penId, let animalId, _):
                if let pen = state.world.pens[penId], let def = catalog.animal(id: animalId) {
                    let center = worldCenter(for: GridRect(origin: pen.origin, size: def.penFootprint))
                    FarmEffects.spawnHeartsBurst(in: fxLayer, at: center)
                }
            case .animalProductCollected(let penId, _, let quantity, let xpGained):
                if let pen = state.world.pens[penId], let def = catalog.animal(id: pen.animalId) {
                    let center = worldCenter(for: GridRect(origin: pen.origin, size: def.penFootprint))
                    FarmEffects.spawnHarvestBurst(
                        in: fxLayer,
                        at: center,
                        accentHex: def.accentColorHex,
                        floatingText: "+\(quantity)  +\(xpGained) XP"
                    )
                }
            case .productionBuildingBuilt(let instanceId, let buildingId):
                if let b = state.world.buildings[instanceId], let def = catalog.building(id: buildingId) {
                    let center = worldCenter(for: GridRect(origin: b.origin, size: def.footprint))
                    FarmEffects.spawnConstructionDust(in: fxLayer, at: center)
                }
            case .productionCollected(let instanceId, let buildingId, _, let quantity, let xpGained):
                if let b = state.world.buildings[instanceId], let def = catalog.building(id: buildingId) {
                    let center = worldCenter(for: GridRect(origin: b.origin, size: def.footprint))
                    FarmEffects.spawnHarvestBurst(
                        in: fxLayer,
                        at: center,
                        accentHex: def.accentColorHex,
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

        let fhRect = catalog.world.farmhouseRect
        let fhCenter = GridCoord(x: fhRect.x + fhRect.width / 2, y: fhRect.y + fhRect.height / 2)
        let farmhouse = CozyArtworkFactory.makeFarmhouseNode()
        farmhouse.position = projection.gridToWorld(fhCenter)
        farmhouse.zPosition = projection.zPosition(for: GridCoord(x: fhRect.maxXExclusive - 1, y: fhRect.maxYExclusive - 1), layer: .cropOrEntity)
        landmarkLayer.addChild(farmhouse)

        let pupCoord = GridCoord(x: fhRect.maxXExclusive, y: fhRect.minY + 1)
        let pup = CozyArtworkFactory.makeFarmPupNode()
        pup.position = projection.gridToWorld(pupCoord)
        pup.zPosition = projection.zPosition(for: pupCoord, layer: .cropOrEntity, subOffset: 0.5)
        landmarkLayer.addChild(pup)

        let obRect = catalog.world.orderBoardRect
        let obCenter = GridCoord(x: obRect.x + obRect.width / 2, y: obRect.y + obRect.height / 2)
        let orderBoard = CozyArtworkFactory.makeOrderBoardNode()
        orderBoard.position = projection.gridToWorld(obCenter)
        orderBoard.zPosition = projection.zPosition(for: GridCoord(x: obRect.maxXExclusive - 1, y: obRect.maxYExclusive - 1), layer: .cropOrEntity)
        landmarkLayer.addChild(orderBoard)

        for zone in catalog.world.landZones where !state.world.unlockedZoneIds.contains(zone.id) {
            let center = GridCoord(x: zone.rect.x + zone.rect.width / 2, y: zone.rect.y + zone.rect.height / 2)
            let sign = CozyArtworkFactory.makeLockedZoneSign(zone: zone, language: state.player.language)
            sign.position = projection.gridToWorld(center)
            sign.zPosition = projection.zPosition(for: center, layer: .cropOrEntity, subOffset: 1.0)
            landmarkLayer.addChild(sign)
        }
    }

    private func updatePlacementOverlayVisibility() {
        if activeTool.isPlacementTool {
            rebuildPlacementHighlights()
        } else {
            placementHighlightLayer.removeAllChildren()
        }
    }

    private func placementFootprint(catalog: GameCatalog) -> GridSize? {
        switch activeTool {
        case .placeNewPlot:
            return GridSize(width: 1, height: 1)
        case .placeAnimalPen(let animalId):
            return catalog.animal(id: animalId)?.penFootprint
        case .placeProductionBuilding(let buildingId):
            return catalog.building(id: buildingId)?.footprint
        default:
            return nil
        }
    }

    private func rebuildPlacementHighlights() {
        placementHighlightLayer.removeAllChildren()
        guard let state = currentState,
              let catalog = currentCatalog,
              let footprint = placementFootprint(catalog: catalog) else { return }

        var unlockedRects: [GridRect] = [catalog.world.startingUnlockedRect]
        for zoneId in state.world.unlockedZoneIds {
            if let zone = catalog.landZone(id: zoneId) {
                unlockedRects.append(zone.rect)
            }
        }

        let diamondPath = CozyArtworkFactory.makeDiamondPath(projection: projection, scale: 0.82)
        for rect in unlockedRects {
            for coord in rect.allCoords {
                let candidate = GridRect(origin: coord, size: footprint)
                if case .success = WorldLayoutQueries.validatePlacement(rect: candidate, in: state, catalog: catalog) {
                    let marker = SKShapeNode(path: diamondPath)
                    marker.fillColor = SKColor(happyFarmHex: "#FFF8E7", alpha: 0.28)
                    marker.strokeColor = SKColor(happyFarmHex: "#F6AE2D", alpha: 0.92)
                    marker.lineWidth = 1.8
                    marker.position = projection.gridToWorld(coord)
                    marker.zPosition = projection.zPosition(for: coord, layer: .groundOverlay)
                    placementHighlightLayer.addChild(marker)
                }
            }
        }
    }
}

import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit

public final class FarmScene: SKScene {
    public let projection = IsometricProjection(tileWidth: 96, tileHeight: 48)
    public var onInteraction: (@MainActor (SceneInteractionEvent) -> Void)?
    public var activeTool: FarmInteractionTool = .inspect {
        didSet {
            guard activeTool != oldValue else { return }
            updatePlacementOverlayVisibility()
        }
    }

    private let terrainLayer = SKNode()
    private let pathLayer = SKNode()
    private let placementHighlightLayer = SKNode()
    private let plotLayer = SKNode()
    private let landmarkLayer = SKNode()
    private let structureLayer = SKNode()
    private let fxLayer = SKNode()
    private let cameraNode = SKCameraNode()
    private var atmosphereOverlay: SKNode?

    private var plotNodes: [UUID: PlotNode] = [:]
    private var penNodes: [UUID: AnimalPenNode] = [:]
    private var buildingNodes: [UUID: ProductionBuildingNode] = [:]
    private var decorationNodes: [UUID: SKNode] = [:]

    private var plotIdByCoord: [GridCoord: UUID] = [:]
    private var penIdByCoord: [GridCoord: UUID] = [:]
    private var buildingIdByCoord: [GridCoord: UUID] = [:]

    private var lastUnlockedZonesSignature: Set<String> = []
    private var lastLanguage: AppLanguage = .vi
    private var lastPlacementSignature: String = ""
    private var hasBuiltTerrain = false
    private var hasCenteredCamera = false
    private var sweptPlotIds: Set<UUID> = []

    private var currentState: FarmState?
    private var currentCatalog: GameCatalog?

    private let minCameraScale: CGFloat = 0.55
    private let maxCameraScale: CGFloat = 1.90

    public override init(size: CGSize) {
        super.init(size: size)
        self.scaleMode = .resizeFill
        self.backgroundColor = SKColor(happyFarmHex: "#8BC058")

        addChild(terrainLayer)
        addChild(pathLayer)
        addChild(placementHighlightLayer)
        addChild(plotLayer)
        addChild(landmarkLayer)
        addChild(structureLayer)
        addChild(fxLayer)

        camera = cameraNode
        addChild(cameraNode)

        let overlay = CozyArtworkFactory.makeGoldenHourOverlay(size: CGSize(width: 900, height: 1200))
        cameraNode.addChild(overlay)
        atmosphereOverlay = overlay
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
        syncDecorations(state: state, catalog: catalog)

        if activeTool.isPlacementTool {
            let signature = placementSignature(for: state)
            if signature != lastPlacementSignature {
                lastPlacementSignature = signature
                rebuildPlacementHighlights()
            }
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

    private func syncDecorations(state: FarmState, catalog: GameCatalog) {
        let currentIds = Set(state.world.decorations.keys)
        for (existingId, node) in decorationNodes where !currentIds.contains(existingId) {
            node.removeFromParent()
            decorationNodes.removeValue(forKey: existingId)
        }

        for (instanceId, placed) in state.world.decorations {
            guard let def = catalog.decoration(id: placed.decorationId) else { continue }
            let rect = GridRect(origin: placed.origin, size: def.footprint)
            let node: SKNode
            if let existing = decorationNodes[instanceId] {
                node = existing
            } else {
                let width: CGFloat = def.footprint.width >= 2 ? 128 : 82
                let spriteName = FarmArtCatalog.decorationSpriteName(decorationId: def.id)
                let created = def.id == "deco_stone_path"
                    ? CozyArtworkFactory.makeSunlitPathTile(projection: projection)
                    : CozyArtworkFactory.makePropSprite(named: spriteName, targetWidth: width)
                structureLayer.addChild(created)
                decorationNodes[instanceId] = created
                node = created
            }
            node.position = worldCenter(for: rect)
            let front = GridCoord(x: rect.maxXExclusive - 1, y: rect.maxYExclusive - 1)
            let layer: IsometricLayer = def.id == "deco_stone_path" ? .groundOverlay : .cropOrEntity
            node.zPosition = projection.zPosition(for: front, layer: layer, subOffset: 0.1)
        }
    }

    private func worldCenter(for rect: GridRect) -> CGPoint {
        let topLeft = projection.gridToWorld(rect.origin)
        let bottomRight = projection.gridToWorld(GridCoord(x: rect.maxXExclusive - 1, y: rect.maxYExclusive - 1))
        return CGPoint(x: (topLeft.x + bottomRight.x) * 0.5, y: (topLeft.y + bottomRight.y) * 0.5)
    }

    public func centerCameraOnFarm(catalog: GameCatalog) {
        let focusCoord = GridCoord(x: 14, y: 14)
        cameraNode.position = projection.gridToWorld(focusCoord)
        cameraNode.setScale(0.95)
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
            if storageBarnRect.contains(coord) {
                onInteraction?(.tappedLandmark(.storageBarn))
                return
            }
            if marketStallRect.contains(coord) {
                onInteraction?(.tappedLandmark(.marketStall))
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
            case .itemSold(_, _, let coinsEarned):
                FarmEffects.spawnCoinsBurst(in: fxLayer, at: cameraNode.position, coinsEarned: coinsEarned)
            case .orderDelivered(_, let coinsEarned, _):
                FarmEffects.spawnCoinsBurst(in: fxLayer, at: cameraNode.position, coinsEarned: coinsEarned)
            case .zoneUnlocked(let zoneId):
                if let zone = catalog.landZone(id: zoneId) {
                    FarmEffects.spawnConstructionDust(in: fxLayer, at: worldCenter(for: zone.rect))
                }
            case .decorationPlaced(_, let charmAdded):
                FarmEffects.spawnHarvestBurst(
                    in: fxLayer,
                    at: cameraNode.position,
                    accentHex: "#F6AE2D",
                    floatingText: "+\(charmAdded) Charm"
                )
            case .mainQuestClaimed, .dailyMissionClaimed, .dailyBonusClaimed, .dailyRewardClaimed, .rewardedAdClaimed:
                FarmEffects.spawnHarvestBurst(
                    in: fxLayer,
                    at: cameraNode.position,
                    accentHex: "#FFE156",
                    floatingText: "Reward!"
                )
            case .purchaseGranted(_, let coins, let gems):
                if coins > 0 {
                    FarmEffects.spawnCoinsBurst(in: fxLayer, at: cameraNode.position, coinsEarned: coins)
                }
                if gems > 0 {
                    FarmEffects.spawnHarvestBurst(
                        in: fxLayer,
                        at: cameraNode.position,
                        accentHex: "#B08FF7",
                        floatingText: "+\(gems) Gems!"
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

    // MARK: - Lush Painterly Meadow, Paths, Trees & Living Chibi Villagers

    private let storageBarnRect = GridRect(x: 7, y: 11, width: 3, height: 3)
    private let marketStallRect = GridRect(x: 8, y: 18, width: 2, height: 2)

    private func rebuildTerrainAndLandmarks(state: FarmState, catalog: GameCatalog) {
        terrainLayer.removeAllChildren()
        pathLayer.removeAllChildren()
        landmarkLayer.removeAllChildren()

        // 1. Seamless tiled painterly gouache meadow covering the whole valley (NO ugly dark grid!)
        let centerWorld = projection.gridToWorld(GridCoord(x: 16, y: 16))
        if let meadowTex = FarmArtCatalog.texture(named: "ground_meadow") {
            let patchSize: CGFloat = 384
            for row in -4...4 {
                for col in -4...4 {
                    let patch = SKSpriteNode(texture: meadowTex, size: CGSize(width: patchSize, height: patchSize))
                    patch.position = CGPoint(
                        x: centerWorld.x + CGFloat(col) * patchSize,
                        y: centerWorld.y + CGFloat(row) * patchSize
                    )
                    patch.zPosition = -100
                    terrainLayer.addChild(patch)
                }
            }
        }

        // 2. Warm sunlit sandy flagstones connecting Farmhouse, Plot Garden, and Order Board
        let pathCoords: [GridCoord] = [
            GridCoord(x: 13, y: 12), GridCoord(x: 13, y: 13), GridCoord(x: 13, y: 14),
            GridCoord(x: 13, y: 15), GridCoord(x: 13, y: 16), GridCoord(x: 12, y: 16),
            GridCoord(x: 12, y: 17), GridCoord(x: 12, y: 18),
            GridCoord(x: 14, y: 12), GridCoord(x: 15, y: 12), GridCoord(x: 16, y: 12),
            GridCoord(x: 17, y: 12), GridCoord(x: 17, y: 13), GridCoord(x: 17, y: 14),
            GridCoord(x: 14, y: 15), GridCoord(x: 15, y: 15), GridCoord(x: 16, y: 15)
        ]
        for coord in pathCoords {
            let tile = CozyArtworkFactory.makeSunlitPathTile(projection: projection)
            tile.position = projection.gridToWorld(coord)
            tile.zPosition = projection.zPosition(for: coord, layer: .groundOverlay, subOffset: -20)
            pathLayer.addChild(tile)
        }

        // 3. Hero Farmhouse
        let fhRect = catalog.world.farmhouseRect
        let farmhouse = CozyArtworkFactory.makeFarmhouseNode()
        farmhouse.position = worldCenter(for: fhRect)
        farmhouse.zPosition = projection.zPosition(
            for: GridCoord(x: fhRect.maxXExclusive - 1, y: fhRect.maxYExclusive - 1),
            layer: .cropOrEntity
        )
        landmarkLayer.addChild(farmhouse)

        // 4. Village Order Board & Vintage Red Delivery Truck
        let obRect = catalog.world.orderBoardRect
        let orderBoard = CozyArtworkFactory.makeOrderBoardNode()
        orderBoard.position = worldCenter(for: obRect)
        orderBoard.zPosition = projection.zPosition(
            for: GridCoord(x: obRect.maxXExclusive - 1, y: obRect.maxYExclusive - 1),
            layer: .cropOrEntity
        )
        landmarkLayer.addChild(orderBoard)

        // 4b. Storage Warehouse (Red Barn & Grain Silo) & Roadside Market Stall
        let storageBarn = CozyArtworkFactory.makeStorageBarnNode()
        storageBarn.position = worldCenter(for: storageBarnRect)
        storageBarn.zPosition = projection.zPosition(
            for: GridCoord(x: storageBarnRect.maxXExclusive - 1, y: storageBarnRect.maxYExclusive - 1),
            layer: .cropOrEntity
        )
        landmarkLayer.addChild(storageBarn)

        let marketStall = CozyArtworkFactory.makeMarketStallNode()
        marketStall.position = worldCenter(for: marketStallRect)
        marketStall.zPosition = projection.zPosition(
            for: GridCoord(x: marketStallRect.maxXExclusive - 1, y: marketStallRect.maxYExclusive - 1),
            layer: .cropOrEntity
        )
        landmarkLayer.addChild(marketStall)

        // 4c. Serene Village Lily-Pad Pond beside the east meadow edge
        let pondCoord = GridCoord(x: 22, y: 12)
        if !WorldLayoutQueries.isTileUnlocked(pondCoord, state: state, catalog: catalog) {
            let pond = CozyArtworkFactory.makePondNode()
            pond.position = projection.gridToWorld(pondCoord)
            pond.zPosition = projection.zPosition(for: pondCoord, layer: .groundOverlay, subOffset: 5)
            landmarkLayer.addChild(pond)
        }

        // 5. Living Chibi Villagers & Cozy Pets strolling along the sunlit paths!
        let characters: [(String, GridCoord, CGFloat, CGPoint)] = [
            ("char_girl", GridCoord(x: 13, y: 13), 50, CGPoint(x: 42, y: -22)),
            ("char_boy", GridCoord(x: 16, y: 12), 48, CGPoint(x: -36, y: -18)),
            ("pet_corgi", GridCoord(x: 13, y: 15), 40, CGPoint(x: 24, y: 12)),
            ("pet_kitten", GridCoord(x: 12, y: 17), 34, CGPoint(x: -16, y: 10))
        ]
        for (spriteName, coord, width, patrol) in characters {
            let charNode = CozyArtworkFactory.makeChibiCharacterNode(
                spriteName: spriteName,
                targetWidth: width,
                patrolOffset: patrol
            )
            charNode.position = projection.gridToWorld(coord)
            charNode.zPosition = projection.zPosition(for: coord, layer: .cropOrEntity, subOffset: 1.5)
            landmarkLayer.addChild(charNode)
        }

        // 6. Lush Framing Trees, Wishing Well, Rocks, Berry Bushes, Wildflowers & Fences
        let decorativeProps: [(String, GridCoord, CGFloat)] = [
            ("prop_oak_tree", GridCoord(x: 9, y: 8), 146),
            ("prop_apple_tree", GridCoord(x: 14, y: 9), 138),
            ("prop_oak_tree", GridCoord(x: 19, y: 9), 142),
            ("prop_apple_tree", GridCoord(x: 8, y: 15), 136),
            ("prop_oak_tree", GridCoord(x: 9, y: 21), 148),
            ("prop_apple_tree", GridCoord(x: 22, y: 15), 140),
            ("prop_oak_tree", GridCoord(x: 22, y: 19), 144),
            ("prop_apple_tree", GridCoord(x: 16, y: 22), 136),
            ("prop_wishing_well", GridCoord(x: 11, y: 9), 94),
            ("prop_fence_flowers", GridCoord(x: 16, y: 9), 118),
            ("prop_fence_flowers", GridCoord(x: 11, y: 21), 118),
            ("prop_berry_bush", GridCoord(x: 13, y: 9), 74),
            ("prop_berry_bush", GridCoord(x: 21, y: 9), 70),
            ("prop_rocks", GridCoord(x: 22, y: 10), 82),
            ("prop_wildflowers", GridCoord(x: 18, y: 9), 72),
            ("prop_wildflowers", GridCoord(x: 9, y: 16), 70),
            ("prop_wildflowers", GridCoord(x: 19, y: 22), 74)
        ]
        for (propName, coord, width) in decorativeProps {
            // Skip placing framing trees inside zones the player has already unlocked for building
            if !catalog.world.startingUnlockedRect.contains(coord) &&
                WorldLayoutQueries.isTileUnlocked(coord, state: state, catalog: catalog) {
                continue
            }
            let prop = CozyArtworkFactory.makePropSprite(named: propName, targetWidth: width)
            prop.position = projection.gridToWorld(coord)
            prop.zPosition = projection.zPosition(for: coord, layer: .cropOrEntity, subOffset: 0.4)
            landmarkLayer.addChild(prop)
        }

        // 7. Soft Locked Zone Overlays + Wooden Signposts
        for zone in catalog.world.landZones where !state.world.unlockedZoneIds.contains(zone.id) {
            let center = GridCoord(x: zone.rect.x + zone.rect.width / 2, y: zone.rect.y + zone.rect.height / 2)
            let tree = CozyArtworkFactory.makePropSprite(named: "prop_oak_tree", targetWidth: 132)
            tree.position = projection.gridToWorld(GridCoord(x: center.x - 1, y: center.y - 1))
            tree.zPosition = projection.zPosition(for: center, layer: .cropOrEntity, subOffset: 0.2)
            landmarkLayer.addChild(tree)

            let sign = CozyArtworkFactory.makeLockedZoneSign(zone: zone, language: state.player.language)
            sign.position = projection.gridToWorld(center)
            sign.zPosition = projection.zPosition(for: center, layer: .cropOrEntity, subOffset: 2.0)
            landmarkLayer.addChild(sign)
        }
    }

    private func updatePlacementOverlayVisibility() {
        if activeTool.isPlacementTool {
            if let state = currentState {
                let signature = placementSignature(for: state)
                if signature != lastPlacementSignature {
                    lastPlacementSignature = signature
                    rebuildPlacementHighlights()
                }
            } else {
                rebuildPlacementHighlights()
            }
        } else {
            lastPlacementSignature = ""
            placementHighlightLayer.removeAllChildren()
        }
    }

    private func placementSignature(for state: FarmState) -> String {
        "\(activeTool)_\(state.world.unlockedZoneIds.count)_\(state.world.plots.count)_\(state.world.pens.count)_\(state.world.buildings.count)_\(state.world.decorations.count)"
    }

    private func placementFootprint(catalog: GameCatalog) -> GridSize? {
        switch activeTool {
        case .placeNewPlot:
            return GridSize(width: 1, height: 1)
        case .placeAnimalPen(let animalId):
            return catalog.animal(id: animalId)?.penFootprint
        case .placeProductionBuilding(let buildingId):
            return catalog.building(id: buildingId)?.footprint
        case .placeDecoration(let decorationId):
            return catalog.decoration(id: decorationId)?.footprint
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

        let occupiedRects = WorldLayoutQueries.occupiedRects(in: state, catalog: catalog)
        let diamondPath = CozyArtworkFactory.makeDiamondPath(projection: projection, scale: 0.82)
        for rect in unlockedRects {
            for coord in rect.allCoords {
                let candidate = GridRect(origin: coord, size: footprint)
                var valid = true
                for tile in candidate.allCoords {
                    if !WorldLayoutQueries.isTileInBounds(tile, catalog: catalog) ||
                        !WorldLayoutQueries.isTileUnlocked(tile, state: state, catalog: catalog) {
                        valid = false
                        break
                    }
                }
                if valid && occupiedRects.contains(where: { $0.intersects(candidate) }) {
                    valid = false
                }
                if valid {
                    let marker = SKShapeNode(path: diamondPath)
                    marker.fillColor = SKColor(happyFarmHex: "#FFF8E7", alpha: 0.34)
                    marker.strokeColor = SKColor(happyFarmHex: "#F6AE2D", alpha: 0.95)
                    marker.lineWidth = 2.0
                    marker.position = projection.gridToWorld(coord)
                    marker.zPosition = projection.zPosition(for: coord, layer: .groundOverlay)
                    placementHighlightLayer.addChild(marker)
                }
            }
        }
    }
}

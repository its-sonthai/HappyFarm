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

    // 6 Explicit SpriteKit Layers (Layer 7 is SwiftUI HUD)
    private let groundLayer = SKNode()
    private let terrainLayer = SKNode()
    private let placementHighlightLayer = SKNode()
    private let objectBaseLayer = SKNode()
    private let worldEntityLayer = SKNode()
    private let foregroundLayer = SKNode()
    private let fxLayer = SKNode()
    private let cameraNode = SKCameraNode()
    public let atmosphere: FarmAtmosphereController
    public let wildlife = AmbientWildlifeController()
    public let buildPreviewNode = BuildModePreviewNode()
    #if DEBUG
    public let debugOverlayNode = SceneDebugOverlayNode()
    #endif

    // Persistent scene entities (never destroyed unnecessarily on state ticks)
    public private(set) var plotNodes: [UUID: PlotNode] = [:]
    public private(set) var cropNodes: [UUID: CropEntityNode] = [:]
    public private(set) var penNodes: [UUID: AnimalPenNode] = [:]
    public private(set) var buildingNodes: [UUID: ProductionBuildingNode] = [:]
    public private(set) var decorationNodes: [UUID: SKNode] = [:]
    public private(set) var obstacleNodes: [UUID: SKNode] = [:]
    public private(set) var farmerNode: FarmerEntityNode
    public private(set) var companionPetNode: PetCompanionNode?
    public private(set) var landmarkNodesByKey: [String: SKNode] = [:]
    public private(set) var blockedNavigationTiles: Set<GridCoord> = []

    private var dynamicCompanionNodes: [SKNode] = []
    private var obstacleZones: [(center: CGPoint, radius: CGFloat)] = []

    private var plotIdByCoord: [GridCoord: UUID] = [:]
    private var penIdByCoord: [GridCoord: UUID] = [:]
    private var buildingIdByCoord: [GridCoord: UUID] = [:]
    private var decorationIdByCoord: [GridCoord: UUID] = [:]
    private var obstacleIdByCoord: [GridCoord: UUID] = [:]

    private var lastUnlockedZonesSignature: Set<String> = []
    private var lastLanguage: AppLanguage = .vi
    private var lastTerrainOverridesCount: Int = -1
    private var lastPlacementSignature: String = ""
    private var hasBuiltTerrain = false
    private var hasCenteredCamera = false
    private var sweptPlotIds: Set<UUID> = []
    private var lastFrameTimestamp: TimeInterval?

    private var currentState: FarmState?
    private var currentCatalog: GameCatalog?

    public var isCameraFollowingPlayer: Bool = false
    public var environmentEffectsEnabled: Bool = true {
        didSet {
            foregroundLayer.isHidden = !environmentEffectsEnabled
            atmosphere.cameraOverlayNode.isHidden = !environmentEffectsEnabled
        }
    }
    public var currentCameraPosition: CGPoint { cameraNode.position }
    public var currentCameraScale: CGFloat { cameraNode.xScale }
    private let minCameraScale: CGFloat = 0.52
    private let maxCameraScale: CGFloat = 1.95

    private var storageBarnRect: GridRect { WorldLayoutQueries.storageBarnRect }
    private var marketStallRect: GridRect { WorldLayoutQueries.marketStallRect }

    public override init(size: CGSize) {
        let initialFarmerPoint = IsometricProjection(tileWidth: 96, tileHeight: 48).gridToWorld(GridCoord(x: 13, y: 14))
        self.farmerNode = FarmerEntityNode(initialPosition: initialFarmerPoint)
        self.atmosphere = FarmAtmosphereController()

        super.init(size: size)
        self.scaleMode = .resizeFill
        self.backgroundColor = SKColor(happyFarmHex: "#8BC058")

        groundLayer.zPosition = -1_000
        terrainLayer.zPosition = 0
        placementHighlightLayer.zPosition = 0
        objectBaseLayer.zPosition = 0
        worldEntityLayer.zPosition = 0
        foregroundLayer.zPosition = 65_000
        fxLayer.zPosition = 85_000

        addChild(groundLayer)
        addChild(terrainLayer)
        addChild(placementHighlightLayer)
        addChild(objectBaseLayer)
        addChild(worldEntityLayer)
        addChild(foregroundLayer)
        addChild(fxLayer)

        buildPreviewNode.zPosition = 55_000
        addChild(buildPreviewNode)
        #if DEBUG
        addChild(debugOverlayNode)
        #endif

        farmerNode.zPosition = projection.ySortedZPosition(worldY: farmerNode.position.y, tieBreaker: 2.0)
        worldEntityLayer.addChild(farmerNode)

        camera = cameraNode
        addChild(cameraNode)
        cameraNode.addChild(atmosphere.cameraOverlayNode)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Frame Update & Unified Dynamic Y-Depth Sorting

    public override func update(_ currentTime: TimeInterval) {
        let dt: TimeInterval
        if let last = lastFrameTimestamp {
            dt = min(0.05, max(0.0, currentTime - last))
        } else {
            dt = 1.0 / 60.0
        }
        lastFrameTimestamp = currentTime
        stepSimulation(deltaTime: dt)
    }

    /// Deterministic simulation step driving Farmer movement, autonomous Animal AI, and dynamic Y-depth sorting.
    public func stepSimulation(deltaTime dt: TimeInterval) {
        guard dt > 0 else { return }

        // 1. Update playable Farmer movement, obstacle avoidance & synchronized farming choreography
        farmerNode.update(deltaTime: dt, obstacleCenters: obstacleZones)
        farmerNode.zPosition = projection.ySortedZPosition(worldY: farmerNode.position.y, tieBreaker: 2.0)

        // 2. Update Companion Pet A* pathfinding, smooth follow AI & dynamic Y-depth sorting
        if let pet = companionPetNode {
            let bounds = GridSize(
                width: currentCatalog?.world.gridWidth ?? 32,
                height: currentCatalog?.world.gridHeight ?? 32
            )
            pet.update(
                deltaTime: dt,
                farmerPosition: farmerNode.position,
                farmerVelocity: farmerNode.velocity,
                projection: projection,
                blockedTiles: blockedNavigationTiles,
                gridBounds: bounds,
                obstacleCenters: obstacleZones
            )
            pet.zPosition = projection.ySortedZPosition(worldY: pet.position.y, tieBreaker: 1.8)
        }

        // 3. Update autonomous AI & steering for every animal inside every pen
        for penNode in penNodes.values {
            penNode.updateAnimals(deltaTime: dt)
        }

        // 3. Dynamically Y-sort strolling village companions/pets behind & in front of buildings/trees
        for companion in dynamicCompanionNodes {
            companion.zPosition = projection.ySortedZPosition(worldY: companion.position.y, tieBreaker: 1.5)
        }

        // 4. Advance day-evening lighting, building lantern glow, weather particles & ambient wildlife
        if environmentEffectsEnabled {
            atmosphere.update(deltaTime: dt)
            wildlife.update(
                deltaTime: dt,
                timeOfDay: atmosphere.timeOfDay,
                weather: atmosphere.weather,
                fireflyVisibility: atmosphere.fireflyVisibility
            )
        }

        // 5. Smooth Camera Follow Player (auto-pauses on manual pan; stays within unlocked zone bounds)
        if isCameraFollowingPlayer {
            let target = clampedCameraPosition(farmerNode.position)
            let blend = min(1.0, CGFloat(dt) * 4.5)
            cameraNode.position = CGPoint(
                x: cameraNode.position.x + (target.x - cameraNode.position.x) * blend,
                y: cameraNode.position.y + (target.y - cameraNode.position.y) * blend
            )
        }

        #if DEBUG
        if debugOverlayNode.options.isAnyEnabled {
            debugOverlayNode.updateDynamicOverlays(
                farmerPosition: farmerNode.position,
                petNode: companionPetNode,
                projection: projection
            )
        }
        #endif
    }

    #if DEBUG
    public func setDebugOverlayOptions(_ options: SceneDebugOverlayOptions) {
        debugOverlayNode.options = options
        if let state = currentState, let catalog = currentCatalog {
            debugOverlayNode.rebuildStaticOverlays(
                state: state,
                catalog: catalog,
                projection: projection,
                obstacleZones: obstacleZones
            )
        }
        debugOverlayNode.updateDynamicOverlays(
            farmerPosition: farmerNode.position,
            petNode: companionPetNode,
            projection: projection
        )
    }
    #endif

    public func toggleCameraFollow() {
        isCameraFollowingPlayer.toggle()
    }

    public func setAtmosphere(timeOfDay: FarmTimeOfDay, weather: FarmWeather, autoSync: Bool = false) {
        atmosphere.setAtmosphere(timeOfDay: timeOfDay, weather: weather, autoSync: autoSync)
    }

    public func configureEnvironment(
        timeOfDay: FarmTimeOfDay,
        weather: FarmWeather,
        intensity: FarmWeatherIntensity,
        autoDayNight: Bool,
        autoWeather: Bool,
        weatherEffectsEnabled: Bool
    ) {
        atmosphere.configureEnvironment(
            timeOfDay: timeOfDay,
            weather: weather,
            intensity: intensity,
            autoDayNight: autoDayNight,
            autoWeather: autoWeather,
            weatherEffectsEnabled: weatherEffectsEnabled
        )
    }

    public func callCompanionToFarmer() {
        companionPetNode?.forceRepathNow()
        companionPetNode?.triggerPlayfulReaction(duration: 0.45)
    }

    public func petAnimalsInPen(penId: UUID) {
        guard let penNode = penNodes[penId] else { return }
        penNode.triggerAllAnimalsInteraction()
        farmerNode.performAction(.interacting, targetPosition: penNode.position, duration: 0.5) { [weak self] in
            guard let self else { return }
            FarmEffects.spawnHeartsBurst(in: self.fxLayer, at: penNode.position)
        }
    }

    public func showBuildPreview(
        spriteName: String,
        origin: GridCoord,
        footprint: GridSize,
        rotation: Int,
        isValid: Bool,
        usesDirectionalTexture: Bool = false
    ) {
        buildPreviewNode.updatePreview(
            spriteName: spriteName,
            origin: origin,
            footprint: footprint,
            rotation: rotation,
            isValid: isValid,
            usesDirectionalTexture: usesDirectionalTexture,
            projection: projection
        )
    }

    public func hideBuildPreview() {
        buildPreviewNode.clear()
    }

    public func pulseCameraCelebration() {
        let currentScale = cameraNode.xScale
        let targetIn = max(minCameraScale, currentScale * 0.965)
        let zoomIn = SKAction.scale(to: targetIn, duration: 0.16)
        zoomIn.timingMode = .easeOut
        let zoomBack = SKAction.scale(to: currentScale, duration: 0.28)
        zoomBack.timingMode = .easeInEaseOut
        cameraNode.run(SKAction.sequence([zoomIn, zoomBack]), withKey: "celebrationPulse")
    }

    /// Moves the Farmer to an exact world coordinate immediately and updates depth sorting (used for testing & camera sync).
    public func setFarmerWorldPosition(_ point: CGPoint) {
        farmerNode.position = point
        farmerNode.zPosition = projection.ySortedZPosition(worldY: point.y, tieBreaker: 2.0)
    }

    // MARK: - Differential Sync

    public func sync(state: FarmState, catalog: GameCatalog, now: Date) {
        currentState = state
        currentCatalog = catalog

        let needsTerrainRebuild = !hasBuiltTerrain
            || lastUnlockedZonesSignature != state.world.unlockedZoneIds
            || lastLanguage != state.player.language
            || lastTerrainOverridesCount != state.world.terrainOverrides.count

        if needsTerrainRebuild {
            rebuildTerrainAndLandmarks(state: state, catalog: catalog)
            lastUnlockedZonesSignature = state.world.unlockedZoneIds
            lastLanguage = state.player.language
            lastTerrainOverridesCount = state.world.terrainOverrides.count
            hasBuiltTerrain = true
        }

        syncPlotsAndCrops(state: state, catalog: catalog, now: now)
        syncAnimalPens(state: state, catalog: catalog)
        syncProductionBuildings(state: state, catalog: catalog, now: now)
        syncDecorations(state: state, catalog: catalog)
        syncNaturalObstacles(state: state)
        syncCompanionPet(state: state, catalog: catalog)
        rebuildObstacleList(state: state, catalog: catalog)
        blockedNavigationTiles = GridPathfinder.solidBlockedTiles(in: state, catalog: catalog)
        atmosphere.syncClockIfEnabled(now: now)
        #if DEBUG
        if debugOverlayNode.options.isAnyEnabled {
            debugOverlayNode.rebuildStaticOverlays(
                state: state,
                catalog: catalog,
                projection: projection,
                obstacleZones: obstacleZones
            )
        }
        #endif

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

    private func syncPlotsAndCrops(state: FarmState, catalog: GameCatalog, now: Date) {
        let currentPlotIds = Set(state.world.plots.keys)
        for (existingId, node) in plotNodes where !currentPlotIds.contains(existingId) {
            node.removeFromParent()
            plotNodes.removeValue(forKey: existingId)
        }
        for (existingId, cropNode) in cropNodes where !currentPlotIds.contains(existingId) {
            cropNode.removeFromParent()
            cropNodes.removeValue(forKey: existingId)
        }

        var nextCoordMap: [GridCoord: UUID] = [:]
        nextCoordMap.reserveCapacity(state.world.plots.count)

        for (plotId, plot) in state.world.plots {
            nextCoordMap[plot.coord] = plotId
            let worldPos = projection.gridToWorld(plot.coord)

            // 1. Flat ground soil bed in Object Base Layer
            let soilNode: PlotNode
            if let existing = plotNodes[plotId] {
                soilNode = existing
            } else {
                let created = PlotNode(plotId: plotId, projection: projection)
                objectBaseLayer.addChild(created)
                plotNodes[plotId] = created
                soilNode = created
            }
            soilNode.position = worldPos
            soilNode.zPosition = projection.zPosition(for: plot.coord, layer: .farmPlot)
            soilNode.sync(with: plot, catalog: catalog, now: now)

            // 2. Single persistent standing CropEntityNode in Y-Sorted World Layer
            let cropNode: CropEntityNode
            if let existingCrop = cropNodes[plotId] {
                cropNode = existingCrop
            } else {
                let createdCrop = CropEntityNode(plotId: plotId, plotPosition: plot.coord)
                worldEntityLayer.addChild(createdCrop)
                cropNodes[plotId] = createdCrop
                cropNode = createdCrop
            }
            cropNode.position = worldPos
            cropNode.zPosition = projection.ySortedZPosition(worldY: worldPos.y, tieBreaker: 0.2)
            cropNode.sync(with: plot, catalog: catalog, now: now)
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
                worldEntityLayer.addChild(created)
                penNodes[penId] = created
                node = created
            }

            let center = worldCenter(for: rect)
            node.position = center
            node.zPosition = projection.ySortedZPosition(worldY: frontGroundY(for: rect), tieBreaker: 0.4)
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
                worldEntityLayer.addChild(created)
                buildingNodes[instanceId] = created
                node = created
            }

            let center = worldCenter(for: rect)
            node.position = center
            node.zPosition = projection.ySortedZPosition(worldY: frontGroundY(for: rect), tieBreaker: 0.8)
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

        var nextDecoCoords: [GridCoord: UUID] = [:]
        for (instanceId, placed) in state.world.decorations {
            guard let def = catalog.decoration(id: placed.decorationId) else { continue }
            let rect = WorldLayoutQueries.decorationRect(for: placed, definition: def)
            for coord in rect.allCoords {
                nextDecoCoords[coord] = instanceId
            }

            let isFlatPath = def.id == "deco_stone_path"
            let usesDirectional = FarmArtCatalog.decorationUsesDirectionalTextures(decorationId: def.id)
            let spriteName = FarmArtCatalog.decorationSpriteName(decorationId: def.id, rotation: placed.rotation)
            let node: SKNode
            if let existing = decorationNodes[instanceId] {
                node = existing
                if !isFlatPath, usesDirectional,
                   let sprite = node.childNode(withName: "propSprite") as? SKSpriteNode,
                   let nextTex = FarmArtCatalog.texture(named: spriteName) {
                    sprite.texture = nextTex
                }
            } else {
                let width: CGFloat = def.footprint.width >= 2 ? 128 : (usesDirectional ? 88 : 82)
                let created = isFlatPath
                    ? CozyArtworkFactory.makeSunlitPathTile(projection: projection)
                    : CozyArtworkFactory.makePropSprite(named: spriteName, targetWidth: width)
                if isFlatPath {
                    terrainLayer.addChild(created)
                } else {
                    worldEntityLayer.addChild(created)
                }
                decorationNodes[instanceId] = created
                node = created
            }

            let center = worldCenter(for: rect)
            node.position = center
            node.xScale = (!usesDirectional && placed.rotation % 2 != 0) ? -1.0 : 1.0
            if isFlatPath {
                let front = GridCoord(x: rect.maxXExclusive - 1, y: rect.maxYExclusive - 1)
                node.zPosition = projection.zPosition(for: front, layer: .groundOverlay)
            } else {
                node.zPosition = projection.ySortedZPosition(worldY: frontGroundY(for: rect), tieBreaker: 0.5)
            }
        }
        decorationIdByCoord = nextDecoCoords
    }

    private func syncNaturalObstacles(state: FarmState) {
        let validIds = Set(state.world.naturalObstacles.keys)
        for (id, node) in obstacleNodes where !validIds.contains(id) {
            node.removeFromParent()
            obstacleNodes.removeValue(forKey: id)
        }

        obstacleIdByCoord.removeAll(keepingCapacity: true)
        for obstacle in state.world.naturalObstacles.values {
            obstacleIdByCoord[obstacle.coord] = obstacle.id
            let pt = projection.gridToWorld(obstacle.coord)
            let node: SKNode
            if let existing = obstacleNodes[obstacle.id] {
                node = existing
            } else {
                node = CozyArtworkFactory.makeNaturalObstacleNode(kind: obstacle.kind)
                worldEntityLayer.addChild(node)
                obstacleNodes[obstacle.id] = node
            }
            node.position = pt
            node.zPosition = projection.ySortedZPosition(worldY: pt.y, tieBreaker: 0.7)
        }
    }

    private func syncCompanionPet(state: FarmState, catalog: GameCatalog) {
        guard let activePetId = state.pets.activePetId,
              let def = catalog.pet(id: activePetId) else {
            companionPetNode?.removeFromParent()
            companionPetNode = nil
            return
        }

        if let existing = companionPetNode, existing.petId == activePetId {
            return
        }

        let spawnPos = companionPetNode?.position ?? CGPoint(
            x: farmerNode.position.x - 48,
            y: farmerNode.position.y - 10
        )
        companionPetNode?.removeFromParent()

        let petNode = PetCompanionNode(
            petId: def.id,
            followSpeed: CGFloat(def.followSpeed),
            initialPosition: spawnPos
        )
        petNode.zPosition = projection.ySortedZPosition(worldY: spawnPos.y, tieBreaker: 1.8)
        worldEntityLayer.addChild(petNode)
        companionPetNode = petNode
    }

    private func rebuildObstacleList(state: FarmState, catalog: GameCatalog) {
        var obstacles: [(center: CGPoint, radius: CGFloat)] = [
            (worldCenter(for: catalog.world.farmhouseRect), 82),
            (worldCenter(for: catalog.world.orderBoardRect), 64),
            (worldCenter(for: storageBarnRect), 72),
            (worldCenter(for: marketStallRect), 60)
        ]

        for building in state.world.buildings.values {
            if let def = catalog.building(id: building.buildingId) {
                let rect = GridRect(origin: building.origin, size: def.footprint)
                obstacles.append((worldCenter(for: rect), 64))
            }
        }
        for pen in state.world.pens.values {
            if let def = catalog.animal(id: pen.animalId) {
                let rect = GridRect(origin: pen.origin, size: def.penFootprint)
                obstacles.append((worldCenter(for: rect), 72))
            }
        }
        obstacleZones = obstacles
    }

    private func worldCenter(for rect: GridRect) -> CGPoint {
        let topLeft = projection.gridToWorld(rect.origin)
        let bottomRight = projection.gridToWorld(GridCoord(x: rect.maxXExclusive - 1, y: rect.maxYExclusive - 1))
        return CGPoint(x: (topLeft.x + bottomRight.x) * 0.5, y: (topLeft.y + bottomRight.y) * 0.5)
    }

    /// Ground-contact Y reference for a multi-tile footprint used in unified Y-based occlusion.
    private func frontGroundY(for rect: GridRect) -> CGFloat {
        let centerY = worldCenter(for: rect).y
        return centerY - CGFloat(max(1, rect.height - 1)) * (projection.tileHeight * 0.25)
    }

    public func recommendedScale(for viewportSize: CGSize) -> CGFloat {
        let isLandscape = viewportSize.width >= viewportSize.height
        if isLandscape {
            // Wide panoramic village view tailored for iPhone Landscape (852x393) & iPad Landscape (1194x834)
            return viewportSize.height >= 700 ? 0.78 : 0.86
        }
        return 0.95
    }

    public override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        if !hasCenteredCamera, let catalog = currentCatalog {
            centerCameraOnFarm(catalog: catalog)
        }
    }

    public func centerCameraOnFarm(catalog: GameCatalog) {
        let focusCoord = GridCoord(x: 15, y: 14)
        cameraNode.position = clampedCameraPosition(projection.gridToWorld(focusCoord))
        cameraNode.setScale(recommendedScale(for: size))
    }

    // MARK: - Camera Controls

    public func panCamera(byViewDelta delta: CGPoint) {
        isCameraFollowingPlayer = false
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

    public func clampedCameraPosition(_ candidate: CGPoint) -> CGPoint {
        guard let catalog = currentCatalog else { return candidate }
        // Dynamically expand camera bounds cleanly as new Land Zones are unlocked!
        var minGX = catalog.world.startingUnlockedRect.x - 2
        var minGY = catalog.world.startingUnlockedRect.y - 2
        var maxGX = catalog.world.startingUnlockedRect.maxXExclusive + 2
        var maxGY = catalog.world.startingUnlockedRect.maxYExclusive + 2

        if let state = currentState {
            for zoneId in state.world.unlockedZoneIds {
                if let z = catalog.landZone(id: zoneId) {
                    minGX = min(minGX, z.rect.x - 1)
                    minGY = min(minGY, z.rect.y - 1)
                    maxGX = max(maxGX, z.rect.maxXExclusive + 1)
                    maxGY = max(maxGY, z.rect.maxYExclusive + 1)
                }
            }
        }

        let topPt = projection.gridToWorld(GridCoord(x: minGX, y: minGY))
        let botPt = projection.gridToWorld(GridCoord(x: maxGX, y: maxGY))
        let leftPt = projection.gridToWorld(GridCoord(x: minGX, y: maxGY))
        let rightPt = projection.gridToWorld(GridCoord(x: maxGX, y: minGY))

        let clampedX = min(rightPt.x, max(leftPt.x, candidate.x))
        let clampedY = min(topPt.y, max(botPt.y, candidate.y))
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

        if activeTool == .buildMode {
            if let decoId = decorationIdByCoord[coord] {
                onInteraction?(.tappedDecoration(decoId))
                return
            }
            if let buildingId = buildingIdByCoord[coord] {
                onInteraction?(.tappedBuilding(buildingId))
                return
            }
            if let penId = penIdByCoord[coord] {
                onInteraction?(.tappedPen(penId))
                return
            }
        }

        if activeTool.isPlacementTool {
            onInteraction?(.tappedTile(coord))
            return
        }

        if activeTool == .inspect,
           let pet = companionPetNode,
           hypot(point.x - pet.position.x, point.y - (pet.position.y + 18)) <= 34.0 {
            onInteraction?(.tappedCompanionPet(pet.petId))
            return
        }

        if let obstacleId = obstacleIdByCoord[coord] {
            onInteraction?(.tappedObstacle(obstacleId))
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

            // Tapping any locked land zone or signpost opens Expansion immediately!
            if let state = currentState,
               WorldLayoutQueries.isTileInBounds(coord, catalog: catalog),
               !WorldLayoutQueries.isTileUnlocked(coord, state: state, catalog: catalog),
               let zone = catalog.world.landZones.first(where: { $0.rect.contains(coord) }) {
                onInteraction?(.tappedLockedZone(zone.id))
                return
            }

            // Walking on open meadow/paths directs the Farmer smoothly to explore the village!
            if WorldLayoutQueries.isTileInBounds(coord, catalog: catalog) {
                farmerNode.walkTo(point)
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

    // MARK: - Synchronized Farmer Choreography & FX Triggers

    public func playEffects(for events: [GameEvent], state: FarmState, catalog: GameCatalog) {
        for event in events {
            switch event {
            case .cropPlanted(let plotId, _, _):
                if let plot = state.world.plots[plotId] {
                    let pt = projection.gridToWorld(plot.coord)
                    farmerNode.performAction(.planting, targetPosition: pt, duration: 0.52) { [weak self] in
                        guard let self else { return }
                        FarmEffects.spawnPlantPuff(in: self.fxLayer, at: pt)
                    }
                }
            case .cropWatered(let plotId, _):
                if let plot = state.world.plots[plotId] {
                    let pt = projection.gridToWorld(plot.coord)
                    farmerNode.performAction(.watering, targetPosition: pt, duration: 0.62) { [weak self] in
                        guard let self else { return }
                        FarmEffects.spawnWaterSplash(in: self.fxLayer, at: pt)
                    }
                }
            case .cropHarvested(let plotId, let cropId, _, let quantity, let xpGained):
                if let plot = state.world.plots[plotId] {
                    let pt = projection.gridToWorld(plot.coord)
                    let accent = catalog.crop(id: cropId)?.accentColorHex ?? "#F6AE2D"
                    let spriteName = FarmArtCatalog.cropSpriteName(cropId: cropId)
                    farmerNode.performAction(.harvesting, targetPosition: pt, duration: 0.54) { [weak self] in
                        guard let self else { return }
                        FarmEffects.spawnHarvestBurst(
                            in: self.fxLayer,
                            at: pt,
                            accentHex: accent,
                            floatingText: "+\(quantity)  +\(xpGained) XP",
                            itemSpriteName: spriteName
                        )
                    }
                }
            case .penBuilt(let penId, let animalId):
                if let pen = state.world.pens[penId], let def = catalog.animal(id: animalId) {
                    let center = worldCenter(for: GridRect(origin: pen.origin, size: def.penFootprint))
                    FarmEffects.spawnConstructionDust(in: fxLayer, at: center)
                }
            case .animalFed(let penId, let animalId, _):
                if let pen = state.world.pens[penId], let def = catalog.animal(id: animalId) {
                    let center = worldCenter(for: GridRect(origin: pen.origin, size: def.penFootprint))
                    penNodes[penId]?.triggerAllAnimalsInteraction()
                    farmerNode.performAction(.interacting, targetPosition: center, duration: 0.52) { [weak self] in
                        guard let self else { return }
                        FarmEffects.spawnHeartsBurst(in: self.fxLayer, at: center)
                    }
                }
            case .animalProductCollected(let penId, let itemId, let quantity, let xpGained):
                if let pen = state.world.pens[penId], let def = catalog.animal(id: pen.animalId) {
                    let center = worldCenter(for: GridRect(origin: pen.origin, size: def.penFootprint))
                    let spriteName = catalog.item(id: itemId).map { FarmArtCatalog.itemSpriteName(for: $0) }
                    penNodes[penId]?.triggerAllAnimalsInteraction()
                    farmerNode.performAction(.interacting, targetPosition: center, duration: 0.52) { [weak self] in
                        guard let self else { return }
                        FarmEffects.spawnHarvestBurst(
                            in: self.fxLayer,
                            at: center,
                            accentHex: def.accentColorHex,
                            floatingText: "+\(quantity)  +\(xpGained) XP",
                            itemSpriteName: spriteName
                        )
                    }
                }
            case .productionBuildingBuilt(let instanceId, let buildingId):
                if let b = state.world.buildings[instanceId], let def = catalog.building(id: buildingId) {
                    let center = worldCenter(for: GridRect(origin: b.origin, size: def.footprint))
                    FarmEffects.spawnConstructionDust(in: fxLayer, at: center)
                }
            case .recipeEnqueued(let instanceId, _):
                if let b = state.world.buildings[instanceId], let def = catalog.building(id: b.buildingId) {
                    let center = worldCenter(for: GridRect(origin: b.origin, size: def.footprint))
                    farmerNode.performAction(.interacting, targetPosition: center, duration: 0.48)
                }
            case .productionCollected(let instanceId, let buildingId, let itemId, let quantity, let xpGained):
                if let b = state.world.buildings[instanceId], let def = catalog.building(id: buildingId) {
                    let center = worldCenter(for: GridRect(origin: b.origin, size: def.footprint))
                    let spriteName = catalog.item(id: itemId).map { FarmArtCatalog.itemSpriteName(for: $0) }
                    farmerNode.performAction(.interacting, targetPosition: center, duration: 0.50) { [weak self] in
                        guard let self else { return }
                        FarmEffects.spawnHarvestBurst(
                            in: self.fxLayer,
                            at: center,
                            accentHex: def.accentColorHex,
                            floatingText: "+\(quantity)  +\(xpGained) XP",
                            itemSpriteName: spriteName
                        )
                    }
                }
            case .itemSold(_, _, let coinsEarned):
                FarmEffects.spawnCoinsBurst(in: fxLayer, at: cameraNode.position, coinsEarned: coinsEarned)
            case .orderDelivered(_, let coinsEarned, _):
                FarmEffects.spawnCoinsBurst(in: fxLayer, at: cameraNode.position, coinsEarned: coinsEarned)
            case .zoneUnlocked(let zoneId):
                if let zone = catalog.landZone(id: zoneId) {
                    FarmEffects.spawnConstructionDust(in: fxLayer, at: worldCenter(for: zone.rect))
                    pulseCameraCelebration()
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
                FarmEffects.spawnLevelUpCelebration(
                    in: fxLayer,
                    at: cameraNode.position,
                    level: newLevel
                )
                pulseCameraCelebration()
            case .companionPetted, .companionPetSelected, .petAdopted:
                if let pet = companionPetNode {
                    pet.triggerPlayfulReaction(duration: 1.1)
                    FarmEffects.spawnHeartsBurst(in: fxLayer, at: CGPoint(x: pet.position.x, y: pet.position.y + 18))
                }
            case .tileTilled(_, let coord):
                let pt = projection.gridToWorld(coord)
                farmerNode.performAction(.planting, targetPosition: pt, duration: 0.48) { [weak self] in
                    guard let self else { return }
                    FarmEffects.spawnPlantPuff(in: self.fxLayer, at: pt)
                }
            case .plotUntilled(let coord):
                let pt = projection.gridToWorld(coord)
                FarmEffects.spawnPlantPuff(in: fxLayer, at: pt)
            case .obstacleCleared(_, _, let coord, _, let amount, let coins):
                let pt = projection.gridToWorld(coord)
                farmerNode.performAction(.harvesting, targetPosition: pt, duration: 0.50) { [weak self] in
                    guard let self else { return }
                    FarmEffects.spawnConstructionDust(in: self.fxLayer, at: pt)
                    FarmEffects.spawnFloatingBanner(in: self.fxLayer, at: CGPoint(x: pt.x, y: pt.y + 24), text: "+\(coins)  +\(amount)", colorHex: "#FFE156")
                }
            default:
                break
            }
        }
    }

    // MARK: - Lush Painterly Meadow, Paths, Ambient Nature & Y-Sorted Landmarks

    private func rebuildTerrainAndLandmarks(state: FarmState, catalog: GameCatalog) {
        groundLayer.removeAllChildren()
        terrainLayer.removeAllChildren()
        foregroundLayer.removeAllChildren()

        // Remove only previous static landmarks/props/companions (keep persistent farmer/crops/pens/buildings/decor!)
        for node in landmarkNodesByKey.values {
            node.removeFromParent()
        }
        landmarkNodesByKey.removeAll()
        for companion in dynamicCompanionNodes {
            companion.removeFromParent()
        }
        dynamicCompanionNodes.removeAll()

        // 1. Seamless painterly gouache meadow covering the valley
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
                    groundLayer.addChild(patch)
                }
            }
        }

        // 2. Unified Isometric Terrain Tiles across all unlocked rects (Stone courtyard, wild grass, natural dirt, paths)
        var unlockedRects: [GridRect] = [catalog.world.startingUnlockedRect]
        for zoneId in state.world.unlockedZoneIds {
            if let zone = catalog.landZone(id: zoneId) {
                unlockedRects.append(zone.rect)
            }
        }
        for rect in unlockedRects {
            for coord in rect.allCoords {
                let terrain = WorldLayoutQueries.terrainType(at: coord, in: state, catalog: catalog)
                if let tileNode = CozyArtworkFactory.makeTerrainTile(type: terrain, projection: projection) {
                    tileNode.position = projection.gridToWorld(coord)
                    let sub: CGFloat = (terrain == .stoneGround || terrain == .naturalPath) ? -18 : -24
                    tileNode.zPosition = projection.zPosition(for: coord, layer: .groundOverlay, subOffset: sub)
                    terrainLayer.addChild(tileNode)
                }
            }
        }

        // 2b. Subtle swaying ambient meadow grass & clover tufts
        let grassCoords: [GridCoord] = [
            GridCoord(x: 12, y: 13), GridCoord(x: 18, y: 11), GridCoord(x: 19, y: 15),
            GridCoord(x: 15, y: 18), GridCoord(x: 11, y: 15), GridCoord(x: 20, y: 18),
            GridCoord(x: 16, y: 11), GridCoord(x: 14, y: 19)
        ]
        for (idx, coord) in grassCoords.enumerated() {
            let tuft = CozyArtworkFactory.makeAmbientGrassTuft(phaseOffset: Double(idx) * 0.25)
            tuft.position = projection.gridToWorld(coord)
            tuft.zPosition = projection.zPosition(for: coord, layer: .groundOverlay, subOffset: -5)
            terrainLayer.addChild(tuft)
        }

        // 3. Y-Sorted Hero Landmarks in Unified World Layer (+ warm twilight lantern glow)
        // Starter village starts cleanly with ONLY 1 House (Farmhouse) + roadside Order Signpost;
        // players build, move, or demolish all factories, animal barns & fences freely!
        var landmarkLanterns: [SKSpriteNode] = []

        let fhRect = catalog.world.farmhouseRect
        let farmhouse = CozyArtworkFactory.makeFarmhouseNode()
        let fhGlow = CozyArtworkFactory.makeLanternGlow(width: 126, offset: CGPoint(x: 8, y: 18))
        farmhouse.addChild(fhGlow)
        landmarkLanterns.append(fhGlow)
        farmhouse.position = worldCenter(for: fhRect)
        farmhouse.zPosition = projection.ySortedZPosition(worldY: frontGroundY(for: fhRect), tieBreaker: 0.8)
        worldEntityLayer.addChild(farmhouse)
        landmarkNodesByKey["farmhouse"] = farmhouse

        let obRect = catalog.world.orderBoardRect
        let orderBoard = CozyArtworkFactory.makeOrderBoardNode()
        orderBoard.position = worldCenter(for: obRect)
        orderBoard.zPosition = projection.ySortedZPosition(worldY: frontGroundY(for: obRect), tieBreaker: 0.8)
        worldEntityLayer.addChild(orderBoard)
        landmarkNodesByKey["orderBoard"] = orderBoard

        atmosphere.registerLanternGlows(landmarkLanterns)

        // 4. Animated Pond with water surface ripples in Terrain Layer
        let pondCoord = GridCoord(x: 22, y: 12)
        if !WorldLayoutQueries.isTileUnlocked(pondCoord, state: state, catalog: catalog) {
            let pond = CozyArtworkFactory.makePondNode()
            pond.position = projection.gridToWorld(pondCoord)
            pond.zPosition = projection.zPosition(for: pondCoord, layer: .groundOverlay, subOffset: 5)
            terrainLayer.addChild(pond)
        }

        // 5. Living Villager Mina strolling smoothly with live Y-depth sorting!
        // (Pets are now full A*-navigating PetCompanionNode entities!)
        let companions: [(String, GridCoord, CGFloat, CGPoint)] = [
            ("char_girl", GridCoord(x: 15, y: 12), 54, CGPoint(x: 42, y: -22))
        ]
        for (spriteName, coord, width, patrol) in companions {
            let companionNode = CozyArtworkFactory.makeChibiCompanionNode(
                spriteName: spriteName,
                targetWidth: width,
                patrolOffset: patrol
            )
            let pt = projection.gridToWorld(coord)
            companionNode.position = pt
            companionNode.zPosition = projection.ySortedZPosition(worldY: pt.y, tieBreaker: 1.5)
            worldEntityLayer.addChild(companionNode)
            dynamicCompanionNodes.append(companionNode)
        }

        // 6. Framing Trees, Wishing Well, Rocks, Berry Bushes, Wildflowers & Fences in Unified Y-Sorted World Layer
        let decorativeProps: [(String, String, GridCoord, CGFloat)] = [
            ("tree_nw", "prop_oak_tree", GridCoord(x: 9, y: 8), 146),
            ("tree_n", "prop_apple_tree", GridCoord(x: 14, y: 9), 138),
            ("tree_ne", "prop_oak_tree", GridCoord(x: 19, y: 9), 142),
            ("tree_w", "prop_apple_tree", GridCoord(x: 8, y: 15), 136),
            ("tree_sw", "prop_oak_tree", GridCoord(x: 9, y: 21), 148),
            ("tree_e1", "prop_apple_tree", GridCoord(x: 22, y: 15), 140),
            ("tree_e2", "prop_oak_tree", GridCoord(x: 22, y: 19), 144),
            ("tree_s", "prop_apple_tree", GridCoord(x: 16, y: 22), 136),
            ("well", "prop_wishing_well", GridCoord(x: 11, y: 9), 94),
            ("fence_n", "prop_fence_flowers", GridCoord(x: 16, y: 9), 118),
            ("fence_s", "prop_fence_flowers", GridCoord(x: 11, y: 21), 118),
            ("bush_1", "prop_berry_bush", GridCoord(x: 13, y: 9), 74),
            ("bush_2", "prop_berry_bush", GridCoord(x: 21, y: 9), 70),
            ("rocks", "prop_rocks", GridCoord(x: 22, y: 10), 82),
            ("flowers_1", "prop_wildflowers", GridCoord(x: 18, y: 9), 72),
            ("flowers_2", "prop_wildflowers", GridCoord(x: 9, y: 16), 70),
            ("flowers_3", "prop_wildflowers", GridCoord(x: 19, y: 22), 74)
        ]
        for (key, propName, coord, width) in decorativeProps {
            if !catalog.world.startingUnlockedRect.contains(coord) &&
                WorldLayoutQueries.isTileUnlocked(coord, state: state, catalog: catalog) {
                continue
            }
            let prop = CozyArtworkFactory.makePropSprite(named: propName, targetWidth: width)
            let pt = projection.gridToWorld(coord)
            prop.position = pt
            prop.zPosition = projection.ySortedZPosition(worldY: pt.y, tieBreaker: 0.6)
            worldEntityLayer.addChild(prop)
            landmarkNodesByKey[key] = prop
        }

        // 7. Locked Zone Signposts & Trees
        for zone in catalog.world.landZones where !state.world.unlockedZoneIds.contains(zone.id) {
            let center = GridCoord(x: zone.rect.x + zone.rect.width / 2, y: zone.rect.y + zone.rect.height / 2)
            let treeCoord = GridCoord(x: center.x - 1, y: center.y - 1)
            let treePt = projection.gridToWorld(treeCoord)
            let tree = CozyArtworkFactory.makePropSprite(named: "prop_oak_tree", targetWidth: 132)
            tree.position = treePt
            tree.zPosition = projection.ySortedZPosition(worldY: treePt.y, tieBreaker: 0.6)
            worldEntityLayer.addChild(tree)
            landmarkNodesByKey["zone_tree_\(zone.id)"] = tree

            let signPt = projection.gridToWorld(center)
            let sign = CozyArtworkFactory.makeLockedZoneSign(zone: zone, language: state.player.language)
            sign.position = signPt
            sign.zPosition = projection.ySortedZPosition(worldY: signPt.y, tieBreaker: 1.0)
            worldEntityLayer.addChild(sign)
            landmarkNodesByKey["zone_sign_\(zone.id)"] = sign
        }

        // 8. Slow drifting sunlit clouds + Living Wildlife (Butterflies, Songbirds, Evening Fireflies)
        let cloud1 = CozyArtworkFactory.makeDriftingCloud(startX: centerWorld.x - 520, y: centerWorld.y + 220, spanWidth: 1200, duration: 48)
        let cloud2 = CozyArtworkFactory.makeDriftingCloud(startX: centerWorld.x - 120, y: centerWorld.y - 140, spanWidth: 1200, duration: 62)
        foregroundLayer.addChild(cloud1)
        foregroundLayer.addChild(cloud2)
        wildlife.populate(in: foregroundLayer, centerWorld: centerWorld)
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
        "\(activeTool)_\(state.world.unlockedZoneIds.count)_\(state.world.plots.count)_\(state.world.pens.count)_\(state.world.buildings.count)_\(state.world.decorations.count)_\(state.world.naturalObstacles.count)"
    }

    private func placementFootprint(catalog: GameCatalog) -> GridSize? {
        switch activeTool {
        case .hoe, .placeNewPlot:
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
                if valid && activeTool == .hoe {
                    let terrain = WorldLayoutQueries.terrainType(at: coord, in: state, catalog: catalog)
                    if !terrain.isTillable { valid = false }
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

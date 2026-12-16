import Foundation

public enum WorldLayoutQueries {
    /// Canonical village landmark footprints shared identically between Core logic, A* pathfinding, and SpriteKit rendering.
    public static let storageBarnRect = GridRect(x: 7, y: 11, width: 3, height: 3)
    public static let marketStallRect = GridRect(x: 8, y: 18, width: 2, height: 2)

    /// Natural stone courtyard extending 1 tile around the Farmhouse front/east porch — prevents crops under the house!
    public static func farmhouseCourtyardRect(catalog: GameCatalog) -> GridRect {
        let fh = catalog.world.farmhouseRect
        return GridRect(x: fh.x, y: fh.y, width: fh.width + 1, height: fh.height + 1)
    }

    public static func isTileInBounds(_ coord: GridCoord, catalog: GameCatalog) -> Bool {
        coord.x >= 0 &&
        coord.y >= 0 &&
        coord.x < catalog.world.gridWidth &&
        coord.y < catalog.world.gridHeight
    }

    public static func isTileUnlocked(_ coord: GridCoord, state: FarmState, catalog: GameCatalog) -> Bool {
        if catalog.world.startingUnlockedRect.contains(coord) {
            return true
        }
        for zoneId in state.world.unlockedZoneIds {
            if let zone = catalog.landZone(id: zoneId), zone.rect.contains(coord) {
                return true
            }
        }
        return false
    }

    /// Unified Isometric Grid neighbor lookup (4-way orthogonal or 8-way with diagonals).
    public static func gridNeighbors(
        of coord: GridCoord,
        includeDiagonals: Bool = false,
        catalog: GameCatalog
    ) -> [GridCoord] {
        let offsets: [(Int, Int)] = includeDiagonals
            ? [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)]
            : [(1, 0), (-1, 0), (0, 1), (0, -1)]
        return offsets.compactMap { dx, dy in
            let next = GridCoord(x: coord.x + dx, y: coord.y + dy)
            return isTileInBounds(next, catalog: catalog) ? next : nil
        }
    }

    /// Resolves the logical terrain type of any tile on the unified grid.
    public static func terrainType(
        at coord: GridCoord,
        in state: FarmState,
        catalog: GameCatalog
    ) -> TerrainType {
        if state.world.plots.values.contains(where: { $0.coord == coord }) {
            return .tilledSoil
        }
        if let override = state.world.terrainOverrides[coord.terrainStorageKey] {
            return override
        }
        if farmhouseCourtyardRect(catalog: catalog).contains(coord) || catalog.world.orderBoardRect.contains(coord) {
            return .stoneGround
        }
        // Natural footpath connecting Farmhouse stone courtyard -> Garden & Order Board
        if (coord.x == 13 && (13...16).contains(coord.y))
            || (coord.y == 13 && (14...16).contains(coord.x))
            || (coord.x == 12 && (16...18).contains(coord.y)) {
            return .naturalPath
        }
        // Deterministic cozy natural meadow variation (grass, wildGrass, small dirt patches)
        let hash = abs((coord.x * 73856093) ^ (coord.y * 19349663)) % 17
        if hash == 0 || hash == 1 || hash == 2 {
            return .wildGrass
        }
        if hash == 3 {
            return .dirt
        }
        return .grass
    }

    /// Authoritative single-tile occupancy inspection separating visual bounds from logical grid occupancy.
    public static func occupancyKind(
        at coord: GridCoord,
        in state: FarmState,
        catalog: GameCatalog
    ) -> GridOccupancyKind {
        guard isTileInBounds(coord, catalog: catalog) else { return .outOfBounds }
        if catalog.world.farmhouseRect.contains(coord) { return .farmhouse }
        if catalog.world.orderBoardRect.contains(coord) { return .orderBoard }
        if storageBarnRect.contains(coord) { return .storageBarn }
        if marketStallRect.contains(coord) { return .marketStall }
        guard isTileUnlocked(coord, state: state, catalog: catalog) else { return .locked }
        if farmhouseCourtyardRect(catalog: catalog).contains(coord) { return .courtyardStone }

        if let plot = state.world.plots.values.first(where: { $0.coord == coord }) {
            return .farmPlot(plot.id)
        }
        if let obs = state.world.naturalObstacles.values.first(where: { $0.coord == coord }) {
            return .naturalObstacle(obs.id)
        }
        for pen in state.world.pens.values {
            if let def = catalog.animal(id: pen.animalId),
               GridRect(origin: pen.origin, size: def.penFootprint).contains(coord) {
                return .animalPen(pen.id)
            }
        }
        for building in state.world.buildings.values {
            if let def = catalog.building(id: building.buildingId),
               GridRect(origin: building.origin, size: def.footprint).contains(coord) {
                return .productionBuilding(building.id)
            }
        }
        for deco in state.world.decorations.values {
            if let def = catalog.decoration(id: deco.decorationId),
               decorationRect(for: deco, definition: def).contains(coord) {
                return .decoration(deco.id)
            }
        }
        return .empty
    }

    public static func decorationRect(for placed: PlacedDecorationState, definition: DecorationDefinition) -> GridRect {
        let rotated = (placed.rotation % 2 != 0)
        let size = rotated
            ? GridSize(width: definition.footprint.height, height: definition.footprint.width)
            : definition.footprint
        return GridRect(origin: placed.origin, size: size)
    }

    public static func occupiedRects(
        in state: FarmState,
        catalog: GameCatalog,
        ignoringEntityId: UUID? = nil
    ) -> [GridRect] {
        var rects: [GridRect] = [
            farmhouseCourtyardRect(catalog: catalog),
            catalog.world.orderBoardRect,
            storageBarnRect,
            marketStallRect
        ]

        for plot in state.world.plots.values where plot.id != ignoringEntityId {
            rects.append(GridRect(origin: plot.coord, size: GridSize(width: 1, height: 1)))
        }

        for obs in state.world.naturalObstacles.values where obs.id != ignoringEntityId {
            rects.append(GridRect(origin: obs.coord, size: GridSize(width: 1, height: 1)))
        }

        for pen in state.world.pens.values where pen.id != ignoringEntityId {
            if let def = catalog.animal(id: pen.animalId) {
                rects.append(GridRect(origin: pen.origin, size: def.penFootprint))
            }
        }

        for building in state.world.buildings.values where building.id != ignoringEntityId {
            if let def = catalog.building(id: building.buildingId) {
                rects.append(GridRect(origin: building.origin, size: def.footprint))
            }
        }

        for deco in state.world.decorations.values where deco.id != ignoringEntityId {
            if let def = catalog.decoration(id: deco.decorationId) {
                rects.append(decorationRect(for: deco, definition: def))
            }
        }

        return rects
    }

    public static func validatePlacement(
        rect: GridRect,
        in state: FarmState,
        catalog: GameCatalog,
        ignoringEntityId: UUID? = nil
    ) -> Result<Void, GameError> {
        let coords = rect.allCoords

        // 1. Validate world bounds across the entire footprint first
        for coord in coords {
            guard isTileInBounds(coord, catalog: catalog) else {
                return .failure(.tileOutOfBounds(coord))
            }
        }

        // 2. Validate that all tiles belong to unlocked land
        for coord in coords {
            guard isTileUnlocked(coord, state: state, catalog: catalog) else {
                return .failure(.tileLocked(coord))
            }
        }

        // 3. Validate no overlap with fixed landmarks, stone courtyard, obstacles, or placed entities
        let occupied = occupiedRects(in: state, catalog: catalog, ignoringEntityId: ignoringEntityId)
        for existing in occupied where existing.intersects(rect) {
            return .failure(.tileOccupied(rect.origin))
        }

        return .success(())
    }

    public static func totalCharmScore(in state: FarmState, catalog: GameCatalog) -> Int {
        state.world.decorations.values.reduce(into: 0) { total, placed in
            if let def = catalog.decoration(id: placed.decorationId) {
                total += def.charmScore
            }
        }
    }
}

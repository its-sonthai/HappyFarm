import Foundation

public enum WorldLayoutQueries {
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

    public static func occupiedRects(
        in state: FarmState,
        catalog: GameCatalog,
        ignoringEntityId: UUID? = nil
    ) -> [GridRect] {
        var rects: [GridRect] = [
            catalog.world.farmhouseRect,
            catalog.world.orderBoardRect
        ]

        for plot in state.world.plots.values where plot.id != ignoringEntityId {
            rects.append(GridRect(origin: plot.coord, size: GridSize(width: 1, height: 1)))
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
                rects.append(GridRect(origin: deco.origin, size: def.footprint))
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

        // 3. Validate no overlap with fixed landmarks or placed entities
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

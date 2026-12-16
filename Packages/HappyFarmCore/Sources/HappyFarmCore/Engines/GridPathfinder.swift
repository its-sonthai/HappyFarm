import Foundation

/// Pure deterministic A* pathfinding over the 2D Isometric Grid.
/// Prevents corner-cutting through solid buildings/fences, gracefully resolves blocked goals
/// to the nearest walkable neighbor, and simplifies collinear segments for smooth movement.
public enum GridPathfinder {
    private static let orthogonalDirs: [(Int, Int, Int)] = [
        (1, 0, 10), (-1, 0, 10), (0, 1, 10), (0, -1, 10)
    ]

    private static let diagonalDirs: [(Int, Int, Int)] = [
        (1, 1, 14), (1, -1, 14), (-1, 1, 14), (-1, -1, 14)
    ]

    /// Computes a collision-free tile path from `start` toward `goal` inside `bounds`.
    /// Returns an array of tiles excluding `start` (starting at the first step), or `[]` if unreachable or already at goal.
    public static func findPath(
        from start: GridCoord,
        to rawGoal: GridCoord,
        blocked: Set<GridCoord>,
        bounds: GridSize,
        allowDiagonals: Bool = true,
        maxVisited: Int = 512
    ) -> [GridCoord] {
        guard isInBounds(start, bounds: bounds) else { return [] }

        let goal = resolveNearestWalkable(around: rawGoal, from: start, blocked: blocked, bounds: bounds)
        guard let goal, start != goal else { return [] }

        var openSet: Set<GridCoord> = [start]
        var closedSet: Set<GridCoord> = []
        var cameFrom: [GridCoord: GridCoord] = [:]
        var gScore: [GridCoord: Int] = [start: 0]
        var fScore: [GridCoord: Int] = [start: heuristic(start, goal)]

        let dirs = allowDiagonals ? (orthogonalDirs + diagonalDirs) : orthogonalDirs
        var visitedCount = 0

        while !openSet.isEmpty && visitedCount < maxVisited {
            guard let current = openSet.min(by: { lhs, rhs in
                let fl = fScore[lhs, default: Int.max]
                let fr = fScore[rhs, default: Int.max]
                if fl != fr { return fl < fr }
                return (lhs.y, lhs.x) < (rhs.y, rhs.x)
            }) else {
                break
            }

            if current == goal {
                return simplifyPath(reconstructPath(cameFrom: cameFrom, current: current))
            }

            openSet.remove(current)
            closedSet.insert(current)
            visitedCount += 1

            let currentG = gScore[current, default: Int.max]

            for (dx, dy, moveCost) in dirs {
                let neighbor = GridCoord(x: current.x + dx, y: current.y + dy)
                guard isInBounds(neighbor, bounds: bounds),
                      !closedSet.contains(neighbor),
                      !blocked.contains(neighbor) else {
                    continue
                }

                // Prevent diagonal corner-cutting past solid buildings/fences!
                if dx != 0 && dy != 0 {
                    let sideA = GridCoord(x: current.x + dx, y: current.y)
                    let sideB = GridCoord(x: current.x, y: current.y + dy)
                    if blocked.contains(sideA) || blocked.contains(sideB) {
                        continue
                    }
                }

                let tentativeG = currentG + moveCost
                if tentativeG < gScore[neighbor, default: Int.max] {
                    cameFrom[neighbor] = current
                    gScore[neighbor] = tentativeG
                    fScore[neighbor] = tentativeG + heuristic(neighbor, goal)
                    openSet.insert(neighbor)
                }
            }
        }

        return []
    }

    /// Computes all solid obstacle tiles (buildings, pens, solid decorations) for pathfinding navigation.
    /// Open tilled plots and path tiles remain walkable so Farmer & Pet can walk cleanly alongside garden beds!
    public static func solidBlockedTiles(
        in state: FarmState,
        catalog: GameCatalog,
        extraBlockedRects: [GridRect] = []
    ) -> Set<GridCoord> {
        var blocked: Set<GridCoord> = []

        func addRect(_ rect: GridRect) {
            for coord in rect.allCoords {
                blocked.insert(coord)
            }
        }

        addRect(catalog.world.farmhouseRect)
        addRect(catalog.world.orderBoardRect)
        addRect(WorldLayoutQueries.storageBarnRect)
        addRect(WorldLayoutQueries.marketStallRect)
        for rect in extraBlockedRects {
            addRect(rect)
        }

        for obs in state.world.naturalObstacles.values {
            blocked.insert(obs.coord)
        }

        for pen in state.world.pens.values {
            if let def = catalog.animal(id: pen.animalId) {
                addRect(GridRect(origin: pen.origin, size: def.penFootprint))
            }
        }

        for building in state.world.buildings.values {
            if let def = catalog.building(id: building.buildingId) {
                addRect(GridRect(origin: building.origin, size: def.footprint))
            }
        }

        for deco in state.world.decorations.values {
            // Flat stone paths & daisy flowerbeds are walkable; fences/wells/benches/lamps block movement
            if deco.decorationId == "deco_stone_path" || deco.decorationId == "deco_daisy_patch" {
                continue
            }
            if let def = catalog.decoration(id: deco.decorationId) {
                addRect(GridRect(origin: deco.origin, size: def.footprint))
            }
        }

        return blocked
    }

    /// Finds the nearest walkable tile if the target tile itself is occupied (e.g., Farmer right next to a building).
    private static func resolveNearestWalkable(
        around target: GridCoord,
        from start: GridCoord,
        blocked: Set<GridCoord>,
        bounds: GridSize
    ) -> GridCoord? {
        if isInBounds(target, bounds: bounds) && !blocked.contains(target) {
            return target
        }

        var best: GridCoord?
        var bestDist = Int.max
        for radius in 1...3 {
            for dy in -radius...radius {
                for dx in -radius...radius {
                    let cand = GridCoord(x: target.x + dx, y: target.y + dy)
                    guard isInBounds(cand, bounds: bounds), !blocked.contains(cand) else { continue }
                    let dist = abs(cand.x - target.x) * 10 + abs(cand.y - target.y) * 10
                        + abs(cand.x - start.x) + abs(cand.y - start.y)
                    if dist < bestDist {
                        bestDist = dist
                        best = cand
                    }
                }
            }
            if best != nil { return best }
        }
        return nil
    }

    private static func isInBounds(_ coord: GridCoord, bounds: GridSize) -> Bool {
        coord.x >= 0 && coord.y >= 0 && coord.x < bounds.width && coord.y < bounds.height
    }

    /// Octile distance heuristic admissible for 8-direction movement (orthogonal = 10, diagonal = 14).
    private static func heuristic(_ a: GridCoord, _ b: GridCoord) -> Int {
        let dx = abs(a.x - b.x)
        let dy = abs(a.y - b.y)
        return 10 * (dx + dy) - 6 * min(dx, dy)
    }

    private static func reconstructPath(cameFrom: [GridCoord: GridCoord], current: GridCoord) -> [GridCoord] {
        var path: [GridCoord] = [current]
        var cursor = current
        while let prev = cameFrom[cursor] {
            cursor = prev
            path.append(cursor)
        }
        path.reverse()
        // Drop start tile so index 0 is the immediate next waypoint
        if !path.isEmpty {
            path.removeFirst()
        }
        return path
    }

    /// Collapses consecutive collinear tiles so the pet glides cleanly along straight & diagonal runs.
    private static func simplifyPath(_ raw: [GridCoord]) -> [GridCoord] {
        guard raw.count > 2 else { return raw }
        var simplified: [GridCoord] = [raw[0]]
        for idx in 1..<(raw.count - 1) {
            let prev = simplified[simplified.count - 1]
            let curr = raw[idx]
            let next = raw[idx + 1]
            let dx1 = curr.x - prev.x
            let dy1 = curr.y - prev.y
            let dx2 = next.x - curr.x
            let dy2 = next.y - curr.y
            if dx1 != dx2 || dy1 != dy2 {
                simplified.append(curr)
            }
        }
        simplified.append(raw[raw.count - 1])
        return simplified
    }
}

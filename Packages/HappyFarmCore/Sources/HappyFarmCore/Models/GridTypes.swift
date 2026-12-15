import Foundation

public struct GridCoord: Codable, Equatable, Hashable, Sendable {
    public let x: Int
    public let y: Int

    public init(x: Int, y: Int) {
        self.x = x
        self.y = y
    }

    public func offset(dx: Int, dy: Int) -> GridCoord {
        GridCoord(x: x + dx, y: y + dy)
    }
}

public struct GridSize: Codable, Equatable, Hashable, Sendable {
    public let width: Int
    public let height: Int

    public init(width: Int, height: Int) {
        self.width = width
        self.height = height
    }

    public var area: Int {
        width * height
    }
}

public struct GridRect: Codable, Equatable, Hashable, Sendable {
    public let x: Int
    public let y: Int
    public let width: Int
    public let height: Int

    public init(x: Int, y: Int, width: Int, height: Int) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public init(origin: GridCoord, size: GridSize) {
        self.x = origin.x
        self.y = origin.y
        self.width = size.width
        self.height = size.height
    }

    public var minX: Int { x }
    public var maxXExclusive: Int { x + width }
    public var minY: Int { y }
    public var maxYExclusive: Int { y + height }

    public var origin: GridCoord { GridCoord(x: x, y: y) }
    public var size: GridSize { GridSize(width: width, height: height) }

    public func contains(_ coord: GridCoord) -> Bool {
        coord.x >= minX && coord.x < maxXExclusive && coord.y >= minY && coord.y < maxYExclusive
    }

    public func intersects(_ other: GridRect) -> Bool {
        minX < other.maxXExclusive &&
        maxXExclusive > other.minX &&
        minY < other.maxYExclusive &&
        maxYExclusive > other.minY
    }

    public var allCoords: [GridCoord] {
        guard width > 0, height > 0 else { return [] }
        var result: [GridCoord] = []
        result.reserveCapacity(width * height)
        for cy in minY..<maxYExclusive {
            for cx in minX..<maxXExclusive {
                result.append(GridCoord(x: cx, y: cy))
            }
        }
        return result
    }
}

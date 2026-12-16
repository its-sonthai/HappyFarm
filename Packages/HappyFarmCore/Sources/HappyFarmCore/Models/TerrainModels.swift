import Foundation

public enum TerrainType: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case stoneGround
    case grass
    case wildGrass
    case dirt
    case naturalPath
    case tilledSoil

    /// True if the Hoe tool can till this natural ground into a crop plot.
    public var isTillable: Bool {
        switch self {
        case .grass, .wildGrass, .dirt:
            return true
        case .stoneGround, .naturalPath, .tilledSoil:
            return false
        }
    }
}

public enum ClearingToolKind: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case hoe
    case shovel
    case axe
    case pickaxe
}

public enum NaturalObstacleKind: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case wildBush
    case boulder
    case oldTree
    case log

    public var requiredTool: ClearingToolKind {
        switch self {
        case .boulder:
            return .pickaxe
        case .wildBush, .oldTree, .log:
            return .axe
        }
    }

    public var rewardMaterialId: String {
        switch self {
        case .boulder:
            return "stone"
        case .wildBush, .oldTree, .log:
            return "wood"
        }
    }

    public var rewardMaterialAmount: Int {
        switch self {
        case .oldTree: return 2
        case .boulder, .wildBush, .log: return 1
        }
    }

    public var rewardCoins: Int {
        switch self {
        case .oldTree: return 15
        case .boulder: return 12
        case .wildBush: return 8
        case .log: return 10
        }
    }

    public var rewardXP: Int {
        switch self {
        case .oldTree: return 6
        case .boulder: return 5
        case .wildBush, .log: return 4
        }
    }
}

public struct NaturalObstacleState: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public let kind: NaturalObstacleKind
    public var coord: GridCoord
    public var zoneId: String?

    public init(id: UUID = UUID(), kind: NaturalObstacleKind, coord: GridCoord, zoneId: String? = nil) {
        self.id = id
        self.kind = kind
        self.coord = coord
        self.zoneId = zoneId
    }
}

public enum GridOccupancyKind: Equatable, Hashable, Sendable {
    case empty
    case outOfBounds
    case locked
    case farmhouse
    case orderBoard
    case storageBarn
    case marketStall
    case courtyardStone
    case farmPlot(UUID)
    case animalPen(UUID)
    case productionBuilding(UUID)
    case decoration(UUID)
    case naturalObstacle(UUID)

    public var blocksConstruction: Bool {
        switch self {
        case .empty:
            return false
        default:
            return true
        }
    }
}

public extension GridCoord {
    var terrainStorageKey: String { "\(x),\(y)" }
}

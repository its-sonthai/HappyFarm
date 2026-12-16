#if DEBUG
import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit

public struct SceneDebugOverlayOptions: Equatable, Hashable, Sendable {
    public var showGridOverlay: Bool = false
    public var showCollisionBoxes: Bool = false
    public var showOccupancyMap: Bool = false
    public var showNavigationPaths: Bool = false
    public var showEntityPositions: Bool = false

    public var isAnyEnabled: Bool {
        showGridOverlay || showCollisionBoxes || showOccupancyMap || showNavigationPaths || showEntityPositions
    }

    public init() {}
}

/// Strictly `#if DEBUG` visual overlay rendering isometric grid lines, collision circles,
/// occupancy heatmap, A* pet navigation paths, and live entity position markers.
@MainActor
public final class SceneDebugOverlayNode: SKNode {
    private let staticLayer = SKNode()
    private let dynamicLayer = SKNode()

    public var options = SceneDebugOverlayOptions()

    public override init() {
        super.init()
        zPosition = 92_000
        addChild(staticLayer)
        addChild(dynamicLayer)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func rebuildStaticOverlays(
        state: FarmState,
        catalog: GameCatalog,
        projection: IsometricProjection,
        obstacleZones: [(center: CGPoint, radius: CGFloat)]
    ) {
        staticLayer.removeAllChildren()
        guard options.showGridOverlay || options.showOccupancyMap || options.showCollisionBoxes else { return }

        let diamond = CozyArtworkFactory.makeDiamondPath(projection: projection, scale: 0.96)

        if options.showGridOverlay || options.showOccupancyMap {
            for y in 0..<catalog.world.gridHeight {
                for x in 0..<catalog.world.gridWidth {
                    let coord = GridCoord(x: x, y: y)
                    let occ = WorldLayoutQueries.occupancyKind(at: coord, in: state, catalog: catalog)
                    if !options.showGridOverlay && occ == .locked { continue }

                    let tile = SKShapeNode(path: diamond)
                    tile.position = projection.gridToWorld(coord)

                    if options.showOccupancyMap {
                        switch occ {
                        case .empty:
                            tile.fillColor = SKColor(happyFarmHex: "#4CD964", alpha: 0.14)
                        case .locked, .outOfBounds:
                            tile.fillColor = SKColor(happyFarmHex: "#8E8E93", alpha: 0.14)
                        case .farmPlot:
                            tile.fillColor = SKColor(happyFarmHex: "#5AC8FA", alpha: 0.28)
                        default:
                            tile.fillColor = SKColor(happyFarmHex: "#FF3B30", alpha: 0.30)
                        }
                    } else {
                        tile.fillColor = .clear
                    }

                    tile.strokeColor = options.showGridOverlay
                        ? SKColor(happyFarmHex: "#FFFFFF", alpha: 0.32)
                        : .clear
                    tile.lineWidth = 1.0
                    staticLayer.addChild(tile)
                }
            }
        }

        if options.showCollisionBoxes {
            for obs in obstacleZones {
                let circle = SKShapeNode(circleOfRadius: obs.radius)
                circle.position = obs.center
                circle.fillColor = SKColor(happyFarmHex: "#FF9500", alpha: 0.14)
                circle.strokeColor = SKColor(happyFarmHex: "#FF3B30", alpha: 0.85)
                circle.lineWidth = 2.0
                staticLayer.addChild(circle)
            }
        }
    }

    public func updateDynamicOverlays(
        farmerPosition: CGPoint,
        petNode: PetCompanionNode?,
        projection: IsometricProjection
    ) {
        dynamicLayer.removeAllChildren()
        guard options.showNavigationPaths || options.showEntityPositions else { return }

        if options.showNavigationPaths, let pet = petNode, !pet.activePathCoords.isEmpty {
            let path = CGMutablePath()
            path.move(to: pet.position)
            for coord in pet.activePathCoords {
                let pt = projection.gridToWorld(coord)
                path.addLine(to: pt)
                let dot = SKShapeNode(circleOfRadius: 4)
                dot.position = pt
                dot.fillColor = SKColor(happyFarmHex: "#00E5FF")
                dot.strokeColor = .clear
                dynamicLayer.addChild(dot)
            }
            let line = SKShapeNode(path: path)
            line.strokeColor = SKColor(happyFarmHex: "#00E5FF", alpha: 0.90)
            line.lineWidth = 2.6
            dynamicLayer.addChild(line)
        }

        if options.showEntityPositions {
            addEntityMarker(at: farmerPosition, label: "FARMER", hex: "#FFD60A", projection: projection)
            if let pet = petNode {
                addEntityMarker(at: pet.position, label: "PET(\(pet.animationState.rawValue))", hex: "#00E5FF", projection: projection)
            }
        }
    }

    private func addEntityMarker(at pos: CGPoint, label: String, hex: String, projection: IsometricProjection) {
        let dot = SKShapeNode(circleOfRadius: 5)
        dot.position = pos
        dot.fillColor = SKColor(happyFarmHex: hex)
        dot.strokeColor = .black
        dot.lineWidth = 1.2
        dynamicLayer.addChild(dot)

        let grid = projection.worldToGrid(pos)
        let txt = SKLabelNode(fontNamed: "Menlo-Bold")
        txt.fontSize = 9
        txt.fontColor = SKColor(happyFarmHex: hex)
        txt.text = "\(label) [\(grid.x),\(grid.y)]"
        txt.position = CGPoint(x: pos.x, y: pos.y + 10)
        dynamicLayer.addChild(txt)
    }
}
#endif

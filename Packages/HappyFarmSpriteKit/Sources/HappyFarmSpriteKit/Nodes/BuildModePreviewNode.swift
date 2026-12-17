import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit

/// Renders a live Build Mode ghost preview over isometric grid tiles with green (valid) or coral-red (invalid) footprints.
@MainActor
public final class BuildModePreviewNode: SKNode {
    private let tileGroup = SKNode()
    private let ghostSpriteContainer = SKNode()
    private var currentGhostSprite: SKSpriteNode?

    public private(set) var previewOrigin: GridCoord?
    public private(set) var previewRotation: Int = 0
    public private(set) var isCurrentPlacementValid: Bool = false

    public override init() {
        super.init()
        tileGroup.zPosition = 1
        ghostSpriteContainer.zPosition = 2
        addChild(tileGroup)
        addChild(ghostSpriteContainer)
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func updatePreview(
        spriteName: String,
        origin: GridCoord,
        footprint: GridSize,
        rotation: Int,
        isValid: Bool,
        usesDirectionalTexture: Bool = false,
        projection: IsometricProjection
    ) {
        self.previewOrigin = origin
        self.previewRotation = ((rotation % 4) + 4) % 4
        self.isCurrentPlacementValid = isValid
        self.isHidden = false

        let effSize = (self.previewRotation % 2 != 0)
            ? GridSize(width: footprint.height, height: footprint.width)
            : footprint
        let rect = GridRect(origin: origin, size: effSize)

        tileGroup.removeAllChildren()
        let diamond = CozyArtworkFactory.makeDiamondPath(projection: projection, scale: 0.90)
        let fillHex = isValid ? "#57D163" : "#EF5B5B"
        let strokeHex = isValid ? "#2E8A38" : "#B52D2D"

        for coord in rect.allCoords {
            let marker = SKShapeNode(path: diamond)
            marker.fillColor = SKColor(happyFarmHex: fillHex, alpha: 0.42)
            marker.strokeColor = SKColor(happyFarmHex: strokeHex, alpha: 0.95)
            marker.lineWidth = 2.2
            marker.position = projection.gridToWorld(coord)
            tileGroup.addChild(marker)
        }

        let centerCoord = CGPoint(
            x: (projection.gridToWorld(rect.origin).x + projection.gridToWorld(GridCoord(x: rect.maxXExclusive - 1, y: rect.maxYExclusive - 1)).x) * 0.5,
            y: (projection.gridToWorld(rect.origin).y + projection.gridToWorld(GridCoord(x: rect.maxXExclusive - 1, y: rect.maxYExclusive - 1)).y) * 0.5
        )

        ghostSpriteContainer.removeAllChildren()
        let width: CGFloat = effSize.width >= 3 ? 168 : (effSize.width >= 2 ? 126 : 82)
        let ghost = CozyArtworkFactory.makeSprite(named: spriteName, targetWidth: width)
        ghost.anchorPoint = CGPoint(x: 0.5, y: 0.22)
        ghost.position = centerCoord
        ghost.alpha = isValid ? 0.80 : 0.48
        ghost.color = isValid ? SKColor(happyFarmHex: "#D8FFD8") : SKColor(happyFarmHex: "#FF8080")
        ghost.colorBlendFactor = isValid ? 0.15 : 0.45
        ghost.xScale = (!usesDirectionalTexture && self.previewRotation % 2 != 0) ? -1.0 : 1.0
        ghostSpriteContainer.addChild(ghost)
        currentGhostSprite = ghost
    }

    public func clear() {
        previewOrigin = nil
        isCurrentPlacementValid = false
        tileGroup.removeAllChildren()
        ghostSpriteContainer.removeAllChildren()
        currentGhostSprite = nil
        isHidden = true
    }
}

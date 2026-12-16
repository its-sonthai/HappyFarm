import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit

/// Renders the flat isometric soil bed and growth/water UI cues in the Object Base Layer.
/// Its single persistent standing crop lives in `CropEntityNode` inside the Y-Sorted World Layer
/// so characters and animals cleanly occlude behind tall crops.
@MainActor
public final class PlotNode: SKNode {
    public let plotId: UUID

    private let projection: IsometricProjection
    private let soilSprite: SKSpriteNode
    private let overlayGroup = SKNode()

    private var progressFillNode: SKShapeNode?
    private var lastSoilWatered: Bool?
    private var lastOverlayStateKey: String = ""
    private var lastProgressBarWidth: CGFloat = -1

    public init(plotId: UUID, projection: IsometricProjection) {
        self.plotId = plotId
        self.projection = projection

        let soilWidth = projection.tileWidth * 1.08
        self.soilSprite = CozyArtworkFactory.makeSprite(named: "plot_soil_dry", targetWidth: soilWidth)

        super.init()

        addChild(soilSprite)
        overlayGroup.zPosition = 50_000
        addChild(overlayGroup)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func sync(with plot: FarmPlotState, catalog: GameCatalog, now: Date) {
        let isWatered: Bool
        let overlayKey: String
        switch plot.stage {
        case .emptySoil:
            isWatered = false
            overlayKey = "none"
        case .planted:
            isWatered = false
            overlayKey = "waterPrompt"
        case .growing:
            isWatered = true
            overlayKey = "progress"
        case .readyToHarvest:
            isWatered = true
            overlayKey = "none"
        }

        // Persistent soilSprite texture swap (never destroys or stacks soil nodes!)
        if lastSoilWatered != isWatered {
            lastSoilWatered = isWatered
            soilSprite.texture = FarmArtCatalog.texture(named: isWatered ? "plot_soil_watered" : "plot_soil_dry")
        }

        if overlayKey != lastOverlayStateKey {
            lastOverlayStateKey = overlayKey
            rebuildOverlay(stateKey: overlayKey)
        }

        if overlayKey == "progress",
           let snapshot = FarmingEngine.growthSnapshot(for: plot, catalog: catalog, at: now),
           let fill = progressFillNode {
            let clamped = CGFloat(min(1.0, max(0.0, snapshot.progress)))
            let maxWidth: CGFloat = 32.0
            let barWidth = max(4.0, maxWidth * clamped)
            if abs(barWidth - lastProgressBarWidth) >= 0.5 {
                lastProgressBarWidth = barWidth
                fill.path = CGPath(
                    roundedRect: CGRect(x: -maxWidth * 0.5, y: -2.0, width: barWidth, height: 4.0),
                    cornerWidth: 2.0,
                    cornerHeight: 2.0,
                    transform: nil
                )
            }
        }
    }

    private func rebuildOverlay(stateKey: String) {
        overlayGroup.removeAllChildren()
        progressFillNode = nil
        lastProgressBarWidth = -1

        switch stateKey {
        case "waterPrompt":
            let badge = SKNode()
            badge.position = CGPoint(x: 0, y: 28)

            let bg = SKShapeNode(circleOfRadius: 14)
            bg.fillColor = SKColor(happyFarmHex: "#FFF8E7", alpha: 0.96)
            bg.strokeColor = SKColor(happyFarmHex: "#5BC0EB")
            bg.lineWidth = 2.0
            badge.addChild(bg)

            let can = CozyArtworkFactory.makeSprite(named: "ui_water_can", targetWidth: 20)
            badge.addChild(can)

            let bob = SKAction.repeatForever(
                SKAction.sequence([
                    SKAction.moveBy(x: 0, y: 4.5, duration: 0.65),
                    SKAction.moveBy(x: 0, y: -4.5, duration: 0.65)
                ])
            )
            badge.run(bob)
            overlayGroup.addChild(badge)

        case "progress":
            // Sleek compact progress pill tucked right below the front soil lip so it NEVER covers crops or characters!
            let container = SKNode()
            container.position = CGPoint(x: 0, y: -20)

            let bg = SKShapeNode(rectOf: CGSize(width: 36, height: 7), cornerRadius: 3.5)
            bg.fillColor = SKColor(happyFarmHex: "#FFF8E7", alpha: 0.90)
            bg.strokeColor = SKColor(happyFarmHex: "#5C3D2E", alpha: 0.85)
            bg.lineWidth = 1.2
            container.addChild(bg)

            let fill = SKShapeNode()
            fill.fillColor = SKColor(happyFarmHex: "#62B84A")
            fill.strokeColor = .clear
            container.addChild(fill)
            progressFillNode = fill

            overlayGroup.addChild(container)

        default:
            break
        }
    }
}

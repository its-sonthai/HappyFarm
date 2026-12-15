import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit

@MainActor
public final class PlotNode: SKNode {
    public let plotId: UUID

    private let projection: IsometricProjection
    private let soilContainer = SKNode()
    private let cropGroup = SKNode()
    private let overlayGroup = SKNode()

    private var progressFillNode: SKShapeNode?
    private var lastRenderedStageKey: String = ""

    public init(plotId: UUID, projection: IsometricProjection) {
        self.plotId = plotId
        self.projection = projection
        super.init()

        addChild(soilContainer)
        addChild(cropGroup)
        addChild(overlayGroup)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func sync(with plot: FarmPlotState, catalog: GameCatalog, now: Date) {
        let snapshot = FarmingEngine.growthSnapshot(for: plot, catalog: catalog, at: now)
        let growthSubStage: Int
        if let snapshot, case .growing = plot.stage {
            growthSubStage = snapshot.progress >= 0.5 ? 2 : 1
        } else {
            growthSubStage = 0
        }

        let stageKey = makeStageKey(stage: plot.stage, growthSubStage: growthSubStage)
        if stageKey != lastRenderedStageKey {
            lastRenderedStageKey = stageKey
            rebuildVisuals(for: plot.stage, growthSubStage: growthSubStage, catalog: catalog)
        }

        if let snapshot, case .growing = plot.stage, let fill = progressFillNode {
            let clamped = CGFloat(min(1.0, max(0.0, snapshot.progress)))
            let maxWidth: CGFloat = 46.0
            let barWidth = max(6.0, maxWidth * clamped)
            fill.path = CGPath(
                roundedRect: CGRect(x: -maxWidth * 0.5, y: -3, width: barWidth, height: 6),
                cornerWidth: 3,
                cornerHeight: 3,
                transform: nil
            )
        }
    }

    private func makeStageKey(stage: PlotStage, growthSubStage: Int) -> String {
        switch stage {
        case .emptySoil:
            return "empty"
        case .planted(let cropId, _):
            return "planted_\(cropId)"
        case .growing(let cropId, _, _):
            return "growing_\(cropId)_\(growthSubStage)"
        case .readyToHarvest(let cropId):
            return "ready_\(cropId)"
        }
    }

    private func rebuildVisuals(for stage: PlotStage, growthSubStage: Int, catalog: GameCatalog) {
        soilContainer.removeAllChildren()
        cropGroup.removeAllChildren()
        overlayGroup.removeAllChildren()
        progressFillNode = nil

        let soilWidth: CGFloat = projection.tileWidth * 1.06

        switch stage {
        case .emptySoil:
            let soil = CozyArtworkFactory.makeSprite(named: "plot_soil_dry", targetWidth: soilWidth)
            soilContainer.addChild(soil)

        case .planted:
            let soil = CozyArtworkFactory.makeSprite(named: "plot_soil_dry", targetWidth: soilWidth)
            soilContainer.addChild(soil)
            addSeedDots()
            addWaterPromptBadge()

        case .growing(let cropId, _, _):
            let soil = CozyArtworkFactory.makeSprite(named: "plot_soil_watered", targetWidth: soilWidth)
            soilContainer.addChild(soil)
            if growthSubStage == 2 {
                // Mid-growth lush preview of the crop rising from wet soil
                let halfCrop = CozyArtworkFactory.makeSprite(
                    named: FarmArtCatalog.cropSpriteName(cropId: cropId),
                    targetWidth: 50
                )
                halfCrop.anchorPoint = CGPoint(x: 0.5, y: 0.16)
                halfCrop.position = CGPoint(x: 0, y: -2)
                halfCrop.alpha = 0.92
                cropGroup.addChild(halfCrop)
            }
            addProgressBar()

        case .readyToHarvest(let cropId):
            let soil = CozyArtworkFactory.makeSprite(named: "plot_soil_watered", targetWidth: soilWidth)
            soilContainer.addChild(soil)

            let cropSprite = CozyArtworkFactory.makeSprite(
                named: FarmArtCatalog.cropSpriteName(cropId: cropId),
                targetWidth: 74
            )
            cropSprite.anchorPoint = CGPoint(x: 0.5, y: 0.18)
            cropSprite.position = CGPoint(x: 0, y: -3)

            let sway = SKAction.repeatForever(
                SKAction.sequence([
                    SKAction.rotate(toAngle: 0.04, duration: 0.95),
                    SKAction.rotate(toAngle: -0.04, duration: 0.95)
                ])
            )
            cropSprite.run(sway)
            cropGroup.addChild(cropSprite)

            addHarvestSparkle()
        }
    }

    private func addSeedDots() {
        let positions = [CGPoint(x: -14, y: 2), CGPoint(x: 2, y: -4), CGPoint(x: 15, y: 3), CGPoint(x: -3, y: 8)]
        for pt in positions {
            let seed = SKShapeNode(circleOfRadius: 2.6)
            seed.fillColor = SKColor(happyFarmHex: "#F5D993")
            seed.strokeColor = SKColor(happyFarmHex: "#5C3D2E")
            seed.lineWidth = 1.0
            seed.position = pt
            cropGroup.addChild(seed)
        }
    }

    private func addWaterPromptBadge() {
        let badge = SKNode()
        badge.position = CGPoint(x: 0, y: 30)

        let bg = SKShapeNode(circleOfRadius: 15)
        bg.fillColor = SKColor(happyFarmHex: "#FFF8E7", alpha: 0.96)
        bg.strokeColor = SKColor(happyFarmHex: "#5BC0EB")
        bg.lineWidth = 2.2
        badge.addChild(bg)

        let can = CozyArtworkFactory.makeSprite(named: "ui_water_can", targetWidth: 21)
        badge.addChild(can)

        let bob = SKAction.repeatForever(
            SKAction.sequence([
                SKAction.moveBy(x: 0, y: 5.0, duration: 0.65),
                SKAction.moveBy(x: 0, y: -5.0, duration: 0.65)
            ])
        )
        badge.run(bob)
        overlayGroup.addChild(badge)
    }

    private func addProgressBar() {
        let container = SKNode()
        container.position = CGPoint(x: 0, y: 34)

        let bg = SKShapeNode(rectOf: CGSize(width: 52, height: 11), cornerRadius: 5.5)
        bg.fillColor = SKColor(happyFarmHex: "#FFF8E7", alpha: 0.95)
        bg.strokeColor = SKColor(happyFarmHex: "#5C3D2E")
        bg.lineWidth = 1.6
        container.addChild(bg)

        let fill = SKShapeNode()
        fill.fillColor = SKColor(happyFarmHex: "#62B84A")
        fill.strokeColor = .clear
        container.addChild(fill)
        progressFillNode = fill

        overlayGroup.addChild(container)
    }

    private func addHarvestSparkle() {
        let star = SKLabelNode(text: "✦")
        star.fontSize = 18
        star.fontColor = SKColor(happyFarmHex: "#FFF07C")
        star.position = CGPoint(x: 18, y: 34)

        let twinkle = SKAction.repeatForever(
            SKAction.sequence([
                SKAction.group([SKAction.scale(to: 1.3, duration: 0.5), SKAction.fadeAlpha(to: 1.0, duration: 0.5)]),
                SKAction.group([SKAction.scale(to: 0.75, duration: 0.5), SKAction.fadeAlpha(to: 0.45, duration: 0.5)])
            ])
        )
        star.run(twinkle)
        overlayGroup.addChild(star)
    }
}

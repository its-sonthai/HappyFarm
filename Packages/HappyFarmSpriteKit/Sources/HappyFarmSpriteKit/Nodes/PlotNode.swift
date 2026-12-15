import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit

@MainActor
public final class PlotNode: SKNode {
    public let plotId: UUID

    private let projection: IsometricProjection
    private let soilShape: SKShapeNode
    private let furrowGroup = SKNode()
    private let cropGroup = SKNode()
    private let overlayGroup = SKNode()

    private var progressFillNode: SKShapeNode?
    private var lastRenderedStageKey: String = ""

    public init(plotId: UUID, projection: IsometricProjection) {
        self.plotId = plotId
        self.projection = projection
        self.soilShape = SKShapeNode(path: CozyArtworkFactory.makeDiamondPath(projection: projection, scale: 0.88))
        super.init()

        soilShape.lineWidth = 2.2
        soilShape.strokeColor = SKColor(happyFarmHex: "#4E342E")
        addChild(soilShape)

        buildFurrows()
        addChild(furrowGroup)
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

        // Update live progress bar smoothly without rebuilding nodes
        if let snapshot, case .growing = plot.stage, let fill = progressFillNode {
            let clamped = CGFloat(min(1.0, max(0.0, snapshot.progress)))
            let maxWidth: CGFloat = 44.0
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

    private func buildFurrows() {
        furrowGroup.removeAllChildren()
        for offset in [-10.0, 0.0, 10.0] {
            let linePath = CGMutablePath()
            linePath.move(to: CGPoint(x: -18 + offset * 0.5, y: offset * 0.5 - 5))
            linePath.addLine(to: CGPoint(x: 18 + offset * 0.5, y: offset * 0.5 + 5))
            let furrow = SKShapeNode(path: linePath)
            furrow.strokeColor = SKColor(happyFarmHex: "#4E342E", alpha: 0.25)
            furrow.lineWidth = 1.6
            furrowGroup.addChild(furrow)
        }
    }

    private func rebuildVisuals(for stage: PlotStage, growthSubStage: Int, catalog: GameCatalog) {
        cropGroup.removeAllChildren()
        overlayGroup.removeAllChildren()
        progressFillNode = nil

        switch stage {
        case .emptySoil:
            soilShape.fillColor = SKColor(happyFarmHex: "#9E6E46")
            furrowGroup.isHidden = false

        case .planted:
            soilShape.fillColor = SKColor(happyFarmHex: "#8B5E3C")
            furrowGroup.isHidden = false
            addSeedDots()
            addWaterDropletPrompt()

        case .growing(let cropId, _, _):
            soilShape.fillColor = SKColor(happyFarmHex: "#5E3D26")
            furrowGroup.isHidden = false
            let accent = catalog.crop(id: cropId)?.accentColorHex ?? "#6CC24A"
            addGrowingSprouts(stage: growthSubStage, accentHex: accent)
            addProgressBar()

        case .readyToHarvest(let cropId):
            soilShape.fillColor = SKColor(happyFarmHex: "#69452C")
            furrowGroup.isHidden = true
            let accent = catalog.crop(id: cropId)?.accentColorHex ?? "#F6AE2D"
            addMatureCrop(cropId: cropId, accentHex: accent)
            addHarvestSparkle()
        }
    }

    private func addSeedDots() {
        let positions = [CGPoint(x: -10, y: 2), CGPoint(x: 2, y: -3), CGPoint(x: 12, y: 3), CGPoint(x: -3, y: 7)]
        for pt in positions {
            let seed = SKShapeNode(circleOfRadius: 2.3)
            seed.fillColor = SKColor(happyFarmHex: "#E8C589")
            seed.strokeColor = SKColor(happyFarmHex: "#4E342E")
            seed.lineWidth = 1.0
            seed.position = pt
            cropGroup.addChild(seed)
        }
    }

    private func addWaterDropletPrompt() {
        let badge = SKNode()
        badge.position = CGPoint(x: 0, y: 28)

        let bg = SKShapeNode(circleOfRadius: 11)
        bg.fillColor = SKColor(happyFarmHex: "#FFF8E7", alpha: 0.95)
        bg.strokeColor = SKColor(happyFarmHex: "#5BC0EB")
        bg.lineWidth = 2.0
        badge.addChild(bg)

        let dropPath = CGMutablePath()
        dropPath.move(to: CGPoint(x: 0, y: 6))
        dropPath.addQuadCurve(to: CGPoint(x: 0, y: -5), control: CGPoint(x: 7, y: -2))
        dropPath.addQuadCurve(to: CGPoint(x: 0, y: 6), control: CGPoint(x: -7, y: -2))
        let drop = SKShapeNode(path: dropPath)
        drop.fillColor = SKColor(happyFarmHex: "#47B5FF")
        drop.strokeColor = SKColor(happyFarmHex: "#247BA0")
        drop.lineWidth = 1.2
        badge.addChild(drop)

        let bob = SKAction.repeatForever(
            SKAction.sequence([
                SKAction.moveBy(x: 0, y: 4.5, duration: 0.65),
                SKAction.moveBy(x: 0, y: -4.5, duration: 0.65)
            ])
        )
        badge.run(bob)
        overlayGroup.addChild(badge)
    }

    private func addGrowingSprouts(stage: Int, accentHex: String) {
        let offsets = [CGPoint(x: -11, y: 0), CGPoint(x: 0, y: 5), CGPoint(x: 11, y: 0), CGPoint(x: 0, y: -5)]
        let leafSize: CGFloat = stage == 2 ? 7.5 : 4.8
        let stalkHeight: CGFloat = stage == 2 ? 12.0 : 6.0

        for pt in offsets {
            let plant = SKNode()
            plant.position = pt

            let leftLeaf = SKShapeNode(ellipseOf: CGSize(width: leafSize * 1.4, height: leafSize * 0.85))
            leftLeaf.fillColor = SKColor(happyFarmHex: stage == 2 ? "#59B349" : "#7FD15B")
            leftLeaf.strokeColor = SKColor(happyFarmHex: "#4E342E")
            leftLeaf.lineWidth = 1.4
            leftLeaf.zRotation = 0.45
            leftLeaf.position = CGPoint(x: -leafSize * 0.45, y: stalkHeight)
            plant.addChild(leftLeaf)

            let rightLeaf = SKShapeNode(ellipseOf: CGSize(width: leafSize * 1.4, height: leafSize * 0.85))
            rightLeaf.fillColor = SKColor(happyFarmHex: stage == 2 ? "#6CC24A" : "#8EE069")
            rightLeaf.strokeColor = SKColor(happyFarmHex: "#4E342E")
            rightLeaf.lineWidth = 1.4
            rightLeaf.zRotation = -0.45
            rightLeaf.position = CGPoint(x: leafSize * 0.45, y: stalkHeight)
            plant.addChild(rightLeaf)

            if stage == 2 {
                let bud = SKShapeNode(circleOfRadius: 3.0)
                bud.fillColor = SKColor(happyFarmHex: accentHex)
                bud.strokeColor = SKColor(happyFarmHex: "#4E342E")
                bud.lineWidth = 1.0
                bud.position = CGPoint(x: 0, y: stalkHeight + 4)
                plant.addChild(bud)
            }

            cropGroup.addChild(plant)
        }
    }

    private func addProgressBar() {
        let container = SKNode()
        container.position = CGPoint(x: 0, y: 29)

        let bg = SKShapeNode(rectOf: CGSize(width: 48, height: 10), cornerRadius: 5)
        bg.fillColor = SKColor(happyFarmHex: "#FFF8E7", alpha: 0.94)
        bg.strokeColor = SKColor(happyFarmHex: "#4E342E", alpha: 0.8)
        bg.lineWidth = 1.5
        container.addChild(bg)

        let fill = SKShapeNode()
        fill.fillColor = SKColor(happyFarmHex: "#56A846")
        fill.strokeColor = .clear
        container.addChild(fill)
        progressFillNode = fill

        overlayGroup.addChild(container)
    }

    private func addMatureCrop(cropId: String, accentHex: String) {
        let cluster = SKNode()
        let basePositions = [CGPoint(x: -14, y: 1), CGPoint(x: 0, y: 7), CGPoint(x: 14, y: 1), CGPoint(x: 0, y: -5)]

        for pt in basePositions {
            let item = SKNode()
            item.position = pt

            // Lush leafy base
            let leaves = SKShapeNode(ellipseOf: CGSize(width: 18, height: 10))
            leaves.fillColor = SKColor(happyFarmHex: "#56A846")
            leaves.strokeColor = SKColor(happyFarmHex: "#4E342E")
            leaves.lineWidth = 1.5
            leaves.position = CGPoint(x: 0, y: 4)
            item.addChild(leaves)

            switch cropId {
            case "wheat", "rice", "corn":
                let stalk = SKShapeNode(rectOf: CGSize(width: 8, height: 22), cornerRadius: 4)
                stalk.fillColor = SKColor(happyFarmHex: accentHex)
                stalk.strokeColor = SKColor(happyFarmHex: "#4E342E")
                stalk.lineWidth = 1.6
                stalk.position = CGPoint(x: 0, y: 14)
                item.addChild(stalk)

            case "sunflower":
                let stem = SKShapeNode(rectOf: CGSize(width: 4, height: 14), cornerRadius: 2)
                stem.fillColor = SKColor(happyFarmHex: "#56A846")
                stem.strokeColor = SKColor(happyFarmHex: "#4E342E")
                stem.lineWidth = 1.2
                stem.position = CGPoint(x: 0, y: 10)
                item.addChild(stem)

                let petals = SKShapeNode(circleOfRadius: 8)
                petals.fillColor = SKColor(happyFarmHex: accentHex)
                petals.strokeColor = SKColor(happyFarmHex: "#4E342E")
                petals.lineWidth = 1.6
                petals.position = CGPoint(x: 0, y: 20)
                item.addChild(petals)

                let center = SKShapeNode(circleOfRadius: 4)
                center.fillColor = SKColor(happyFarmHex: "#6B4226")
                center.strokeColor = .clear
                center.position = CGPoint(x: 0, y: 20)
                item.addChild(center)

            case "watermelon", "pumpkin":
                let fruit = SKShapeNode(ellipseOf: CGSize(width: 16, height: 13))
                fruit.fillColor = SKColor(happyFarmHex: accentHex)
                fruit.strokeColor = SKColor(happyFarmHex: "#4E342E")
                fruit.lineWidth = 1.8
                fruit.position = CGPoint(x: 0, y: 10)
                item.addChild(fruit)

            default:
                let produce = SKShapeNode(circleOfRadius: 6.5)
                produce.fillColor = SKColor(happyFarmHex: accentHex)
                produce.strokeColor = SKColor(happyFarmHex: "#4E342E")
                produce.lineWidth = 1.6
                produce.position = CGPoint(x: 0, y: 11)
                item.addChild(produce)
            }

            cluster.addChild(item)
        }

        // Gentle cozy breeze sway
        let sway = SKAction.repeatForever(
            SKAction.sequence([
                SKAction.rotate(toAngle: 0.045, duration: 0.9),
                SKAction.rotate(toAngle: -0.045, duration: 0.9)
            ])
        )
        cluster.run(sway)
        cropGroup.addChild(cluster)
    }

    private func addHarvestSparkle() {
        let star = SKLabelNode(text: "✦")
        star.fontSize = 15
        star.fontColor = SKColor(happyFarmHex: "#FFE156")
        star.position = CGPoint(x: 16, y: 26)

        let twinkle = SKAction.repeatForever(
            SKAction.sequence([
                SKAction.group([SKAction.scale(to: 1.25, duration: 0.5), SKAction.fadeAlpha(to: 1.0, duration: 0.5)]),
                SKAction.group([SKAction.scale(to: 0.75, duration: 0.5), SKAction.fadeAlpha(to: 0.45, duration: 0.5)])
            ])
        )
        star.run(twinkle)
        overlayGroup.addChild(star)
    }
}

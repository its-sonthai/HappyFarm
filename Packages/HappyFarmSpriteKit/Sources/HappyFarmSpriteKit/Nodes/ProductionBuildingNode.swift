import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit

@MainActor
public final class ProductionBuildingNode: SKNode {
    public let instanceId: UUID
    private let buildingDef: ProductionBuildingDefinition
    private let projection: IsometricProjection

    private let shadowNode: SKSpriteNode
    private let spriteNode: SKSpriteNode
    private let overlayGroup = SKNode()

    private var progressFill: SKShapeNode?
    private var lastSignature: String = ""
    private var lastProgressBarWidth: CGFloat = -1

    public init(
        instanceId: UUID,
        buildingDef: ProductionBuildingDefinition,
        projection: IsometricProjection
    ) {
        self.instanceId = instanceId
        self.buildingDef = buildingDef
        self.projection = projection
        self.shadowNode = CozyArtworkFactory.makeContactShadow(width: 174, height: 82, alpha: 0.42)
        self.spriteNode = CozyArtworkFactory.makeSprite(
            named: FarmArtCatalog.buildingSpriteName(buildingId: buildingDef.id),
            targetWidth: 186
        )
        super.init()

        shadowNode.position = CGPoint(x: 2, y: -22)
        addChild(shadowNode)

        spriteNode.anchorPoint = CGPoint(x: 0.5, y: 0.24)
        spriteNode.position = CGPoint(x: 0, y: -16)
        addChild(spriteNode)

        addChild(overlayGroup)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func sync(with building: ProductionBuildingState, catalog: GameCatalog, now: Date) {
        let snapshot = ProductionEngine.activeJobSnapshot(for: building, catalog: catalog, at: now)
        let isWorking = snapshot != nil && !(snapshot?.isPausedForFullTray ?? true)
        let readyCount = building.completedOutputs.count

        let signature = "\(building.upgradeLevel)_\(isWorking)_\(readyCount)_\(snapshot != nil)"
        if signature != lastSignature {
            lastSignature = signature
            updateWorkingAnimation(isWorking: isWorking)
            rebuildOverlay(isWorking: isWorking, readyCount: readyCount)
        }

        if let snapshot, isWorking, let fill = progressFill {
            let clamped = CGFloat(min(1.0, max(0.0, snapshot.progress)))
            let maxWidth: CGFloat = 62.0
            let barWidth = max(6.0, maxWidth * clamped)
            if abs(barWidth - lastProgressBarWidth) >= 0.5 {
                lastProgressBarWidth = barWidth
                fill.path = CGPath(
                    roundedRect: CGRect(x: -maxWidth * 0.5, y: -3, width: barWidth, height: 6),
                    cornerWidth: 3,
                    cornerHeight: 3,
                    transform: nil
                )
            }
        }
    }

    private func updateWorkingAnimation(isWorking: Bool) {
        spriteNode.removeAction(forKey: "workshopBounce")
        if isWorking {
            let bounce = SKAction.repeatForever(
                SKAction.sequence([
                    SKAction.group([
                        SKAction.scaleX(to: 1.03, duration: 0.45),
                        SKAction.scaleY(to: 0.97, duration: 0.45)
                    ]),
                    SKAction.group([
                        SKAction.scaleX(to: 0.98, duration: 0.45),
                        SKAction.scaleY(to: 1.03, duration: 0.45)
                    ])
                ])
            )
            spriteNode.run(bounce, withKey: "workshopBounce")
        } else {
            spriteNode.xScale = 1.0
            spriteNode.yScale = 1.0
        }
    }

    private func rebuildOverlay(isWorking: Bool, readyCount: Int) {
        overlayGroup.removeAllChildren()
        progressFill = nil
        lastProgressBarWidth = -1

        if isWorking {
            let barContainer = SKNode()
            barContainer.position = CGPoint(x: 0, y: 122)

            let bg = SKShapeNode(rectOf: CGSize(width: 68, height: 11), cornerRadius: 5.5)
            bg.fillColor = SKColor(happyFarmHex: "#FFF8E7", alpha: 0.97)
            bg.strokeColor = SKColor(happyFarmHex: "#4E342E")
            bg.lineWidth = 1.8
            barContainer.addChild(bg)

            let fill = SKShapeNode()
            fill.fillColor = SKColor(happyFarmHex: "#F6AE2D")
            fill.strokeColor = .clear
            barContainer.addChild(fill)
            progressFill = fill

            overlayGroup.addChild(barContainer)
        }

        if readyCount > 0 {
            let badge = SKNode()
            badge.position = CGPoint(x: 42, y: 102)

            let pill = SKShapeNode(circleOfRadius: 15)
            pill.fillColor = SKColor(happyFarmHex: "#FFB838")
            pill.strokeColor = SKColor(happyFarmHex: "#5C3D2E")
            pill.lineWidth = 2.2
            badge.addChild(pill)

            let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
            label.fontSize = 12
            label.fontColor = SKColor(happyFarmHex: "#4E342E")
            label.verticalAlignmentMode = .center
            label.text = "×\(readyCount)"
            badge.addChild(label)

            let pulse = SKAction.repeatForever(
                SKAction.sequence([
                    SKAction.scale(to: 1.14, duration: 0.5),
                    SKAction.scale(to: 0.95, duration: 0.5)
                ])
            )
            badge.run(pulse)
            overlayGroup.addChild(badge)
        }
    }
}

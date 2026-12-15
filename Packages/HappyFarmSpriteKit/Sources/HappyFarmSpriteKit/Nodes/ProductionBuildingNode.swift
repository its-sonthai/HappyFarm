import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit

@MainActor
public final class ProductionBuildingNode: SKNode {
    public let instanceId: UUID
    private let buildingDef: ProductionBuildingDefinition
    private let projection: IsometricProjection

    private let bodyGroup = SKNode()
    private let animPivot = SKNode()
    private let overlayGroup = SKNode()

    private var windmillBlades: SKNode?
    private var progressFill: SKShapeNode?
    private var lastSignature: String = ""

    public init(
        instanceId: UUID,
        buildingDef: ProductionBuildingDefinition,
        projection: IsometricProjection
    ) {
        self.instanceId = instanceId
        self.buildingDef = buildingDef
        self.projection = projection
        super.init()

        addChild(bodyGroup)
        bodyGroup.addChild(animPivot)
        addChild(overlayGroup)
        buildWorkshopArt()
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
            let maxWidth: CGFloat = 56.0
            let barWidth = max(6.0, maxWidth * clamped)
            fill.path = CGPath(
                roundedRect: CGRect(x: -maxWidth * 0.5, y: -3, width: barWidth, height: 6),
                cornerWidth: 3,
                cornerHeight: 3,
                transform: nil
            )
        }
    }

    private func buildWorkshopArt() {
        let pad = SKShapeNode(ellipseOf: CGSize(width: 112, height: 54))
        pad.fillColor = SKColor(happyFarmHex: "#C9B69C")
        pad.strokeColor = SKColor(happyFarmHex: "#9E896F")
        pad.lineWidth = 2.0
        pad.position = CGPoint(x: 0, y: -8)
        bodyGroup.addChild(pad)

        let walls = SKShapeNode(rect: CGRect(x: -36, y: -4, width: 72, height: 48), cornerRadius: 10)
        walls.fillColor = SKColor(happyFarmHex: "#FFF5DF")
        walls.strokeColor = SKColor(happyFarmHex: "#4E342E")
        walls.lineWidth = 2.8
        animPivot.addChild(walls)

        // Colored workshop roof
        let roofPath = CGMutablePath()
        roofPath.move(to: CGPoint(x: -44, y: 38))
        roofPath.addLine(to: CGPoint(x: 0, y: 74))
        roofPath.addLine(to: CGPoint(x: 44, y: 38))
        roofPath.closeSubpath()

        let roof = SKShapeNode(path: roofPath)
        roof.fillColor = SKColor(happyFarmHex: buildingDef.accentColorHex)
        roof.strokeColor = SKColor(happyFarmHex: "#4E342E")
        roof.lineWidth = 2.8
        roof.lineJoin = .round
        animPivot.addChild(roof)

        // Workshop door / arch
        let door = SKShapeNode(rect: CGRect(x: -11, y: -4, width: 22, height: 26), cornerRadius: 8)
        door.fillColor = SKColor(happyFarmHex: "#8B5E3C")
        door.strokeColor = SKColor(happyFarmHex: "#4E342E")
        door.lineWidth = 2.0
        animPivot.addChild(door)

        // Distinctive feature per factory
        if buildingDef.id == "feed_mill" {
            let blades = SKNode()
            blades.position = CGPoint(x: 0, y: 52)
            for angle in [0.0, CGFloat.pi * 0.5, CGFloat.pi, CGFloat.pi * 1.5] {
                let sail = SKShapeNode(rect: CGRect(x: -3, y: 0, width: 6, height: 24), cornerRadius: 2)
                sail.fillColor = SKColor(happyFarmHex: "#F4D58D")
                sail.strokeColor = SKColor(happyFarmHex: "#4E342E")
                sail.lineWidth = 1.6
                sail.zRotation = angle
                blades.addChild(sail)
            }
            let hub = SKShapeNode(circleOfRadius: 5)
            hub.fillColor = SKColor(happyFarmHex: "#8B5E3C")
            hub.strokeColor = SKColor(happyFarmHex: "#4E342E")
            hub.lineWidth = 1.5
            blades.addChild(hub)
            animPivot.addChild(blades)
            windmillBlades = blades
        } else {
            let emblem = SKShapeNode(circleOfRadius: 9)
            emblem.fillColor = SKColor(happyFarmHex: "#FFF8E7")
            emblem.strokeColor = SKColor(happyFarmHex: "#4E342E")
            emblem.lineWidth = 1.8
            emblem.position = CGPoint(x: 0, y: 50)
            animPivot.addChild(emblem)
        }
    }

    private func updateWorkingAnimation(isWorking: Bool) {
        animPivot.removeAction(forKey: "workshopBounce")
        windmillBlades?.removeAction(forKey: "windmillSpin")

        if isWorking {
            let bounce = SKAction.repeatForever(
                SKAction.sequence([
                    SKAction.scaleY(to: 1.04, duration: 0.45),
                    SKAction.scaleY(to: 0.98, duration: 0.45)
                ])
            )
            animPivot.run(bounce, withKey: "workshopBounce")

            if let blades = windmillBlades {
                let spin = SKAction.repeatForever(SKAction.rotate(byAngle: -.pi * 2, duration: 3.2))
                blades.run(spin, withKey: "windmillSpin")
            }
        } else {
            animPivot.yScale = 1.0
        }
    }

    private func rebuildOverlay(isWorking: Bool, readyCount: Int) {
        overlayGroup.removeAllChildren()
        progressFill = nil

        if isWorking {
            let barContainer = SKNode()
            barContainer.position = CGPoint(x: 0, y: 82)

            let bg = SKShapeNode(rectOf: CGSize(width: 60, height: 10), cornerRadius: 5)
            bg.fillColor = SKColor(happyFarmHex: "#FFF8E7", alpha: 0.96)
            bg.strokeColor = SKColor(happyFarmHex: "#4E342E")
            bg.lineWidth = 1.5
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
            badge.position = CGPoint(x: 28, y: 66)

            let pill = SKShapeNode(circleOfRadius: 13)
            pill.fillColor = SKColor(happyFarmHex: "#F6AE2D")
            pill.strokeColor = SKColor(happyFarmHex: "#4E342E")
            pill.lineWidth = 2.0
            badge.addChild(pill)

            let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
            label.fontSize = 11
            label.fontColor = SKColor(happyFarmHex: "#4E342E")
            label.verticalAlignmentMode = .center
            label.text = "×\(readyCount)"
            badge.addChild(label)

            let pulse = SKAction.repeatForever(
                SKAction.sequence([
                    SKAction.scale(to: 1.12, duration: 0.5),
                    SKAction.scale(to: 0.96, duration: 0.5)
                ])
            )
            badge.run(pulse)
            overlayGroup.addChild(badge)
        }
    }
}

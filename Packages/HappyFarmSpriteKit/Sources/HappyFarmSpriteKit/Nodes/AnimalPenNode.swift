import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit

@MainActor
public final class AnimalPenNode: SKNode {
    public let penId: UUID
    private let animalDef: AnimalDefinition
    private let projection: IsometricProjection

    private let baseGroup = SKNode()
    private let animalsGroup = SKNode()
    private let badgeGroup = SKNode()

    private var lastSignature: String = ""

    public init(penId: UUID, animalDef: AnimalDefinition, projection: IsometricProjection) {
        self.penId = penId
        self.animalDef = animalDef
        self.projection = projection
        super.init()

        addChild(baseGroup)
        addChild(animalsGroup)
        addChild(badgeGroup)
        buildEnclosure()
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func sync(with pen: AnimalPenState, language: AppLanguage) {
        let readyCount = pen.animals.filter { $0.status == .readyToCollect }.count
        let hungryCount = pen.animals.filter { $0.status == .hungry }.count
        let producingCount = pen.animals.count - readyCount - hungryCount
        let signature = "\(pen.tier)_\(pen.animals.count)_\(readyCount)_\(hungryCount)_\(producingCount)_\(language.rawValue)"

        guard signature != lastSignature else { return }
        lastSignature = signature

        rebuildAnimals(pen: pen)
        rebuildStatusBadge(readyCount: readyCount, hungryCount: hungryCount, pen: pen, language: language)
    }

    private func buildEnclosure() {
        let w = CGFloat(animalDef.penFootprint.width)
        let h = CGFloat(animalDef.penFootprint.height)
        let halfW = projection.tileWidth * 0.5
        let halfH = projection.tileHeight * 0.5

        // Compute multi-tile diamond corners centered around enclosure center
        let top = CGPoint(x: 0, y: (w + h) * halfH * 0.48)
        let right = CGPoint(x: w * halfW * 0.96, y: (h - w) * halfH * 0.48)
        let bottom = CGPoint(x: 0, y: -(w + h) * halfH * 0.48)
        let left = CGPoint(x: -h * halfW * 0.96, y: (w - h) * halfH * 0.48)

        let path = CGMutablePath()
        path.move(to: top)
        path.addLine(to: right)
        path.addLine(to: bottom)
        path.addLine(to: left)
        path.closeSubpath()

        let floor = SKShapeNode(path: path)
        floor.fillColor = animalDef.id == "duck"
            ? SKColor(happyFarmHex: "#6BC4E8")
            : SKColor(happyFarmHex: "#D4A36A")
        floor.strokeColor = SKColor(happyFarmHex: "#8B5E3C")
        floor.lineWidth = 4.5
        floor.lineJoin = .round
        baseGroup.addChild(floor)

        // Inner cozy fence highlight
        let fence = SKShapeNode(path: path)
        fence.fillColor = .clear
        fence.strokeColor = SKColor(happyFarmHex: "#FFF4DC")
        fence.lineWidth = 2.0
        fence.position = CGPoint(x: 0, y: 4)
        baseGroup.addChild(fence)

        // Wooden feeding trough
        let trough = SKShapeNode(rectOf: CGSize(width: 28, height: 10), cornerRadius: 4)
        trough.fillColor = SKColor(happyFarmHex: "#A66A38")
        trough.strokeColor = SKColor(happyFarmHex: "#4E342E")
        trough.lineWidth = 1.8
        trough.position = CGPoint(x: 0, y: 18)
        baseGroup.addChild(trough)
    }

    private func rebuildAnimals(pen: AnimalPenState) {
        animalsGroup.removeAllChildren()

        let slotOffsets: [CGPoint] = [
            CGPoint(x: -26, y: 4),
            CGPoint(x: 22, y: 2),
            CGPoint(x: -4, y: -12),
            CGPoint(x: -34, y: -14),
            CGPoint(x: 28, y: -14),
            CGPoint(x: 2, y: 12)
        ]

        for (idx, instance) in pen.animals.enumerated() {
            let sprite = makeAnimalSprite(species: animalDef.id, accentHex: animalDef.accentColorHex)
            sprite.position = slotOffsets[idx % slotOffsets.count]
            sprite.zPosition = CGFloat(10 - idx)

            switch instance.status {
            case .hungry:
                let sway = SKAction.repeatForever(
                    SKAction.sequence([
                        SKAction.moveBy(x: 4, y: 0, duration: 1.1),
                        SKAction.moveBy(x: -4, y: 0, duration: 1.1)
                    ])
                )
                sprite.run(sway)

            case .producing:
                let wander = SKAction.repeatForever(
                    SKAction.sequence([
                        SKAction.moveBy(x: 6, y: 3, duration: 0.7),
                        SKAction.moveBy(x: -6, y: 2, duration: 0.7),
                        SKAction.moveBy(x: 0, y: -5, duration: 0.6)
                    ])
                )
                sprite.run(wander)

            case .readyToCollect:
                let hop = SKAction.repeatForever(
                    SKAction.sequence([
                        SKAction.moveBy(x: 0, y: 7, duration: 0.28),
                        SKAction.moveBy(x: 0, y: -7, duration: 0.28),
                        SKAction.wait(forDuration: 0.45)
                    ])
                )
                sprite.run(hop)
            }

            animalsGroup.addChild(sprite)
        }
    }

    private func makeAnimalSprite(species: String, accentHex: String) -> SKNode {
        let root = SKNode()

        let shadow = SKShapeNode(ellipseOf: CGSize(width: 22, height: 9))
        shadow.fillColor = SKColor(happyFarmHex: "#4E342E", alpha: 0.24)
        shadow.strokeColor = .clear
        shadow.position = CGPoint(x: 0, y: -6)
        root.addChild(shadow)

        let bodySize: CGSize
        switch species {
        case "chicken", "duck":
            bodySize = CGSize(width: 18, height: 15)
        default:
            bodySize = CGSize(width: 24, height: 17)
        }

        let body = SKShapeNode(ellipseOf: bodySize)
        body.fillColor = SKColor(happyFarmHex: accentHex)
        body.strokeColor = SKColor(happyFarmHex: "#4E342E")
        body.lineWidth = 2.0
        body.position = CGPoint(x: 0, y: 3)
        root.addChild(body)

        let head = SKShapeNode(circleOfRadius: species == "chicken" || species == "duck" ? 6.5 : 7.5)
        head.fillColor = species == "sheep" ? SKColor(happyFarmHex: "#DFCBB5") : SKColor(happyFarmHex: accentHex)
        head.strokeColor = SKColor(happyFarmHex: "#4E342E")
        head.lineWidth = 1.8
        head.position = CGPoint(x: -8, y: 11)
        root.addChild(head)

        // Species distinctive accent
        switch species {
        case "chicken":
            let comb = SKShapeNode(circleOfRadius: 3.0)
            comb.fillColor = SKColor(happyFarmHex: "#E34A3B")
            comb.strokeColor = .clear
            comb.position = CGPoint(x: -8, y: 18)
            root.addChild(comb)
        case "cow":
            let spot = SKShapeNode(ellipseOf: CGSize(width: 8, height: 6))
            spot.fillColor = SKColor(happyFarmHex: "#4E342E")
            spot.strokeColor = .clear
            spot.position = CGPoint(x: 3, y: 5)
            root.addChild(spot)
        case "duck":
            let beak = SKShapeNode(ellipseOf: CGSize(width: 7, height: 4))
            beak.fillColor = SKColor(happyFarmHex: "#F07D2B")
            beak.strokeColor = SKColor(happyFarmHex: "#4E342E")
            beak.lineWidth = 1.0
            beak.position = CGPoint(x: -14, y: 10)
            root.addChild(beak)
        case "pig":
            let snout = SKShapeNode(ellipseOf: CGSize(width: 7, height: 5))
            snout.fillColor = SKColor(happyFarmHex: "#F28BA0")
            snout.strokeColor = SKColor(happyFarmHex: "#4E342E")
            snout.lineWidth = 1.0
            snout.position = CGPoint(x: -14, y: 10)
            root.addChild(snout)
        default:
            break
        }

        return root
    }

    private func rebuildStatusBadge(readyCount: Int, hungryCount: Int, pen: AnimalPenState, language: AppLanguage) {
        badgeGroup.removeAllChildren()

        let badgeText: String
        let borderHex: String

        if readyCount > 0 {
            badgeText = "✦ ×\(readyCount)"
            borderHex = "#F6AE2D"
        } else if pen.animals.isEmpty {
            badgeText = language == .vi ? "+ Mua" : "+ Adopt"
            borderHex = "#56A846"
        } else if hungryCount > 0 {
            badgeText = language == .vi ? "Đói ×\(hungryCount)" : "Feed ×\(hungryCount)"
            borderHex = "#E86F51"
        } else {
            return
        }

        let badge = SKNode()
        badge.position = CGPoint(x: 0, y: 46)

        let label = SKLabelNode(fontNamed: "AvenirNext-Bold")
        label.fontSize = 11
        label.fontColor = SKColor(happyFarmHex: "#4E342E")
        label.verticalAlignmentMode = .center
        label.text = badgeText

        let pillWidth = max(54, label.frame.width + 18)
        let pill = SKShapeNode(rectOf: CGSize(width: pillWidth, height: 22), cornerRadius: 11)
        pill.fillColor = SKColor(happyFarmHex: "#FFF8E7", alpha: 0.96)
        pill.strokeColor = SKColor(happyFarmHex: borderHex)
        pill.lineWidth = 2.0

        badge.addChild(pill)
        badge.addChild(label)

        let bob = SKAction.repeatForever(
            SKAction.sequence([
                SKAction.moveBy(x: 0, y: 4, duration: 0.65),
                SKAction.moveBy(x: 0, y: -4, duration: 0.65)
            ])
        )
        badge.run(bob)
        badgeGroup.addChild(badge)
    }
}

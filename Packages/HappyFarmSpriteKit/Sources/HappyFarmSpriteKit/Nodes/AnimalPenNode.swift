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

        // Cozy warm straw paddock or sunlit blue duck pond
        let floor = SKShapeNode(path: path)
        floor.fillColor = animalDef.id == "duck"
            ? SKColor(happyFarmHex: "#73CBE8")
            : SKColor(happyFarmHex: "#DFB87C")
        floor.strokeColor = SKColor(happyFarmHex: "#7A4E2D")
        floor.lineWidth = 5.0
        floor.lineJoin = .round
        baseGroup.addChild(floor)

        // Hay-Day style crisp white ranch fence top rail
        let fenceLower = SKShapeNode(path: path)
        fenceLower.fillColor = .clear
        fenceLower.strokeColor = SKColor(happyFarmHex: "#EFE5D1")
        fenceLower.lineWidth = 3.2
        fenceLower.position = CGPoint(x: 0, y: 5)
        baseGroup.addChild(fenceLower)

        let fenceUpper = SKShapeNode(path: path)
        fenceUpper.fillColor = .clear
        fenceUpper.strokeColor = SKColor(happyFarmHex: "#FFFDF7")
        fenceUpper.lineWidth = 3.0
        fenceUpper.position = CGPoint(x: 0, y: 12)
        baseGroup.addChild(fenceUpper)

        // Corner wooden fence posts
        for corner in [top, right, bottom, left] {
            let post = SKShapeNode(rectOf: CGSize(width: 6, height: 18), cornerRadius: 2)
            post.fillColor = SKColor(happyFarmHex: "#FFF8EB")
            post.strokeColor = SKColor(happyFarmHex: "#6E4A30")
            post.lineWidth = 1.6
            post.position = CGPoint(x: corner.x, y: corner.y + 8)
            baseGroup.addChild(post)
        }

        // Cozy hay feeding trough
        let trough = SKShapeNode(rectOf: CGSize(width: 30, height: 11), cornerRadius: 4)
        trough.fillColor = SKColor(happyFarmHex: "#B57842")
        trough.strokeColor = SKColor(happyFarmHex: "#4E342E")
        trough.lineWidth = 1.8
        trough.position = CGPoint(x: 0, y: 20)
        baseGroup.addChild(trough)
    }

    private func rebuildAnimals(pen: AnimalPenState) {
        animalsGroup.removeAllChildren()

        let slotOffsets: [CGPoint] = [
            CGPoint(x: -34, y: 6),
            CGPoint(x: 28, y: 4),
            CGPoint(x: -4, y: -14),
            CGPoint(x: -42, y: -16),
            CGPoint(x: 34, y: -16),
            CGPoint(x: 4, y: 12)
        ]

        let spriteWidth: CGFloat = (animalDef.id == "chicken" || animalDef.id == "duck") ? 44 : 58
        let spriteName = FarmArtCatalog.animalSpriteName(animalId: animalDef.id)

        for (idx, instance) in pen.animals.enumerated() {
            let holder = SKNode()
            holder.position = slotOffsets[idx % slotOffsets.count]
            holder.zPosition = CGFloat(20 - idx)

            let shadow = CozyArtworkFactory.makeSoftShadow(width: spriteWidth * 0.7, height: spriteWidth * 0.3, alpha: 0.25)
            shadow.position = CGPoint(x: 0, y: -4)
            holder.addChild(shadow)

            let sprite = CozyArtworkFactory.makeSprite(named: spriteName, targetWidth: spriteWidth)
            sprite.anchorPoint = CGPoint(x: 0.5, y: 0.16)
            if idx.isMultiple(of: 2) {
                sprite.xScale = -1.0 // Varied facing directions look natural!
            }
            holder.addChild(sprite)

            switch instance.status {
            case .hungry:
                let sway = SKAction.repeatForever(
                    SKAction.sequence([
                        SKAction.moveBy(x: 4, y: 0, duration: 1.2),
                        SKAction.moveBy(x: -4, y: 0, duration: 1.2)
                    ])
                )
                holder.run(sway)

            case .producing:
                let wander = SKAction.repeatForever(
                    SKAction.sequence([
                        SKAction.moveBy(x: 7, y: 3, duration: 0.8),
                        SKAction.moveBy(x: -7, y: 2, duration: 0.8),
                        SKAction.moveBy(x: 0, y: -5, duration: 0.7)
                    ])
                )
                holder.run(wander)

            case .readyToCollect:
                let hop = SKAction.repeatForever(
                    SKAction.sequence([
                        SKAction.moveBy(x: 0, y: 8, duration: 0.28),
                        SKAction.moveBy(x: 0, y: -8, duration: 0.28),
                        SKAction.wait(forDuration: 0.45)
                    ])
                )
                sprite.run(hop)
            }

            animalsGroup.addChild(holder)
        }
    }

    private func rebuildStatusBadge(readyCount: Int, hungryCount: Int, pen: AnimalPenState, language: AppLanguage) {
        badgeGroup.removeAllChildren()

        let badgeText: String
        let borderHex: String

        if readyCount > 0 {
            badgeText = "✦ ×\(readyCount)"
            borderHex = "#F6AE2D"
        } else if pen.animals.isEmpty {
            badgeText = language == .vi ? "+ Mua thú" : "+ Adopt"
            borderHex = "#56A846"
        } else if hungryCount > 0 {
            badgeText = language == .vi ? "Cho ăn ×\(hungryCount)" : "Feed ×\(hungryCount)"
            borderHex = "#E86F51"
        } else {
            return
        }

        let badge = SKNode()
        badge.position = CGPoint(x: 0, y: 54)

        let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        label.fontSize = 11.5
        label.fontColor = SKColor(happyFarmHex: "#4E342E")
        label.verticalAlignmentMode = .center
        label.text = badgeText

        let pillWidth = max(62, label.frame.width + 20)
        let pill = SKShapeNode(rectOf: CGSize(width: pillWidth, height: 24), cornerRadius: 12)
        pill.fillColor = SKColor(happyFarmHex: "#FFF8E7", alpha: 0.97)
        pill.strokeColor = SKColor(happyFarmHex: borderHex)
        pill.lineWidth = 2.2

        badge.addChild(pill)
        badge.addChild(label)

        let bob = SKAction.repeatForever(
            SKAction.sequence([
                SKAction.moveBy(x: 0, y: 4.5, duration: 0.65),
                SKAction.moveBy(x: 0, y: -4.5, duration: 0.65)
            ])
        )
        badge.run(bob)
        badgeGroup.addChild(badge)
    }
}

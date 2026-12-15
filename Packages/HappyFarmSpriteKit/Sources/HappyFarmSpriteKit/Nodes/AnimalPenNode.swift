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
        buildIllustratedEnclosure()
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

    /// Uses dedicated illustrated isometric Animal Pen & Shelter sprite (zero primitive SKShapeNodes!).
    private func buildIllustratedEnclosure() {
        let targetWidth: CGFloat = animalDef.penFootprint.width >= 3 ? 286 : 244
        let shadow = CozyArtworkFactory.makeSoftShadow(width: targetWidth * 0.92, height: targetWidth * 0.46, alpha: 0.22)
        shadow.position = CGPoint(x: 0, y: -12)
        baseGroup.addChild(shadow)

        let penSprite = CozyArtworkFactory.makeSprite(
            named: FarmArtCatalog.penSpriteName(animalId: animalDef.id),
            targetWidth: targetWidth
        )
        penSprite.anchorPoint = CGPoint(x: 0.5, y: 0.42)
        penSprite.position = CGPoint(x: 0, y: 0)
        baseGroup.addChild(penSprite)
    }

    private func rebuildAnimals(pen: AnimalPenState) {
        animalsGroup.removeAllChildren()

        let slotOffsets: [CGPoint] = [
            CGPoint(x: -36, y: -6),
            CGPoint(x: 28, y: -8),
            CGPoint(x: -6, y: -28),
            CGPoint(x: -44, y: -26),
            CGPoint(x: 34, y: -26),
            CGPoint(x: 2, y: 4)
        ]

        let spriteWidth: CGFloat = (animalDef.id == "chicken" || animalDef.id == "duck") ? 46 : 58
        let idleTex = FarmArtCatalog.texture(named: FarmArtCatalog.animalSpriteName(animalId: animalDef.id))
        let walkTex = FarmArtCatalog.texture(named: FarmArtCatalog.animalWalkSpriteName(animalId: animalDef.id)) ?? idleTex
        let eatTex = FarmArtCatalog.texture(named: FarmArtCatalog.animalEatSpriteName(animalId: animalDef.id)) ?? idleTex

        for (idx, instance) in pen.animals.enumerated() {
            let holder = SKNode()
            holder.position = slotOffsets[idx % slotOffsets.count]
            holder.zPosition = CGFloat(25 - idx)

            let shadow = CozyArtworkFactory.makeSoftShadow(width: spriteWidth * 0.7, height: spriteWidth * 0.28, alpha: 0.25)
            shadow.position = CGPoint(x: 0, y: -4)
            holder.addChild(shadow)

            let sprite = CozyArtworkFactory.makeSprite(
                named: FarmArtCatalog.animalSpriteName(animalId: animalDef.id),
                targetWidth: spriteWidth
            )
            sprite.anchorPoint = CGPoint(x: 0.5, y: 0.16)
            let startFlipped = idx.isMultiple(of: 2)
            sprite.xScale = startFlipped ? -1.0 : 1.0
            holder.addChild(sprite)

            let phaseDelay = Double(idx) * 0.35

            switch instance.status {
            case .hungry:
                // Gentle idle breathing + occasional expectant glance
                let breathe = SKAction.repeatForever(
                    SKAction.sequence([
                        SKAction.scaleY(to: 1.04, duration: 0.8),
                        SKAction.scaleY(to: 0.98, duration: 0.8)
                    ])
                )
                sprite.run(SKAction.sequence([SKAction.wait(forDuration: phaseDelay), breathe]))

            case .producing:
                // Real Multi-Frame Animation: Alternating Walking Patrol + Pecking/Grazing Eating Cycle!
                if let idleTex, let walkTex, let eatTex {
                    let walkStepFrames = SKAction.animate(with: [idleTex, walkTex], timePerFrame: 0.24, resize: false, restore: false)
                    let eatFrames = SKAction.animate(with: [eatTex, idleTex, eatTex, idleTex], timePerFrame: 0.36, resize: false, restore: false)

                    let spriteAnim = SKAction.repeatForever(
                        SKAction.sequence([
                            SKAction.scaleX(to: -1.0, duration: 0.05),
                            SKAction.repeat(walkStepFrames, count: 3),
                            eatFrames,
                            SKAction.wait(forDuration: 0.5),
                            SKAction.scaleX(to: 1.0, duration: 0.05),
                            SKAction.repeat(walkStepFrames, count: 3),
                            eatFrames,
                            SKAction.wait(forDuration: 0.6)
                        ])
                    )
                    let holderMove = SKAction.repeatForever(
                        SKAction.sequence([
                            SKAction.wait(forDuration: 0.05),
                            SKAction.moveBy(x: 16, y: 5, duration: 1.44),
                            SKAction.wait(forDuration: 1.94),
                            SKAction.wait(forDuration: 0.05),
                            SKAction.moveBy(x: -16, y: -5, duration: 1.44),
                            SKAction.wait(forDuration: 2.04)
                        ])
                    )
                    sprite.run(SKAction.sequence([SKAction.wait(forDuration: phaseDelay), spriteAnim]))
                    holder.run(SKAction.sequence([SKAction.wait(forDuration: phaseDelay), holderMove]))
                }

            case .readyToCollect:
                // Joyful ready hop + proud flutter!
                let hop = SKAction.repeatForever(
                    SKAction.sequence([
                        SKAction.group([
                            SKAction.moveBy(x: 0, y: 8, duration: 0.26),
                            SKAction.scaleY(to: 1.08, duration: 0.26)
                        ]),
                        SKAction.group([
                            SKAction.moveBy(x: 0, y: -8, duration: 0.26),
                            SKAction.scaleY(to: 0.94, duration: 0.26)
                        ]),
                        SKAction.scaleY(to: 1.0, duration: 0.12),
                        SKAction.wait(forDuration: 0.45)
                    ])
                )
                sprite.run(SKAction.sequence([SKAction.wait(forDuration: phaseDelay), hop]))
            }

            animalsGroup.addChild(holder)
        }
    }

    /// Illustrated floating status bubble using real Product / Feed icons (ZERO emojis!).
    private func rebuildStatusBadge(readyCount: Int, hungryCount: Int, pen: AnimalPenState, language: AppLanguage) {
        badgeGroup.removeAllChildren()

        let badge = SKNode()
        badge.position = CGPoint(x: 0, y: 74)

        if readyCount > 0 {
            let pill = SKShapeNode(rectOf: CGSize(width: 68, height: 30), cornerRadius: 15)
            pill.fillColor = SKColor(happyFarmHex: "#FFF8E7", alpha: 0.97)
            pill.strokeColor = SKColor(happyFarmHex: "#F6AE2D")
            pill.lineWidth = 2.4
            badge.addChild(pill)

            let prodSprite = CozyArtworkFactory.makeSprite(named: animalDef.productItemId, targetWidth: 22)
            prodSprite.position = CGPoint(x: -14, y: 0)
            badge.addChild(prodSprite)

            let countLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
            countLabel.fontSize = 12
            countLabel.fontColor = SKColor(happyFarmHex: "#4E342E")
            countLabel.verticalAlignmentMode = .center
            countLabel.position = CGPoint(x: 13, y: 0)
            countLabel.text = "×\(readyCount)"
            badge.addChild(countLabel)

            let spark = CozyArtworkFactory.makeSprite(named: "fx_sparkle", targetWidth: 15)
            spark.position = CGPoint(x: 32, y: 12)
            badge.addChild(spark)
        } else if pen.animals.isEmpty {
            let pill = SKShapeNode(rectOf: CGSize(width: 78, height: 26), cornerRadius: 13)
            pill.fillColor = SKColor(happyFarmHex: "#FFF8E7", alpha: 0.97)
            pill.strokeColor = SKColor(happyFarmHex: "#56A846")
            pill.lineWidth = 2.2
            badge.addChild(pill)

            let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
            label.fontSize = 11.5
            label.fontColor = SKColor(happyFarmHex: "#4E342E")
            label.verticalAlignmentMode = .center
            label.text = language == .vi ? "+ Mua thú" : "+ Adopt"
            badge.addChild(label)
        } else if hungryCount > 0 {
            let pill = SKShapeNode(rectOf: CGSize(width: 68, height: 30), cornerRadius: 15)
            pill.fillColor = SKColor(happyFarmHex: "#FFF8E7", alpha: 0.97)
            pill.strokeColor = SKColor(happyFarmHex: "#E86F51")
            pill.lineWidth = 2.2
            badge.addChild(pill)

            let feedSprite = CozyArtworkFactory.makeSprite(named: "ui_seed_pouch", targetWidth: 20)
            feedSprite.position = CGPoint(x: -14, y: 0)
            badge.addChild(feedSprite)

            let countLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
            countLabel.fontSize = 12
            countLabel.fontColor = SKColor(happyFarmHex: "#E86F51")
            countLabel.verticalAlignmentMode = .center
            countLabel.position = CGPoint(x: 12, y: 0)
            countLabel.text = "×\(hungryCount)"
            badge.addChild(countLabel)
        } else {
            return
        }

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

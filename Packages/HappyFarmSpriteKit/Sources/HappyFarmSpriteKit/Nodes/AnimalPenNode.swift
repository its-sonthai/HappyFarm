import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit

/// Renders an illustrated Animal Pen enclosure and manages persistent `AnimalEntityNode`s
/// with autonomous movement, smooth multi-frame animations, and zero destructive rebuilds.
@MainActor
public final class AnimalPenNode: SKNode {
    public let penId: UUID
    public let animalDef: AnimalDefinition
    private let projection: IsometricProjection

    private let baseGroup = SKNode()
    private let animalsGroup = SKNode()
    private let badgeGroup = SKNode()

    public private(set) var animalNodes: [UUID: AnimalEntityNode] = [:]
    private var lastBadgeSignature: String = ""

    private let wanderBounds: CGRect
    private let troughPoint: CGPoint
    private let waterPoint: CGPoint

    public init(penId: UUID, animalDef: AnimalDefinition, projection: IsometricProjection) {
        self.penId = penId
        self.animalDef = animalDef
        self.projection = projection

        let isLarge = animalDef.penFootprint.width >= 3
        self.wanderBounds = isLarge
            ? CGRect(x: -66, y: -42, width: 132, height: 52)
            : CGRect(x: -54, y: -36, width: 108, height: 44)
        self.troughPoint = CGPoint(x: wanderBounds.minX + 20, y: wanderBounds.midY + 6)
        self.waterPoint = CGPoint(x: wanderBounds.maxX - 18, y: wanderBounds.midY - 6)

        super.init()

        addChild(baseGroup)
        animalsGroup.zPosition = 2
        addChild(animalsGroup)
        badgeGroup.zPosition = 40
        addChild(badgeGroup)
        buildIllustratedEnclosure()
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func sync(with pen: AnimalPenState, language: AppLanguage) {
        // 1. Differential sync of persistent AnimalEntityNodes (NEVER destroys active animals!)
        let currentIds = Set(pen.animals.map(\.id))
        for (existingId, node) in animalNodes where !currentIds.contains(existingId) {
            node.removeFromParent()
            animalNodes.removeValue(forKey: existingId)
        }

        let spawnSlots: [CGPoint] = [
            CGPoint(x: -32, y: -12),
            CGPoint(x: 26, y: -14),
            CGPoint(x: -4, y: -28),
            CGPoint(x: -42, y: -26),
            CGPoint(x: 34, y: -26),
            CGPoint(x: 4, y: -4)
        ]

        for (idx, instance) in pen.animals.enumerated() {
            let entity: AnimalEntityNode
            if let existing = animalNodes[instance.id] {
                entity = existing
            } else {
                let spawn = spawnSlots[idx % spawnSlots.count]
                let created = AnimalEntityNode(
                    animalInstanceId: instance.id,
                    animalId: pen.animalId,
                    initialPosition: spawn
                )
                animalsGroup.addChild(created)
                animalNodes[instance.id] = created
                entity = created
            }
            entity.syncGameplayStatus(instance.status)
        }

        // 2. Differential sync of floating product/hungry badge
        let readyCount = pen.animals.filter { $0.status == .readyToCollect }.count
        let hungryCount = pen.animals.filter { $0.status == .hungry }.count
        let badgeSignature = "\(pen.animals.count)_\(readyCount)_\(hungryCount)_\(language.rawValue)"
        if badgeSignature != lastBadgeSignature {
            lastBadgeSignature = badgeSignature
            rebuildStatusBadge(readyCount: readyCount, hungryCount: hungryCount, pen: pen, language: language)
        }
    }

    /// Drives per-frame autonomous movement, steering, and separation for every animal in this pen.
    public func updateAnimals(deltaTime dt: TimeInterval) {
        guard !animalNodes.isEmpty else { return }
        let peers = Array(animalNodes.values)
        for entity in peers {
            entity.update(
                deltaTime: dt,
                bounds: wanderBounds,
                troughPoint: troughPoint,
                waterPoint: waterPoint,
                peers: peers
            )
        }
    }

    public func triggerAllAnimalsInteraction() {
        for entity in animalNodes.values {
            entity.triggerInteraction()
        }
    }

    private func buildIllustratedEnclosure() {
        let targetWidth: CGFloat = animalDef.penFootprint.width >= 3 ? 286 : 244
        let shadow = CozyArtworkFactory.makeContactShadow(
            width: targetWidth * 0.94,
            height: targetWidth * 0.48,
            alpha: 0.30
        )
        shadow.position = CGPoint(x: 0, y: -12)
        baseGroup.addChild(shadow)

        let penSprite = CozyArtworkFactory.makeSprite(
            named: FarmArtCatalog.penSpriteName(animalId: animalDef.id),
            targetWidth: targetWidth
        )
        penSprite.anchorPoint = CGPoint(x: 0.5, y: 0.42)
        penSprite.position = .zero
        baseGroup.addChild(penSprite)
    }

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

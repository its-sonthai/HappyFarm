import CoreGraphics
import Foundation
import SpriteKit

@MainActor
public enum FarmEffects {
    public static func spawnPlantPuff(in parent: SKNode, at position: CGPoint) {
        for index in 0..<5 {
            let angle = CGFloat(index) * (.pi * 2.0 / 5.0)
            let spriteName = (index % 2 == 0) ? "fx_puff" : "fx_leaf_fresh"
            let puff = CozyArtworkFactory.makeSprite(named: spriteName, targetWidth: index % 2 == 0 ? 18 : 13)
            puff.position = position
            puff.zPosition = 95_000
            puff.alpha = 0.88
            parent.addChild(puff)

            let dx = cos(angle) * 24
            let dy = sin(angle) * 14 + 12
            let action = SKAction.group([
                SKAction.moveBy(x: dx, y: dy, duration: 0.44),
                SKAction.rotate(byAngle: index % 2 == 0 ? 0.3 : -0.9, duration: 0.44),
                SKAction.scale(to: 1.35, duration: 0.44),
                SKAction.fadeOut(withDuration: 0.44)
            ])
            puff.run(SKAction.sequence([action, .removeFromParent()]))
        }
    }

    public static func spawnWaterSplash(in parent: SKNode, at position: CGPoint) {
        // Subtle expanding shimmering water ring on the soil
        let ring = CozyArtworkFactory.makeSprite(named: "fx_sunbeam_soft", targetWidth: 30)
        ring.color = SKColor(happyFarmHex: "#8ED8FF")
        ring.colorBlendFactor = 0.7
        ring.position = CGPoint(x: position.x, y: position.y - 4)
        ring.yScale = 0.5
        ring.alpha = 0.65
        ring.zPosition = 94_800
        parent.addChild(ring)
        ring.run(SKAction.sequence([
            SKAction.group([
                SKAction.scaleX(to: 2.2, y: 1.1, duration: 0.46),
                SKAction.fadeOut(withDuration: 0.46)
            ]),
            .removeFromParent()
        ]))

        for index in 0..<6 {
            let angle = CGFloat(index) * (.pi * 2.0 / 6.0) + 0.25
            let droplet = CozyArtworkFactory.makeSprite(named: "fx_droplet", targetWidth: 14)
            droplet.position = CGPoint(x: position.x, y: position.y + 8)
            droplet.zPosition = 95_000
            droplet.zRotation = -angle * 0.25
            parent.addChild(droplet)

            let dx = cos(angle) * 28
            let dy = sin(angle) * 16 + 18
            let rise = SKAction.moveBy(x: dx * 0.6, y: dy, duration: 0.22)
            rise.timingMode = .easeOut
            let drop = SKAction.moveBy(x: dx * 0.4, y: -14, duration: 0.24)
            drop.timingMode = .easeIn
            let splash = SKAction.group([
                SKAction.sequence([rise, drop]),
                SKAction.fadeOut(withDuration: 0.46)
            ])
            droplet.run(SKAction.sequence([splash, .removeFromParent()]))
        }
    }

    public static func spawnHarvestBurst(
        in parent: SKNode,
        at position: CGPoint,
        accentHex: String,
        floatingText: String,
        itemSpriteName: String? = nil
    ) {
        _ = accentHex
        // Launch 2 joyful harvested item icons arcing outward when provided!
        if let itemSpriteName {
            for idx in 0..<2 {
                let side: CGFloat = (idx == 0) ? -1.0 : 1.0
                let icon = CozyArtworkFactory.makeSprite(named: itemSpriteName, targetWidth: 28)
                icon.position = CGPoint(x: position.x + side * 6, y: position.y + 14)
                icon.zPosition = 96_800
                icon.setScale(0.6)
                parent.addChild(icon)

                let arcUp = SKAction.moveBy(x: side * 22, y: 42, duration: 0.28)
                arcUp.timingMode = .easeOut
                let settle = SKAction.moveBy(x: side * 12, y: 12, duration: 0.34)
                settle.timingMode = .easeIn
                let seq = SKAction.sequence([
                    SKAction.wait(forDuration: Double(idx) * 0.06),
                    SKAction.group([
                        SKAction.scale(to: 1.08, duration: 0.22),
                        SKAction.sequence([arcUp, settle]),
                        SKAction.sequence([SKAction.wait(forDuration: 0.28), SKAction.fadeOut(withDuration: 0.34)])
                    ]),
                    .removeFromParent()
                ])
                icon.run(seq)
            }
        }

        for index in 0..<7 {
            let angle = CGFloat(index) * (.pi * 2.0 / 7.0)
            let spriteName = (index % 3 == 0) ? "fx_leaf_fresh" : "fx_sparkle"
            let spark = CozyArtworkFactory.makeSprite(named: spriteName, targetWidth: index % 3 == 0 ? 15 : 18)
            spark.position = CGPoint(x: position.x, y: position.y + 12)
            spark.zPosition = 96_000
            parent.addChild(spark)

            let burst = SKAction.group([
                SKAction.moveBy(x: cos(angle) * 36, y: sin(angle) * 22 + 22, duration: 0.54),
                SKAction.rotate(byAngle: .pi * 0.7, duration: 0.54),
                SKAction.scale(to: 0.35, duration: 0.54),
                SKAction.fadeOut(withDuration: 0.54)
            ])
            spark.run(SKAction.sequence([burst, .removeFromParent()]))
        }

        spawnFloatingBanner(in: parent, at: CGPoint(x: position.x, y: position.y + 24), text: floatingText, colorHex: "#FFF8E7")
    }

    /// Lush celebration fountain for Level-Up milestones using petals, sparkles, and golden coins.
    public static func spawnLevelUpCelebration(in parent: SKNode, at position: CGPoint, level: Int) {
        let confettiNames = ["fx_sparkle", "fx_petal_pink", "ui_coin", "fx_leaf_fresh"]
        for index in 0..<14 {
            let angle = CGFloat(index) * (.pi * 2.0 / 14.0)
            let name = confettiNames[index % confettiNames.count]
            let node = CozyArtworkFactory.makeSprite(named: name, targetWidth: name == "ui_coin" ? 22 : 18)
            node.position = CGPoint(x: position.x, y: position.y + 10)
            node.zPosition = 97_600
            parent.addChild(node)

            let radius: CGFloat = 58 + CGFloat(index % 3) * 18
            let move = SKAction.moveBy(x: cos(angle) * radius, y: sin(angle) * radius * 0.75 + 48, duration: 0.85)
            move.timingMode = .easeOut
            let celebration = SKAction.sequence([
                SKAction.wait(forDuration: Double(index % 4) * 0.04),
                SKAction.group([
                    move,
                    SKAction.rotate(byAngle: (index % 2 == 0 ? 1 : -1) * .pi, duration: 0.85),
                    SKAction.sequence([SKAction.wait(forDuration: 0.45), SKAction.fadeOut(withDuration: 0.40)])
                ]),
                .removeFromParent()
            ])
            node.run(celebration)
        }

        spawnFloatingBanner(in: parent, at: CGPoint(x: position.x, y: position.y + 26), text: "LEVEL \(level)!", colorHex: "#FFE156")
    }

    /// Animated coins fountain when selling farm products (Section 5 animation requirement).
    public static func spawnCoinsBurst(in parent: SKNode, at position: CGPoint, coinsEarned: Int) {
        for index in 0..<6 {
            let spreadX = CGFloat(index - 3) * 14 + 7
            let coin = CozyArtworkFactory.makeSprite(named: "ui_coin", targetWidth: 24)
            coin.position = CGPoint(x: position.x + spreadX * 0.3, y: position.y + 6)
            coin.zPosition = 97_000
            parent.addChild(coin)

            let delay = Double(index) * 0.06
            let arc = SKAction.sequence([
                SKAction.wait(forDuration: delay),
                SKAction.group([
                    SKAction.moveBy(x: spreadX, y: 48 + CGFloat(index % 3) * 10, duration: 0.65),
                    SKAction.sequence([
                        SKAction.scaleX(to: 0.35, duration: 0.16),
                        SKAction.scaleX(to: 1.0, duration: 0.16),
                        SKAction.scaleX(to: 0.35, duration: 0.16),
                        SKAction.scaleX(to: 1.0, duration: 0.17)
                    ]),
                    SKAction.fadeOut(withDuration: 0.65)
                ]),
                .removeFromParent()
            ])
            coin.run(arc)
        }

        spawnFloatingBanner(in: parent, at: CGPoint(x: position.x, y: position.y + 34), text: "+\(coinsEarned)", colorHex: "#FFE156")
    }

    public static func spawnFloatingBanner(
        in parent: SKNode,
        at position: CGPoint,
        text: String,
        colorHex: String
    ) {
        let container = SKNode()
        container.position = position
        container.zPosition = 98_000

        let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        label.fontSize = 15
        label.fontColor = SKColor(happyFarmHex: colorHex)
        label.text = text
        label.verticalAlignmentMode = .center

        let bgWidth = max(62, label.frame.width + 20)
        let bg = SKShapeNode(rectOf: CGSize(width: bgWidth, height: 26), cornerRadius: 13)
        bg.fillColor = SKColor(happyFarmHex: "#4E342E", alpha: 0.88)
        bg.strokeColor = SKColor(happyFarmHex: "#F6AE2D")
        bg.lineWidth = 1.8

        container.addChild(bg)
        container.addChild(label)
        parent.addChild(container)

        let floatUp = SKAction.sequence([
            SKAction.scale(to: 1.12, duration: 0.12),
            SKAction.scale(to: 1.0, duration: 0.1),
            SKAction.group([
                SKAction.moveBy(x: 0, y: 42, duration: 0.9),
                SKAction.fadeOut(withDuration: 0.9)
            ]),
            .removeFromParent()
        ])
        container.run(floatUp)
    }

    public static func spawnHeartsBurst(in parent: SKNode, at position: CGPoint) {
        for index in 0..<4 {
            let heart = CozyArtworkFactory.makeSprite(named: "fx_heart", targetWidth: 18)
            heart.position = CGPoint(x: position.x + CGFloat(index - 1) * 14 - 5, y: position.y + 18)
            heart.zPosition = 96_500
            parent.addChild(heart)

            let delay = Double(index) * 0.08
            let rise = SKAction.sequence([
                SKAction.wait(forDuration: delay),
                SKAction.group([
                    SKAction.moveBy(x: CGFloat(index - 1) * 8, y: 38, duration: 0.8),
                    SKAction.scale(to: 1.2, duration: 0.8),
                    SKAction.fadeOut(withDuration: 0.8)
                ]),
                .removeFromParent()
            ])
            heart.run(rise)
        }
    }

    public static func spawnConstructionDust(in parent: SKNode, at position: CGPoint) {
        for index in 0..<8 {
            let angle = CGFloat(index) * (.pi * 2.0 / 8.0)
            let puff = CozyArtworkFactory.makeSprite(named: "fx_puff", targetWidth: 28)
            puff.position = position
            puff.zPosition = 95_500
            parent.addChild(puff)

            let expand = SKAction.group([
                SKAction.moveBy(x: cos(angle) * 44, y: sin(angle) * 24 + 10, duration: 0.55),
                SKAction.scale(to: 1.65, duration: 0.55),
                SKAction.fadeOut(withDuration: 0.55)
            ])
            puff.run(SKAction.sequence([expand, .removeFromParent()]))
        }
    }
}

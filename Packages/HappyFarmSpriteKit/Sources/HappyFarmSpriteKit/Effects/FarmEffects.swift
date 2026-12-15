import CoreGraphics
import Foundation
import SpriteKit

@MainActor
public enum FarmEffects {
    public static func spawnPlantPuff(in parent: SKNode, at position: CGPoint) {
        for index in 0..<5 {
            let angle = CGFloat(index) * (.pi * 2.0 / 5.0)
            let puff = CozyArtworkFactory.makeSprite(named: "fx_puff", targetWidth: 18)
            puff.position = position
            puff.zPosition = 95_000
            puff.alpha = 0.85
            parent.addChild(puff)

            let dx = cos(angle) * 24
            let dy = sin(angle) * 14 + 10
            let action = SKAction.group([
                SKAction.moveBy(x: dx, y: dy, duration: 0.42),
                SKAction.scale(to: 1.45, duration: 0.42),
                SKAction.fadeOut(withDuration: 0.42)
            ])
            puff.run(SKAction.sequence([action, .removeFromParent()]))
        }
    }

    public static func spawnWaterSplash(in parent: SKNode, at position: CGPoint) {
        for index in 0..<6 {
            let angle = CGFloat(index) * (.pi * 2.0 / 6.0) + 0.25
            let droplet = CozyArtworkFactory.makeSprite(named: "fx_droplet", targetWidth: 14)
            droplet.position = CGPoint(x: position.x, y: position.y + 8)
            droplet.zPosition = 95_000
            droplet.zRotation = -angle * 0.25
            parent.addChild(droplet)

            let dx = cos(angle) * 26
            let dy = sin(angle) * 16 + 16
            let splash = SKAction.group([
                SKAction.moveBy(x: dx, y: dy, duration: 0.45),
                SKAction.fadeOut(withDuration: 0.45)
            ])
            droplet.run(SKAction.sequence([splash, .removeFromParent()]))
        }
    }

    public static func spawnHarvestBurst(
        in parent: SKNode,
        at position: CGPoint,
        accentHex: String,
        floatingText: String
    ) {
        _ = accentHex
        for index in 0..<7 {
            let angle = CGFloat(index) * (.pi * 2.0 / 7.0)
            let spark = CozyArtworkFactory.makeSprite(named: "fx_sparkle", targetWidth: 18)
            spark.position = CGPoint(x: position.x, y: position.y + 12)
            spark.zPosition = 96_000
            parent.addChild(spark)

            let burst = SKAction.group([
                SKAction.moveBy(x: cos(angle) * 34, y: sin(angle) * 22 + 20, duration: 0.52),
                SKAction.rotate(byAngle: .pi * 0.6, duration: 0.52),
                SKAction.scale(to: 0.35, duration: 0.52),
                SKAction.fadeOut(withDuration: 0.52)
            ])
            spark.run(SKAction.sequence([burst, .removeFromParent()]))
        }

        spawnFloatingBanner(in: parent, at: CGPoint(x: position.x, y: position.y + 24), text: floatingText, colorHex: "#FFF8E7")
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

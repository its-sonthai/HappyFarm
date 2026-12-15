import CoreGraphics
import Foundation
import SpriteKit

@MainActor
public enum FarmEffects {
    public static func spawnPlantPuff(in parent: SKNode, at position: CGPoint) {
        for index in 0..<5 {
            let angle = CGFloat(index) * (.pi * 2.0 / 5.0)
            let puff = SKShapeNode(circleOfRadius: 4.5)
            puff.fillColor = SKColor(happyFarmHex: "#D9B99B", alpha: 0.85)
            puff.strokeColor = .clear
            puff.position = position
            puff.zPosition = 95_000
            parent.addChild(puff)

            let dx = cos(angle) * 20
            let dy = sin(angle) * 12 + 8
            let action = SKAction.group([
                SKAction.moveBy(x: dx, y: dy, duration: 0.35),
                SKAction.scale(to: 1.4, duration: 0.35),
                SKAction.fadeOut(withDuration: 0.35)
            ])
            puff.run(SKAction.sequence([action, .removeFromParent()]))
        }
    }

    public static func spawnWaterSplash(in parent: SKNode, at position: CGPoint) {
        for index in 0..<6 {
            let angle = CGFloat(index) * (.pi * 2.0 / 6.0) + 0.3
            let droplet = SKShapeNode(circleOfRadius: 3.5)
            droplet.fillColor = SKColor(happyFarmHex: "#5BC0EB")
            droplet.strokeColor = SKColor(happyFarmHex: "#FFFFFF", alpha: 0.8)
            droplet.lineWidth = 1.0
            droplet.position = CGPoint(x: position.x, y: position.y + 8)
            droplet.zPosition = 95_000
            parent.addChild(droplet)

            let dx = cos(angle) * 22
            let dy = sin(angle) * 14 + 12
            let splash = SKAction.group([
                SKAction.moveBy(x: dx, y: dy, duration: 0.4),
                SKAction.fadeOut(withDuration: 0.4)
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
        for index in 0..<8 {
            let angle = CGFloat(index) * (.pi * 2.0 / 8.0)
            let spark = SKShapeNode(circleOfRadius: 4.0)
            spark.fillColor = index.isMultiple(of: 2) ? SKColor(happyFarmHex: accentHex) : SKColor(happyFarmHex: "#FFE156")
            spark.strokeColor = SKColor(happyFarmHex: "#4E342E", alpha: 0.6)
            spark.lineWidth = 1.0
            spark.position = CGPoint(x: position.x, y: position.y + 10)
            spark.zPosition = 96_000
            parent.addChild(spark)

            let burst = SKAction.group([
                SKAction.moveBy(x: cos(angle) * 30, y: sin(angle) * 20 + 18, duration: 0.5),
                SKAction.scale(to: 0.3, duration: 0.5),
                SKAction.fadeOut(withDuration: 0.5)
            ])
            spark.run(SKAction.sequence([burst, .removeFromParent()]))
        }

        spawnFloatingBanner(in: parent, at: CGPoint(x: position.x, y: position.y + 20), text: floatingText, colorHex: "#FFF8E7")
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
        bg.fillColor = SKColor(happyFarmHex: "#4E342E", alpha: 0.85)
        bg.strokeColor = SKColor(happyFarmHex: "#F6AE2D")
        bg.lineWidth = 1.5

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
            let heart = SKLabelNode(text: "♥")
            heart.fontSize = 15
            heart.fontColor = SKColor(happyFarmHex: "#EC4E6E")
            heart.position = CGPoint(x: position.x + CGFloat(index - 1) * 10 - 5, y: position.y + 18)
            heart.zPosition = 96_500
            parent.addChild(heart)

            let rise = SKAction.group([
                SKAction.moveBy(x: CGFloat(index - 1) * 6, y: 34, duration: 0.75),
                SKAction.fadeOut(withDuration: 0.75)
            ])
            heart.run(SKAction.sequence([rise, .removeFromParent()]))
        }
    }

    public static func spawnConstructionDust(in parent: SKNode, at position: CGPoint) {
        for index in 0..<8 {
            let angle = CGFloat(index) * (.pi * 2.0 / 8.0)
            let puff = SKShapeNode(circleOfRadius: 7.0)
            puff.fillColor = SKColor(happyFarmHex: "#FFF4DC", alpha: 0.9)
            puff.strokeColor = .clear
            puff.position = position
            puff.zPosition = 95_500
            parent.addChild(puff)

            let expand = SKAction.group([
                SKAction.moveBy(x: cos(angle) * 38, y: sin(angle) * 20 + 8, duration: 0.5),
                SKAction.scale(to: 1.6, duration: 0.5),
                SKAction.fadeOut(withDuration: 0.5)
            ])
            puff.run(SKAction.sequence([expand, .removeFromParent()]))
        }
    }
}

import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit

@MainActor
enum CozyArtworkFactory {
    static func makeDiamondPath(projection: IsometricProjection, scale: CGFloat = 1.0) -> CGPath {
        let path = CGMutablePath()
        let pts = projection.diamondPathPoints()
        if let first = pts.first {
            path.move(to: CGPoint(x: first.x * scale, y: first.y * scale))
            for pt in pts.dropFirst() {
                path.addLine(to: CGPoint(x: pt.x * scale, y: pt.y * scale))
            }
            path.closeSubpath()
        }
        return path
    }

    static func makeSprite(named name: String, targetWidth: CGFloat) -> SKSpriteNode {
        if let texture = FarmArtCatalog.texture(named: name) {
            let texSize = texture.size()
            let aspect = texSize.width > 0 ? texSize.height / texSize.width : 1.0
            let node = SKSpriteNode(texture: texture, size: CGSize(width: targetWidth, height: targetWidth * aspect))
            return node
        }
        return SKSpriteNode(color: SKColor(happyFarmHex: "#E8B949"), size: CGSize(width: targetWidth * 0.5, height: targetWidth * 0.5))
    }

    static func makeSoftShadow(width: CGFloat, height: CGFloat, alpha: CGFloat = 0.24) -> SKShapeNode {
        let shadow = SKShapeNode(ellipseOf: CGSize(width: width, height: height))
        shadow.fillColor = SKColor(happyFarmHex: "#3A4E1F", alpha: alpha)
        shadow.strokeColor = .clear
        return shadow
    }

    static func makeSunlitPathTile(projection: IsometricProjection) -> SKNode {
        let container = SKNode()
        let outer = SKShapeNode(path: makeDiamondPath(projection: projection, scale: 0.94))
        outer.fillColor = SKColor(happyFarmHex: "#F0D596", alpha: 0.88)
        outer.strokeColor = SKColor(happyFarmHex: "#DEC07C", alpha: 0.6)
        outer.lineWidth = 1.2
        container.addChild(outer)

        let stone = SKShapeNode(path: makeDiamondPath(projection: projection, scale: 0.62))
        stone.fillColor = SKColor(happyFarmHex: "#F7E2AE", alpha: 0.55)
        stone.strokeColor = .clear
        stone.position = CGPoint(x: -3, y: 2)
        container.addChild(stone)

        return container
    }

    static func makeFarmhouseNode() -> SKNode {
        let root = SKNode()
        let shadow = makeSoftShadow(width: 225, height: 110, alpha: 0.28)
        shadow.position = CGPoint(x: 4, y: -52)
        root.addChild(shadow)

        let house = makeSprite(named: "landmark_farmhouse", targetWidth: 268)
        house.anchorPoint = CGPoint(x: 0.5, y: 0.26)
        house.position = CGPoint(x: 0, y: -36)
        root.addChild(house)

        // Zero-allocation gentle chimney smoke puff
        let puff = SKShapeNode(circleOfRadius: 6)
        puff.fillColor = SKColor(happyFarmHex: "#FFFDF7", alpha: 0.78)
        puff.strokeColor = .clear
        puff.position = CGPoint(x: -66, y: 140)
        puff.alpha = 0
        root.addChild(puff)

        let puffCycle = SKAction.repeatForever(
            SKAction.sequence([
                SKAction.group([
                    SKAction.move(to: CGPoint(x: -66, y: 140), duration: 0),
                    SKAction.scale(to: 0.65, duration: 0),
                    SKAction.fadeAlpha(to: 0.72, duration: 0.25)
                ]),
                SKAction.group([
                    SKAction.moveBy(x: 16, y: 42, duration: 2.3),
                    SKAction.scale(to: 2.2, duration: 2.3),
                    SKAction.fadeOut(withDuration: 2.3)
                ]),
                SKAction.wait(forDuration: 0.8)
            ])
        )
        puff.run(puffCycle)

        return root
    }

    static func makeOrderBoardNode() -> SKNode {
        let root = SKNode()
        let roadPad = SKShapeNode(ellipseOf: CGSize(width: 215, height: 102))
        roadPad.fillColor = SKColor(happyFarmHex: "#E3C184", alpha: 0.82)
        roadPad.strokeColor = SKColor(happyFarmHex: "#C7A266", alpha: 0.55)
        roadPad.lineWidth = 2.0
        roadPad.position = CGPoint(x: 0, y: -22)
        root.addChild(roadPad)

        let shadow = makeSoftShadow(width: 184, height: 84, alpha: 0.24)
        shadow.position = CGPoint(x: 2, y: -28)
        root.addChild(shadow)

        let truckAndBoard = makeSprite(named: "landmark_order_truck", targetWidth: 210)
        truckAndBoard.anchorPoint = CGPoint(x: 0.5, y: 0.25)
        truckAndBoard.position = CGPoint(x: 0, y: -20)
        root.addChild(truckAndBoard)

        return root
    }

    static func makePropSprite(named name: String, targetWidth: CGFloat, anchorY: CGFloat = 0.22) -> SKNode {
        let root = SKNode()
        let shadow = makeSoftShadow(width: targetWidth * 0.72, height: targetWidth * 0.34, alpha: 0.24)
        shadow.position = CGPoint(x: 2, y: -4)
        root.addChild(shadow)

        let sprite = makeSprite(named: name, targetWidth: targetWidth)
        sprite.anchorPoint = CGPoint(x: 0.5, y: anchorY)
        root.addChild(sprite)

        // Subtle wind rustle for trees
        if name.contains("tree") {
            let sway = SKAction.repeatForever(
                SKAction.sequence([
                    SKAction.rotate(toAngle: 0.018, duration: 1.8),
                    SKAction.rotate(toAngle: -0.018, duration: 1.8)
                ])
            )
            sprite.run(sway)
        }

        return root
    }

    static func makeChibiCharacterNode(
        spriteName: String,
        targetWidth: CGFloat,
        patrolOffset: CGPoint
    ) -> SKNode {
        let root = SKNode()

        let shadow = makeSoftShadow(width: targetWidth * 0.65, height: targetWidth * 0.3, alpha: 0.26)
        shadow.position = CGPoint(x: 0, y: -2)
        root.addChild(shadow)

        let sprite = makeSprite(named: spriteName, targetWidth: targetWidth)
        sprite.anchorPoint = CGPoint(x: 0.5, y: 0.12)
        root.addChild(sprite)

        // Cute gentle hop-idle animation
        let hop = SKAction.repeatForever(
            SKAction.sequence([
                SKAction.moveBy(x: 0, y: 4.5, duration: 0.32),
                SKAction.moveBy(x: 0, y: -4.5, duration: 0.32),
                SKAction.wait(forDuration: 0.35)
            ])
        )
        sprite.run(hop)

        if patrolOffset != .zero {
            let stroll = SKAction.repeatForever(
                SKAction.sequence([
                    SKAction.moveBy(x: patrolOffset.x, y: patrolOffset.y, duration: 3.4),
                    SKAction.wait(forDuration: 1.8),
                    SKAction.moveBy(x: -patrolOffset.x, y: -patrolOffset.y, duration: 3.4),
                    SKAction.wait(forDuration: 2.0)
                ])
            )
            root.run(stroll)
        }

        return root
    }

    static func makeLockedZoneSign(zone: LandZoneDefinition, language: AppLanguage) -> SKNode {
        let root = SKNode()

        // Soft warm wooden signpost card
        let shadow = SKShapeNode(rectOf: CGSize(width: 140, height: 38), cornerRadius: 15)
        shadow.fillColor = SKColor(happyFarmHex: "#5C3D2E", alpha: 0.4)
        shadow.strokeColor = .clear
        shadow.position = CGPoint(x: 0, y: -4)
        root.addChild(shadow)

        let pill = SKShapeNode(rectOf: CGSize(width: 140, height: 36), cornerRadius: 14)
        pill.fillColor = SKColor(happyFarmHex: "#FFF5DC", alpha: 0.96)
        pill.strokeColor = SKColor(happyFarmHex: "#8C5A34")
        pill.lineWidth = 2.4
        root.addChild(pill)

        let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        label.fontSize = 11.5
        label.fontColor = SKColor(happyFarmHex: "#5C3D2E")
        label.verticalAlignmentMode = .center
        label.text = "🔒 Lv \(zone.unlockLevel) • \(zone.name.text(for: language))"
        root.addChild(label)

        return root
    }

    static func makeGoldenHourOverlay(size: CGSize) -> SKNode {
        let overlay = SKNode()
        overlay.zPosition = 90_000

        // Soft warm sunlit corner bloom (top-left golden hour atmosphere)
        let bloom = SKShapeNode(circleOfRadius: max(size.width, size.height) * 0.72)
        bloom.fillColor = SKColor(happyFarmHex: "#FFE29A", alpha: 0.14)
        bloom.strokeColor = .clear
        bloom.blendMode = .add
        bloom.position = CGPoint(x: -size.width * 0.42, y: size.height * 0.42)
        overlay.addChild(bloom)

        let innerSun = SKShapeNode(circleOfRadius: max(size.width, size.height) * 0.38)
        innerSun.fillColor = SKColor(happyFarmHex: "#FFF0C2", alpha: 0.12)
        innerSun.strokeColor = .clear
        innerSun.blendMode = .add
        innerSun.position = CGPoint(x: -size.width * 0.45, y: size.height * 0.46)
        overlay.addChild(innerSun)

        return overlay
    }
}

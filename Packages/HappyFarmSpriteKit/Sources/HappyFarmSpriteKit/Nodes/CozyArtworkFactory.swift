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
            return SKSpriteNode(texture: texture, size: CGSize(width: targetWidth, height: targetWidth * aspect))
        }
        return SKSpriteNode(color: .clear, size: CGSize(width: targetWidth, height: targetWidth))
    }

    static func makeSoftShadow(width: CGFloat, height: CGFloat, alpha: CGFloat = 0.24) -> SKShapeNode {
        let shadow = SKShapeNode(ellipseOf: CGSize(width: width, height: height))
        shadow.fillColor = SKColor(happyFarmHex: "#3A4E1F", alpha: alpha)
        shadow.strokeColor = .clear
        return shadow
    }

    /// Hand-painted sandstone & cobblestone isometric footpath tile (zero SKShapeNode geometry).
    static func makeSunlitPathTile(projection: IsometricProjection) -> SKNode {
        makeSprite(named: "path_cobble_tile", targetWidth: projection.tileWidth * 1.12)
    }

    static func makeFarmhouseNode() -> SKNode {
        let root = SKNode()
        let shadow = makeSoftShadow(width: 228, height: 112, alpha: 0.28)
        shadow.position = CGPoint(x: 4, y: -52)
        root.addChild(shadow)

        let house = makeSprite(named: "landmark_farmhouse", targetWidth: 268)
        house.anchorPoint = CGPoint(x: 0.5, y: 0.26)
        house.position = CGPoint(x: 0, y: -36)
        root.addChild(house)

        // Illustrated hand-painted chimney smoke puff cycling smoothly
        let puff = makeSprite(named: "fx_puff", targetWidth: 20)
        puff.position = CGPoint(x: -66, y: 140)
        puff.alpha = 0
        root.addChild(puff)

        let puffCycle = SKAction.repeatForever(
            SKAction.sequence([
                SKAction.group([
                    SKAction.move(to: CGPoint(x: -66, y: 140), duration: 0),
                    SKAction.scale(to: 0.55, duration: 0),
                    SKAction.fadeAlpha(to: 0.78, duration: 0.25)
                ]),
                SKAction.group([
                    SKAction.moveBy(x: 18, y: 44, duration: 2.3),
                    SKAction.scale(to: 1.9, duration: 2.3),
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
        let roadUnder = makeSprite(named: "path_cobble_tile", targetWidth: 220)
        roadUnder.position = CGPoint(x: 0, y: -24)
        root.addChild(roadUnder)

        let shadow = makeSoftShadow(width: 184, height: 84, alpha: 0.24)
        shadow.position = CGPoint(x: 2, y: -28)
        root.addChild(shadow)

        let truckAndBoard = makeSprite(named: "landmark_order_truck", targetWidth: 212)
        truckAndBoard.anchorPoint = CGPoint(x: 0.5, y: 0.25)
        truckAndBoard.position = CGPoint(x: 0, y: -20)
        root.addChild(truckAndBoard)

        return root
    }

    static func makeStorageBarnNode() -> SKNode {
        let root = SKNode()
        let shadow = makeSoftShadow(width: 196, height: 92, alpha: 0.26)
        shadow.position = CGPoint(x: 4, y: -26)
        root.addChild(shadow)

        let barn = makeSprite(named: "landmark_storage_barn", targetWidth: 210)
        barn.anchorPoint = CGPoint(x: 0.5, y: 0.22)
        barn.position = CGPoint(x: 0, y: -18)
        root.addChild(barn)

        return root
    }

    static func makeMarketStallNode() -> SKNode {
        let root = SKNode()
        let shadow = makeSoftShadow(width: 168, height: 78, alpha: 0.26)
        shadow.position = CGPoint(x: 2, y: -20)
        root.addChild(shadow)

        let stall = makeSprite(named: "landmark_market_stall", targetWidth: 182)
        stall.anchorPoint = CGPoint(x: 0.5, y: 0.22)
        stall.position = CGPoint(x: 0, y: -14)
        root.addChild(stall)

        return root
    }

    static func makePondNode() -> SKNode {
        let root = SKNode()
        let pond = makeSprite(named: "prop_pond", targetWidth: 224)
        root.addChild(pond)

        // Subtle sunlit water shimmer sparkles
        for (idx, pt) in [CGPoint(x: -26, y: 6), CGPoint(x: 28, y: -10)].enumerated() {
            let glint = makeSprite(named: "fx_sparkle", targetWidth: 14)
            glint.position = pt
            glint.alpha = 0.25
            let shimmer = SKAction.repeatForever(
                SKAction.sequence([
                    SKAction.wait(forDuration: Double(idx) * 0.9),
                    SKAction.group([SKAction.fadeAlpha(to: 0.85, duration: 0.65), SKAction.scale(to: 1.15, duration: 0.65)]),
                    SKAction.group([SKAction.fadeAlpha(to: 0.15, duration: 0.85), SKAction.scale(to: 0.75, duration: 0.85)]),
                    SKAction.wait(forDuration: 1.1)
                ])
            )
            glint.run(shimmer)
            root.addChild(glint)
        }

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

        if name.contains("tree") || name.contains("bush") {
            let phaseDelay = Double((Int(targetWidth) % 7)) * 0.2
            let sway = SKAction.repeatForever(
                SKAction.sequence([
                    SKAction.rotate(toAngle: 0.018, duration: 1.85),
                    SKAction.rotate(toAngle: -0.018, duration: 1.85)
                ])
            )
            sprite.run(SKAction.sequence([SKAction.wait(forDuration: phaseDelay), sway]))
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

        let hop = SKAction.repeatForever(
            SKAction.sequence([
                SKAction.moveBy(x: 0, y: 4.5, duration: 0.32),
                SKAction.moveBy(x: 0, y: -4.5, duration: 0.32),
                SKAction.wait(forDuration: 0.35)
            ])
        )
        sprite.run(hop)

        if patrolOffset != .zero {
            let facingOut: CGFloat = patrolOffset.x < 0 ? 1.0 : -1.0
            let facingBack: CGFloat = -facingOut

            let stroll = SKAction.repeatForever(
                SKAction.sequence([
                    SKAction.moveBy(x: patrolOffset.x, y: patrolOffset.y, duration: 3.4),
                    SKAction.wait(forDuration: 1.8),
                    SKAction.moveBy(x: -patrolOffset.x, y: -patrolOffset.y, duration: 3.4),
                    SKAction.wait(forDuration: 2.0)
                ])
            )
            let flipSync = SKAction.repeatForever(
                SKAction.sequence([
                    SKAction.scaleX(to: facingOut, duration: 0.05),
                    SKAction.wait(forDuration: 5.15),
                    SKAction.scaleX(to: facingBack, duration: 0.05),
                    SKAction.wait(forDuration: 5.35)
                ])
            )
            root.run(stroll)
            sprite.run(flipSync)
        }

        return root
    }

    /// Illustrated wooden signpost with painted padlock icon (ZERO emoji, ZERO SKShapeNode box).
    static func makeLockedZoneSign(zone: LandZoneDefinition, language: AppLanguage) -> SKNode {
        let root = SKNode()

        let board = makeSprite(named: "prop_locked_sign", targetWidth: 158)
        root.addChild(board)

        let lockIcon = makeSprite(named: "ui_lock", targetWidth: 20)
        lockIcon.position = CGPoint(x: -54, y: 12)
        root.addChild(lockIcon)

        let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        label.fontSize = 11
        label.fontColor = SKColor(happyFarmHex: "#5C3D2E")
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .left
        label.position = CGPoint(x: -38, y: 12)
        label.text = "Lv \(zone.unlockLevel) • \(zone.name.text(for: language))"
        root.addChild(label)

        return root
    }

    static func makeGoldenHourOverlay(size: CGSize) -> SKNode {
        let overlay = SKNode()
        overlay.zPosition = 90_000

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

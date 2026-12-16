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

    /// Soft feathered radial contact shadow texture grounded beneath entities, buildings, and trees.
    static func makeContactShadow(width: CGFloat, height: CGFloat, alpha: CGFloat = 0.42) -> SKSpriteNode {
        if let tex = FarmArtCatalog.texture(named: "fx_contact_shadow") {
            let shadow = SKSpriteNode(texture: tex, size: CGSize(width: width, height: height))
            shadow.alpha = alpha
            return shadow
        }
        let fallback = SKSpriteNode(color: SKColor(happyFarmHex: "#3A4E1F", alpha: alpha * 0.5), size: CGSize(width: width, height: height))
        return fallback
    }

    static func makeSoftShadow(width: CGFloat, height: CGFloat, alpha: CGFloat = 0.32) -> SKSpriteNode {
        makeContactShadow(width: width, height: height, alpha: alpha)
    }

    /// Hand-painted sandstone & cobblestone isometric footpath tile.
    static func makeSunlitPathTile(projection: IsometricProjection) -> SKNode {
        makeSprite(named: "path_cobble_tile", targetWidth: projection.tileWidth * 1.12)
    }

    static func makeFarmhouseNode() -> SKNode {
        let root = SKNode()
        let shadow = makeContactShadow(width: 248, height: 118, alpha: 0.44)
        shadow.position = CGPoint(x: 4, y: -48)
        root.addChild(shadow)

        let house = makeSprite(named: "landmark_farmhouse", targetWidth: 268)
        house.anchorPoint = CGPoint(x: 0.5, y: 0.26)
        house.position = CGPoint(x: 0, y: -36)
        root.addChild(house)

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

        let shadow = makeContactShadow(width: 196, height: 90, alpha: 0.38)
        shadow.position = CGPoint(x: 2, y: -26)
        root.addChild(shadow)

        let truckAndBoard = makeSprite(named: "landmark_order_truck", targetWidth: 212)
        truckAndBoard.anchorPoint = CGPoint(x: 0.5, y: 0.25)
        truckAndBoard.position = CGPoint(x: 0, y: -20)
        root.addChild(truckAndBoard)

        return root
    }

    static func makeStorageBarnNode() -> SKNode {
        let root = SKNode()
        let shadow = makeContactShadow(width: 212, height: 98, alpha: 0.42)
        shadow.position = CGPoint(x: 4, y: -24)
        root.addChild(shadow)

        let barn = makeSprite(named: "landmark_storage_barn", targetWidth: 210)
        barn.anchorPoint = CGPoint(x: 0.5, y: 0.22)
        barn.position = CGPoint(x: 0, y: -18)
        root.addChild(barn)

        return root
    }

    static func makeMarketStallNode() -> SKNode {
        let root = SKNode()
        let shadow = makeContactShadow(width: 182, height: 84, alpha: 0.40)
        shadow.position = CGPoint(x: 2, y: -18)
        root.addChild(shadow)

        let stall = makeSprite(named: "landmark_market_stall", targetWidth: 182)
        stall.anchorPoint = CGPoint(x: 0.5, y: 0.22)
        stall.position = CGPoint(x: 0, y: -14)
        root.addChild(stall)

        return root
    }

    /// Animated lily-pad pond with multi-frame water surface ripples and warm sunlit glints.
    static func makePondNode() -> SKNode {
        let root = SKNode()
        let frames = FarmArtCatalog.pondAnimationFrames()
        let pond: SKSpriteNode
        if let first = frames.first {
            let aspect = first.size().width > 0 ? first.size().height / first.size().width : 0.7
            pond = SKSpriteNode(texture: first, size: CGSize(width: 224, height: 224 * aspect))
            if frames.count > 1 {
                let ripple = SKAction.animate(with: frames, timePerFrame: 0.52, resize: false, restore: false)
                pond.run(SKAction.repeatForever(ripple))
            }
        } else {
            pond = makeSprite(named: "prop_pond", targetWidth: 224)
        }
        root.addChild(pond)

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

    static func makePropSprite(named name: String, targetWidth: CGFloat, anchorY: CGFloat = 0.20) -> SKNode {
        let root = SKNode()
        let shadow = makeContactShadow(width: targetWidth * 0.78, height: targetWidth * 0.36, alpha: 0.38)
        shadow.position = CGPoint(x: 2, y: -4)
        root.addChild(shadow)

        let sprite = makeSprite(named: name, targetWidth: targetWidth)
        sprite.anchorPoint = CGPoint(x: 0.5, y: anchorY)
        root.addChild(sprite)

        // Natural gentle breeze animation for trees, bushes, wildflowers, and grass tufts
        if name.contains("tree") || name.contains("bush") || name.contains("flower") || name.contains("grass") {
            let phaseDelay = Double((Int(targetWidth) % 7)) * 0.24
            let angle: CGFloat = name.contains("tree") ? 0.016 : 0.028
            let dur: TimeInterval = name.contains("tree") ? 2.1 : 1.5
            let swingA = SKAction.rotate(toAngle: angle, duration: dur)
            swingA.timingMode = .easeInEaseOut
            let swingB = SKAction.rotate(toAngle: -angle, duration: dur)
            swingB.timingMode = .easeInEaseOut
            sprite.run(SKAction.sequence([SKAction.wait(forDuration: phaseDelay), SKAction.repeatForever(SKAction.sequence([swingA, swingB]))]))
        }

        return root
    }

    static func makeAmbientGrassTuft(phaseOffset: TimeInterval) -> SKNode {
        let tuft = makeSprite(named: "prop_grass_tuft", targetWidth: 38)
        tuft.anchorPoint = CGPoint(x: 0.5, y: 0.14)
        let left = SKAction.rotate(toAngle: 0.045, duration: 1.45)
        left.timingMode = .easeInEaseOut
        let right = SKAction.rotate(toAngle: -0.045, duration: 1.45)
        right.timingMode = .easeInEaseOut
        tuft.run(SKAction.sequence([SKAction.wait(forDuration: phaseOffset), SKAction.repeatForever(SKAction.sequence([left, right]))]))
        return tuft
    }

    static func makeDriftingCloud(startX: CGFloat, y: CGFloat, spanWidth: CGFloat, duration: TimeInterval) -> SKNode {
        let cloud = makeSprite(named: "fx_cloud_soft", targetWidth: 360)
        cloud.alpha = 0.28
        cloud.position = CGPoint(x: startX, y: y)
        let drift = SKAction.repeatForever(
            SKAction.sequence([
                SKAction.moveTo(x: startX + spanWidth, duration: duration),
                SKAction.moveTo(x: startX - spanWidth * 0.4, duration: 0)
            ])
        )
        cloud.run(drift)
        return cloud
    }

    static func makeChibiCompanionNode(
        spriteName: String,
        targetWidth: CGFloat,
        patrolOffset: CGPoint
    ) -> SKNode {
        let root = SKNode()

        let shadow = makeContactShadow(width: targetWidth * 0.68, height: targetWidth * 0.30, alpha: 0.40)
        shadow.position = CGPoint(x: 0, y: -2)
        root.addChild(shadow)

        let sprite = makeSprite(named: spriteName, targetWidth: targetWidth)
        sprite.anchorPoint = CGPoint(x: 0.5, y: 0.12)
        root.addChild(sprite)

        // Gentle breathing + soft footsteps cadence synced with stroll intervals
        if patrolOffset != .zero {
            let walkDur: TimeInterval = 3.6
            let pauseDur: TimeInterval = 2.4
            let facingOut: CGFloat = patrolOffset.x < 0 ? 1.0 : -1.0
            let facingBack: CGFloat = -facingOut

            let stepBounce = SKAction.sequence([
                SKAction.moveBy(x: 0, y: 3.5, duration: 0.22),
                SKAction.moveBy(x: 0, y: -3.5, duration: 0.22)
            ])
            let walkCycles = SKAction.repeat(stepBounce, count: 8)
            let idleBreathe = SKAction.sequence([
                SKAction.scaleY(to: 1.03, duration: 0.6),
                SKAction.scaleY(to: 0.99, duration: 0.6),
                SKAction.scaleY(to: 1.03, duration: 0.6),
                SKAction.scaleY(to: 1.0, duration: 0.6)
            ])
            sprite.run(SKAction.repeatForever(SKAction.sequence([walkCycles, idleBreathe])))

            let outMove = SKAction.moveBy(x: patrolOffset.x, y: patrolOffset.y, duration: walkDur)
            outMove.timingMode = .easeInEaseOut
            let backMove = SKAction.moveBy(x: -patrolOffset.x, y: -patrolOffset.y, duration: walkDur)
            backMove.timingMode = .easeInEaseOut

            let stroll = SKAction.repeatForever(
                SKAction.sequence([
                    outMove,
                    SKAction.wait(forDuration: pauseDur),
                    backMove,
                    SKAction.wait(forDuration: pauseDur)
                ])
            )
            let flipSync = SKAction.repeatForever(
                SKAction.sequence([
                    SKAction.scaleX(to: facingOut, duration: 0.08),
                    SKAction.wait(forDuration: walkDur + pauseDur - 0.08),
                    SKAction.scaleX(to: facingBack, duration: 0.08),
                    SKAction.wait(forDuration: walkDur + pauseDur - 0.08)
                ])
            )
            root.run(stroll)
            sprite.run(flipSync)
        }

        return root
    }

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

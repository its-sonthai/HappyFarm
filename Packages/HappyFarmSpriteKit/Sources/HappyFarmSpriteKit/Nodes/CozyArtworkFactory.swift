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

    static func makeGrassTile(
        coord: GridCoord,
        isUnlocked: Bool,
        projection: IsometricProjection
    ) -> SKNode {
        let container = SKNode()
        let isAlt = (coord.x + coord.y).isMultiple(of: 2)
        let fillHex: String
        let strokeHex: String

        if isUnlocked {
            fillHex = isAlt ? "#8CC058" : "#82B74F"
            strokeHex = "#75A844"
        } else {
            fillHex = isAlt ? "#729F4C" : "#6A9645"
            strokeHex = "#5E883C"
        }

        let diamond = SKShapeNode(path: makeDiamondPath(projection: projection))
        diamond.fillColor = SKColor(happyFarmHex: fillHex)
        diamond.strokeColor = SKColor(happyFarmHex: strokeHex)
        diamond.lineWidth = 1.0
        container.addChild(diamond)

        // Subtle deterministic wildflowers on unlocked outer meadow tiles
        let hash = (coord.x * 31 + coord.y * 17) & 0xFF
        if isUnlocked && hash % 11 == 0 {
            let flower = SKShapeNode(circleOfRadius: 2.6)
            flower.fillColor = hash % 2 == 0 ? SKColor(happyFarmHex: "#FFF8E7") : SKColor(happyFarmHex: "#FDE26C")
            flower.strokeColor = SKColor(happyFarmHex: "#4E342E", alpha: 0.4)
            flower.lineWidth = 0.8
            flower.position = CGPoint(x: CGFloat((hash % 17) - 8), y: CGFloat((hash % 9) - 4))
            container.addChild(flower)
        }

        return container
    }

    static func makeFarmhouseNode() -> SKNode {
        let root = SKNode()

        // Soft ground shadow
        let shadow = SKShapeNode(ellipseOf: CGSize(width: 144, height: 68))
        shadow.fillColor = SKColor(happyFarmHex: "#3C5725", alpha: 0.28)
        shadow.strokeColor = .clear
        shadow.position = CGPoint(x: 0, y: -12)
        root.addChild(shadow)

        // Warm cream cottage body
        let wallRect = CGRect(x: -54, y: -6, width: 108, height: 66)
        let walls = SKShapeNode(rect: wallRect, cornerRadius: 10)
        walls.fillColor = SKColor(happyFarmHex: "#FFF5DF")
        walls.strokeColor = SKColor(happyFarmHex: "#4E342E")
        walls.lineWidth = 3.0
        root.addChild(walls)

        // Wooden porch door
        let door = SKShapeNode(rect: CGRect(x: -14, y: -6, width: 28, height: 38), cornerRadius: 8)
        door.fillColor = SKColor(happyFarmHex: "#A86C42")
        door.strokeColor = SKColor(happyFarmHex: "#4E342E")
        door.lineWidth = 2.5
        root.addChild(door)

        // Warm glowing windows
        for wx in [-36.0, 22.0] {
            let win = SKShapeNode(rect: CGRect(x: wx, y: 18, width: 16, height: 18), cornerRadius: 4)
            win.fillColor = SKColor(happyFarmHex: "#FFD972")
            win.strokeColor = SKColor(happyFarmHex: "#4E342E")
            win.lineWidth = 2.0
            root.addChild(win)
        }

        // Chimney
        let chimney = SKShapeNode(rect: CGRect(x: 24, y: 62, width: 16, height: 28), cornerRadius: 3)
        chimney.fillColor = SKColor(happyFarmHex: "#C76B4B")
        chimney.strokeColor = SKColor(happyFarmHex: "#4E342E")
        chimney.lineWidth = 2.5
        root.addChild(chimney)

        // Pitched terracotta roof
        let roofPath = CGMutablePath()
        roofPath.move(to: CGPoint(x: -68, y: 50))
        roofPath.addLine(to: CGPoint(x: 0, y: 104))
        roofPath.addLine(to: CGPoint(x: 68, y: 50))
        roofPath.closeSubpath()

        let roof = SKShapeNode(path: roofPath)
        roof.fillColor = SKColor(happyFarmHex: "#E06D4B")
        roof.strokeColor = SKColor(happyFarmHex: "#4E342E")
        roof.lineWidth = 3.2
        roof.lineJoin = .round
        root.addChild(roof)

        // Cozy gable accent window
        let attic = SKShapeNode(circleOfRadius: 8)
        attic.fillColor = SKColor(happyFarmHex: "#FFE699")
        attic.strokeColor = SKColor(happyFarmHex: "#4E342E")
        attic.lineWidth = 2.0
        attic.position = CGPoint(x: 0, y: 70)
        root.addChild(attic)

        // Gentle zero-allocation chimney smoke puff animation
        let puff = SKShapeNode(circleOfRadius: 5)
        puff.fillColor = SKColor(happyFarmHex: "#FFFDF7", alpha: 0.78)
        puff.strokeColor = .clear
        puff.position = CGPoint(x: 32, y: 94)
        puff.alpha = 0
        root.addChild(puff)

        let puffCycle = SKAction.repeatForever(
            SKAction.sequence([
                SKAction.group([
                    SKAction.move(to: CGPoint(x: 32, y: 94), duration: 0),
                    SKAction.scale(to: 0.7, duration: 0),
                    SKAction.fadeAlpha(to: 0.78, duration: 0.2)
                ]),
                SKAction.group([
                    SKAction.moveBy(x: 10, y: 34, duration: 2.0),
                    SKAction.scale(to: 2.1, duration: 2.0),
                    SKAction.fadeOut(withDuration: 2.0)
                ]),
                SKAction.wait(forDuration: 0.9)
            ])
        )
        puff.run(puffCycle)

        return root
    }

    static func makeOrderBoardNode() -> SKNode {
        let root = SKNode()

        // Warm dirt road pad
        let road = SKShapeNode(ellipseOf: CGSize(width: 104, height: 50))
        road.fillColor = SKColor(happyFarmHex: "#D4A373")
        road.strokeColor = SKColor(happyFarmHex: "#B58454")
        road.lineWidth = 2.0
        road.position = CGPoint(x: 0, y: -8)
        root.addChild(road)

        // Wooden posts
        for px in [-20.0, 14.0] {
            let post = SKShapeNode(rect: CGRect(x: px, y: -6, width: 6, height: 28), cornerRadius: 2)
            post.fillColor = SKColor(happyFarmHex: "#8B5E3C")
            post.strokeColor = SKColor(happyFarmHex: "#4E342E")
            post.lineWidth = 2.0
            root.addChild(post)
        }

        // Notice board frame
        let board = SKShapeNode(rect: CGRect(x: -28, y: 14, width: 56, height: 34), cornerRadius: 6)
        board.fillColor = SKColor(happyFarmHex: "#C68B59")
        board.strokeColor = SKColor(happyFarmHex: "#4E342E")
        board.lineWidth = 2.5
        root.addChild(board)

        // Pinned order notes
        for (idx, nx) in [-19.0, -3.0, 11.0].enumerated() {
            let note = SKShapeNode(rect: CGRect(x: nx, y: 22 + (idx == 1 ? 4 : 0), width: 11, height: 14), cornerRadius: 2)
            note.fillColor = SKColor(happyFarmHex: "#FFF8E7")
            note.strokeColor = SKColor(happyFarmHex: "#4E342E", alpha: 0.6)
            note.lineWidth = 1.0
            root.addChild(note)
        }

        return root
    }

    static func makeFarmPupNode() -> SKNode {
        let root = SKNode()

        let shadow = SKShapeNode(ellipseOf: CGSize(width: 24, height: 10))
        shadow.fillColor = SKColor(happyFarmHex: "#3C5725", alpha: 0.28)
        shadow.strokeColor = .clear
        shadow.position = CGPoint(x: 0, y: -4)
        root.addChild(shadow)

        let body = SKShapeNode(rect: CGRect(x: -10, y: -2, width: 20, height: 13), cornerRadius: 6)
        body.fillColor = SKColor(happyFarmHex: "#E39B5B")
        body.strokeColor = SKColor(happyFarmHex: "#4E342E")
        body.lineWidth = 2.0
        root.addChild(body)

        let head = SKShapeNode(circleOfRadius: 8)
        head.fillColor = SKColor(happyFarmHex: "#E8A86B")
        head.strokeColor = SKColor(happyFarmHex: "#4E342E")
        head.lineWidth = 2.0
        head.position = CGPoint(x: -7, y: 11)
        root.addChild(head)

        // Happy idle bob
        let bob = SKAction.repeatForever(
            SKAction.sequence([
                SKAction.moveBy(x: 0, y: 3, duration: 0.55),
                SKAction.moveBy(x: 0, y: -3, duration: 0.55),
                SKAction.wait(forDuration: 1.4)
            ])
        )
        body.run(bob)
        head.run(bob)

        return root
    }

    static func makeLockedZoneSign(zone: LandZoneDefinition, language: AppLanguage) -> SKNode {
        let root = SKNode()
        let pill = SKShapeNode(rectOf: CGSize(width: 116, height: 30), cornerRadius: 12)
        pill.fillColor = SKColor(happyFarmHex: "#FFF8E7", alpha: 0.90)
        pill.strokeColor = SKColor(happyFarmHex: "#4E342E", alpha: 0.7)
        pill.lineWidth = 2.0
        root.addChild(pill)

        let label = SKLabelNode(fontNamed: "AvenirNext-Bold")
        label.fontSize = 11
        label.fontColor = SKColor(happyFarmHex: "#4E342E")
        label.verticalAlignmentMode = .center
        label.text = "Lv \(zone.unlockLevel) • \(zone.name.text(for: language))"
        root.addChild(label)

        return root
    }
}

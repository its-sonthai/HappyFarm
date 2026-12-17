import CoreGraphics
import Foundation
import SpriteKit

/// Manages living ambient wildlife across the farming village:
/// - Fluttering multi-frame golden & sky-blue butterflies hovering near flowers & crops
/// - Soaring multi-frame village songbirds gliding over the canopy with soft ground shadows
/// - Twinkling golden fireflies drifting near the pond & trees during Golden Hour and Twilight
@MainActor
public final class AmbientWildlifeController {
    private struct ButterflyActor {
        let node: SKSpriteNode
        let home: CGPoint
        let radiusX: CGFloat
        let radiusY: CGFloat
        let speed: CGFloat
        var phase: CGFloat
    }

    private struct SongbirdActor {
        let root: SKNode
        let birdSprite: SKSpriteNode
        let shadowSprite: SKSpriteNode
        let startPoint: CGPoint
        let endPoint: CGPoint
        let flightDuration: TimeInterval
        let cooldownDuration: TimeInterval
        var timer: TimeInterval
    }

    private struct FireflyActor {
        let node: SKSpriteNode
        let home: CGPoint
        let driftX: CGFloat
        let driftY: CGFloat
        var phase: CGFloat
        let pulseSpeed: CGFloat
    }

    private var butterflies: [ButterflyActor] = []
    private var songbirds: [SongbirdActor] = []
    private var fireflies: [FireflyActor] = []

    public var butterflyCount: Int { butterflies.count }
    public var songbirdCount: Int { songbirds.count }
    public var fireflyCount: Int { fireflies.count }

    public var activeButterfliesVisible: Int {
        butterflies.filter { !$0.node.isHidden && $0.node.alpha > 0.05 }.count
    }

    public var activeFirefliesVisible: Int {
        fireflies.filter { !$0.node.isHidden && $0.node.alpha > 0.05 }.count
    }

    public init() {}

    public func populate(in foregroundLayer: SKNode, centerWorld: CGPoint) {
        clear()

        // 1. 4 Multi-Frame Butterflies fluttering around garden beds & flower patches
        let butterflySpecs: [(String, CGPoint, CGFloat, CGFloat, CGFloat, CGFloat)] = [
            ("gold", CGPoint(x: centerWorld.x - 95, y: centerWorld.y + 42), 54, 28, 0.72, 0.0),
            ("sky",  CGPoint(x: centerWorld.x + 110, y: centerWorld.y + 18), 62, 32, 0.64, 1.8),
            ("gold", CGPoint(x: centerWorld.x + 30, y: centerWorld.y - 78), 48, 26, 0.80, 3.4),
            ("sky",  CGPoint(x: centerWorld.x - 155, y: centerWorld.y - 36), 58, 30, 0.68, 4.9)
        ]

        for (variant, home, rx, ry, spd, phase) in butterflySpecs {
            let frames = FarmArtCatalog.butterflyAnimationFrames(variant: variant)
            let sprite: SKSpriteNode
            if let first = frames.first {
                sprite = SKSpriteNode(texture: first, size: CGSize(width: 24, height: 24))
                if frames.count > 1 {
                    let flap = SKAction.animate(with: frames, timePerFrame: 0.09, resize: false, restore: false)
                    sprite.run(SKAction.repeatForever(flap), withKey: "wingFlap")
                }
            } else {
                sprite = CozyArtworkFactory.makeSprite(named: "fx_sparkle", targetWidth: 16)
            }
            sprite.position = home
            sprite.zPosition = 400
            foregroundLayer.addChild(sprite)
            butterflies.append(ButterflyActor(node: sprite, home: home, radiusX: rx, radiusY: ry, speed: spd, phase: phase))
        }

        // 2. 2 Multi-Frame Songbirds soaring smoothly across the village canopy
        let birdFrames = FarmArtCatalog.songbirdAnimationFrames()
        let birdSpecs: [(CGPoint, CGPoint, TimeInterval, TimeInterval, TimeInterval)] = [
            (
                CGPoint(x: centerWorld.x - 620, y: centerWorld.y - 160),
                CGPoint(x: centerWorld.x + 620, y: centerWorld.y + 240),
                11.5,
                8.0,
                1.5
            ),
            (
                CGPoint(x: centerWorld.x + 580, y: centerWorld.y - 220),
                CGPoint(x: centerWorld.x - 580, y: centerWorld.y + 180),
                13.0,
                11.0,
                7.0
            )
        ]

        for (start, end, dur, cooldown, initialTimer) in birdSpecs {
            let root = SKNode()
            root.zPosition = 550

            let shadow = CozyArtworkFactory.makeContactShadow(width: 26, height: 11, alpha: 0.22)
            shadow.position = CGPoint(x: 6, y: -56)
            root.addChild(shadow)

            let sprite: SKSpriteNode
            if let first = birdFrames.first {
                sprite = SKSpriteNode(texture: first, size: CGSize(width: 44, height: 44))
                if birdFrames.count > 1 {
                    let stroke = SKAction.animate(with: birdFrames, timePerFrame: 0.13, resize: false, restore: false)
                    sprite.run(SKAction.repeatForever(stroke), withKey: "birdFlap")
                }
            } else {
                sprite = CozyArtworkFactory.makeSprite(named: "fx_sparkle", targetWidth: 24)
            }
            // Flip horizontally if flying right-to-left
            if end.x < start.x {
                sprite.xScale = -1.0
            }
            root.addChild(sprite)
            root.position = start
            foregroundLayer.addChild(root)

            songbirds.append(
                SongbirdActor(
                    root: root,
                    birdSprite: sprite,
                    shadowSprite: shadow,
                    startPoint: start,
                    endPoint: end,
                    flightDuration: dur,
                    cooldownDuration: cooldown,
                    timer: initialTimer
                )
            )
        }

        // 3. 8 Softly Pulsing Golden Fireflies for Golden Hour & Twilight
        let fireflyOffsets: [CGPoint] = [
            CGPoint(x: -180, y: 120), CGPoint(x: 210, y: 85),
            CGPoint(x: 165, y: -90),  CGPoint(x: -135, y: -115),
            CGPoint(x: 45, y: 140),   CGPoint(x: -60, y: -35),
            CGPoint(x: 260, y: -25),  CGPoint(x: -245, y: 18)
        ]
        for (idx, offset) in fireflyOffsets.enumerated() {
            let glow = CozyArtworkFactory.makeSprite(named: "fx_firefly_glow", targetWidth: 22)
            glow.blendMode = .add
            glow.alpha = 0
            glow.isHidden = true
            glow.zPosition = 450
            let home = CGPoint(x: centerWorld.x + offset.x, y: centerWorld.y + offset.y)
            glow.position = home
            foregroundLayer.addChild(glow)

            fireflies.append(
                FireflyActor(
                    node: glow,
                    home: home,
                    driftX: 26 + CGFloat(idx % 3) * 10,
                    driftY: 18 + CGFloat(idx % 2) * 12,
                    phase: CGFloat(idx) * 0.9,
                    pulseSpeed: 1.9 + CGFloat(idx % 4) * 0.35
                )
            )
        }
    }

    public func clear() {
        for b in butterflies { b.node.removeFromParent() }
        butterflies.removeAll()
        for bird in songbirds { bird.root.removeFromParent() }
        songbirds.removeAll()
        for ff in fireflies { ff.node.removeFromParent() }
        fireflies.removeAll()
    }

    public func update(
        deltaTime dt: TimeInterval,
        timeOfDay: FarmTimeOfDay,
        weather: FarmWeather,
        fireflyVisibility: CGFloat
    ) {
        guard dt > 0 else { return }
        let cdt = CGFloat(dt)

        // 1. Update Butterflies (active during daylight & sunset in fair weather; hidden at night/rain/storm/snow)
        let butterflyTargetAlpha: CGFloat = (timeOfDay == .night || weather.hasRain || weather == .snowy) ? 0.0 : 0.95
        let alphaStep = min(1.0, cdt * 2.5)
        for idx in butterflies.indices {
            let actor = butterflies[idx]
            let nextPhase = actor.phase + actor.speed * cdt
            butterflies[idx].phase = nextPhase

            actor.node.alpha += (butterflyTargetAlpha - actor.node.alpha) * alphaStep
            if actor.node.alpha < 0.02 && butterflyTargetAlpha == 0 {
                actor.node.isHidden = true
                continue
            }
            actor.node.isHidden = false

            let oldX = actor.node.position.x
            // Organic Lissajous figure-8 meadow flight + gentle bob
            let x = actor.home.x + sin(nextPhase) * actor.radiusX
            let y = actor.home.y + sin(nextPhase * 2.0) * actor.radiusY + cos(nextPhase * 3.2) * 6.0
            actor.node.position = CGPoint(x: x, y: y)
            let dx = x - oldX
            if abs(dx) > 0.05 {
                actor.node.zRotation = max(-0.32, min(0.32, dx * 0.14))
            }
        }

        // 2. Update Soaring Songbirds (quiet in rain, storm, snow, or deep night)
        let birdAllowed = (timeOfDay != .night && !weather.hasRain && weather != .snowy)
        for idx in songbirds.indices {
            let cycle = songbirds[idx].flightDuration + songbirds[idx].cooldownDuration
            songbirds[idx].timer = (songbirds[idx].timer + dt).truncatingRemainder(dividingBy: cycle)
            let t = songbirds[idx].timer

            if t <= songbirds[idx].flightDuration && birdAllowed {
                let progress = CGFloat(t / songbirds[idx].flightDuration)
                let start = songbirds[idx].startPoint
                let end = songbirds[idx].endPoint
                let x = start.x + (end.x - start.x) * progress
                let y = start.y + (end.y - start.y) * progress + sin(progress * .pi * 3.0) * 18.0
                songbirds[idx].root.isHidden = false
                songbirds[idx].root.position = CGPoint(x: x, y: y)

                // Soft fade in/out near edges of flight path
                let edgeFade = min(1.0, min(progress * 8.0, (1.0 - progress) * 8.0))
                songbirds[idx].root.alpha = edgeFade
            } else {
                songbirds[idx].root.isHidden = true
            }
        }

        // 3. Update Twinkling Fireflies (glow warmly during Golden Hour & Twilight)
        for idx in fireflies.indices {
            fireflies[idx].phase += cdt * fireflies[idx].pulseSpeed
            let ph = fireflies[idx].phase
            if fireflyVisibility < 0.02 {
                fireflies[idx].node.alpha = 0
                fireflies[idx].node.isHidden = true
                continue
            }
            fireflies[idx].node.isHidden = false
            let glowPulse = 0.35 + 0.65 * (0.5 + 0.5 * sin(ph))
            fireflies[idx].node.alpha = fireflyVisibility * glowPulse
            fireflies[idx].node.setScale(0.72 + 0.36 * glowPulse)
            fireflies[idx].node.position = CGPoint(
                x: fireflies[idx].home.x + sin(ph * 0.45) * fireflies[idx].driftX,
                y: fireflies[idx].home.y + cos(ph * 0.62) * fireflies[idx].driftY
            )
        }
    }
}

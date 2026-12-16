import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit

/// Persistent animated Animal entity with an 8-state frame-based animation machine,
/// smooth velocity acceleration/deceleration, autonomous farm behavior, and peer separation.
@MainActor
public final class AnimalEntityNode: SKNode {
    public let animalInstanceId: UUID
    public let animalId: String
    public private(set) var animationState: AnimalAnimationState = .idle
    public private(set) var gameplayStatus: AnimalStatus = .hungry
    public private(set) var velocity: CGVector = .zero
    public private(set) var facingRight: Bool

    public let bodySprite: SKSpriteNode
    private let shadowSprite: SKSpriteNode

    private let naturallyFacesRight: Bool
    private let walkSpeed: CGFloat
    private let runSpeed: CGFloat
    private let personalRadius: CGFloat

    private var targetPoint: CGPoint?
    private var behaviorTimer: TimeInterval = 0
    private var rngState: UInt64
    private var currentXScaleSign: CGFloat = 1.0

    public var currentTexture: SKTexture? {
        bodySprite.texture
    }

    public init(animalInstanceId: UUID, animalId: String, initialPosition: CGPoint) {
        self.animalInstanceId = animalInstanceId
        self.animalId = animalId
        self.naturallyFacesRight = FarmArtCatalog.animalNaturallyFacesRight(animalId: animalId)
        self.facingRight = naturallyFacesRight

        let isSmallBird = (animalId == "chicken" || animalId == "duck")
        let spriteDim: CGFloat = isSmallBird ? 56 : 72
        self.walkSpeed = isSmallBird ? 28 : 22
        self.runSpeed = isSmallBird ? 56 : 44
        self.personalRadius = isSmallBird ? 26 : 36

        self.shadowSprite = CozyArtworkFactory.makeContactShadow(
            width: spriteDim * 0.64,
            height: spriteDim * 0.26,
            alpha: 0.42
        )
        self.shadowSprite.position = CGPoint(x: 0, y: -2)

        // Uniform 192x192 feet-pinned frame (feet at y=168/192 -> bottom anchor y=0.125)
        self.bodySprite = SKSpriteNode(texture: nil, size: CGSize(width: spriteDim, height: spriteDim))
        self.bodySprite.anchorPoint = CGPoint(x: 0.5, y: 0.125)
        self.bodySprite.position = .zero

        // Deterministic per-animal RNG seed
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in animalInstanceId.uuidString.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        self.rngState = hash == 0 ? 0x5EED : hash

        super.init()

        self.position = initialPosition
        addChild(shadowSprite)
        addChild(bodySprite)

        setAnimationState(.idle, force: true)
        behaviorTimer = nextRandom(min: 0.6, max: 2.2)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func syncGameplayStatus(_ status: AnimalStatus) {
        guard status != gameplayStatus else { return }
        gameplayStatus = status

        switch status {
        case .readyToCollect:
            targetPoint = nil
            setAnimationState(.producing)
            behaviorTimer = nextRandom(min: 2.0, max: 3.5)
        case .producing:
            setAnimationState(.interacting)
            behaviorTimer = 1.1
        case .hungry:
            setAnimationState(.idle)
            behaviorTimer = nextRandom(min: 0.8, max: 1.8)
        }
    }

    public func triggerInteraction() {
        targetPoint = nil
        setAnimationState(.interacting, force: true)
        behaviorTimer = 1.25
    }

    public func setAnimationState(_ next: AnimalAnimationState, force: Bool = false) {
        guard force || next != animationState else { return }
        animationState = next

        bodySprite.removeAction(forKey: "animalAnim")
        let frames = FarmArtCatalog.animalAnimationFrames(animalId: animalId, state: next)
        guard !frames.isEmpty else { return }

        bodySprite.texture = frames[0]
        if frames.count > 1 {
            let anim = SKAction.animate(
                with: frames,
                timePerFrame: next.timePerFrame,
                resize: false,
                restore: false
            )
            bodySprite.run(SKAction.repeatForever(anim), withKey: "animalAnim")
        }

        // Ground shadow subtly compresses during sleeping or lifts slightly during hops
        let targetShadowScale: CGFloat = next == .sleeping ? 1.12 : 1.0
        shadowSprite.setScale(targetShadowScale)
    }

    /// Frame-driven autonomous behavior, smooth acceleration/deceleration, natural turning, and peer separation.
    public func update(
        deltaTime dt: TimeInterval,
        bounds: CGRect,
        troughPoint: CGPoint,
        waterPoint: CGPoint,
        peers: [AnimalEntityNode]
    ) {
        let clampedDT = CGFloat(min(max(dt, 0.0), 0.05))
        guard clampedDT > 0 else { return }

        behaviorTimer -= TimeInterval(clampedDT)

        // 1. Decide next autonomous behavior when timer expires or destination reached
        if let dest = targetPoint {
            let dx = dest.x - position.x
            let dy = dest.y - position.y
            let dist = hypot(dx, dy)
            if dist < 6.0 {
                targetPoint = nil
                enterArrivalAction(at: dest, troughPoint: troughPoint, waterPoint: waterPoint)
            }
        } else if behaviorTimer <= 0 {
            chooseNextBehavior(bounds: bounds, troughPoint: troughPoint, waterPoint: waterPoint, peers: peers)
        }

        // 2. Compute desired velocity (smooth arrive + soft peer separation)
        var desiredVx: CGFloat = 0
        var desiredVy: CGFloat = 0

        if let dest = targetPoint, (animationState == .walking || animationState == .running) {
            let dx = dest.x - position.x
            let dy = dest.y - position.y
            let dist = max(0.001, hypot(dx, dy))
            let maxSpeed = animationState == .running ? runSpeed : walkSpeed
            // Smooth arrival deceleration inside final 18pt
            let speedFactor = min(1.0, dist / 18.0)
            desiredVx = (dx / dist) * maxSpeed * speedFactor
            desiredVy = (dy / dist) * maxSpeed * speedFactor
        }

        // Soft separation vector so animal bodies do not stack or overlap
        if animationState != .sleeping {
            var sepX: CGFloat = 0
            var sepY: CGFloat = 0
            for peer in peers where peer.animalInstanceId != animalInstanceId {
                let dx = position.x - peer.position.x
                let dy = position.y - peer.position.y
                let dist = hypot(dx, dy)
                let minDist = (personalRadius + peer.personalRadius) * 0.62
                if dist > 0.001 && dist < minDist {
                    let push = (minDist - dist) / minDist
                    sepX += (dx / dist) * push * 32.0
                    sepY += (dy / dist) * push * 22.0
                } else if dist <= 0.001 {
                    sepX += 14.0
                }
            }
            desiredVx += sepX
            desiredVy += sepY
        }

        // 3. Smooth acceleration / deceleration integration
        let responsiveness: CGFloat = (desiredVx == 0 && desiredVy == 0) ? 7.5 : 5.5
        let blend = min(1.0, responsiveness * clampedDT)
        velocity.dx += (desiredVx - velocity.dx) * blend
        velocity.dy += (desiredVy - velocity.dy) * blend

        if hypot(velocity.dx, velocity.dy) < 0.8 && targetPoint == nil {
            velocity = .zero
        }

        // 4. Move and gently clamp inside designated pen area
        var nextPos = CGPoint(
            x: position.x + velocity.dx * clampedDT,
            y: position.y + velocity.dy * clampedDT
        )
        nextPos.x = min(bounds.maxX, max(bounds.minX, nextPos.x))
        nextPos.y = min(bounds.maxY, max(bounds.minY, nextPos.y))
        position = nextPos

        // 5. Natural smooth directional turning
        if abs(velocity.dx) > 3.5 {
            facingRight = velocity.dx > 0
        }
        let targetScaleX: CGFloat = (facingRight == naturallyFacesRight) ? 1.0 : -1.0
        currentXScaleSign += (targetScaleX - currentXScaleSign) * min(1.0, 12.0 * clampedDT)
        let visualScaleX = abs(currentXScaleSign) < 0.25
            ? (targetScaleX > 0 ? 0.25 : -0.25)
            : currentXScaleSign
        bodySprite.xScale = visualScaleX

        // 6. Local Y-depth ordering within the pen (compact range 2..22 so world Y-sort never collides with neighbors)
        zPosition = max(2.0, min(22.0, (48.0 - position.y) * 0.22))
    }

    private func enterArrivalAction(at dest: CGPoint, troughPoint: CGPoint, waterPoint: CGPoint) {
        if hypot(dest.x - troughPoint.x, dest.y - troughPoint.y) < 16 {
            setAnimationState(.eating)
            behaviorTimer = nextRandom(min: 2.2, max: 3.6)
        } else if hypot(dest.x - waterPoint.x, dest.y - waterPoint.y) < 16 {
            setAnimationState(.drinking)
            behaviorTimer = nextRandom(min: 1.8, max: 2.8)
        } else {
            setAnimationState(.idle)
            behaviorTimer = nextRandom(min: 1.2, max: 2.6)
        }
    }

    private func chooseNextBehavior(
        bounds: CGRect,
        troughPoint: CGPoint,
        waterPoint: CGPoint,
        peers: [AnimalEntityNode]
    ) {
        let roll = nextUnitRandom()

        switch gameplayStatus {
        case .readyToCollect:
            if roll < 0.65 {
                setAnimationState(.producing)
                behaviorTimer = nextRandom(min: 2.0, max: 3.4)
            } else {
                targetPoint = randomPoint(in: bounds)
                setAnimationState(.walking)
                behaviorTimer = nextRandom(min: 2.0, max: 4.0)
            }

        case .hungry:
            if roll < 0.45 {
                targetPoint = CGPoint(
                    x: troughPoint.x + CGFloat(nextRandom(min: -12, max: 12)),
                    y: troughPoint.y + CGFloat(nextRandom(min: -6, max: 6))
                )
                setAnimationState(.walking)
                behaviorTimer = 4.0
            } else if roll < 0.72 {
                setAnimationState(.idle)
                behaviorTimer = nextRandom(min: 1.6, max: 3.0)
            } else if roll < 0.88 {
                targetPoint = randomPoint(in: bounds)
                setAnimationState(.walking)
                behaviorTimer = 3.5
            } else {
                setAnimationState(.sleeping)
                behaviorTimer = nextRandom(min: 3.0, max: 5.0)
            }

        case .producing:
            // Nearby peer social interaction
            if roll < 0.14, let buddy = peers.first(where: {
                $0.animalInstanceId != animalInstanceId && hypot($0.position.x - position.x, $0.position.y - position.y) < 52
            }) {
                facingRight = buddy.position.x >= position.x
                setAnimationState(.interacting)
                behaviorTimer = nextRandom(min: 1.4, max: 2.2)
            } else if roll < 0.44 {
                targetPoint = randomPoint(in: bounds)
                setAnimationState(.walking)
                behaviorTimer = 4.5
            } else if roll < 0.56 {
                targetPoint = randomPoint(in: bounds)
                setAnimationState(.running)
                behaviorTimer = 3.0
            } else if roll < 0.72 {
                targetPoint = CGPoint(
                    x: troughPoint.x + CGFloat(nextRandom(min: -10, max: 10)),
                    y: troughPoint.y + CGFloat(nextRandom(min: -5, max: 5))
                )
                setAnimationState(.walking)
                behaviorTimer = 4.5
            } else if roll < 0.83 {
                targetPoint = CGPoint(
                    x: waterPoint.x + CGFloat(nextRandom(min: -8, max: 8)),
                    y: waterPoint.y + CGFloat(nextRandom(min: -5, max: 5))
                )
                setAnimationState(.walking)
                behaviorTimer = 4.5
            } else if roll < 0.93 {
                setAnimationState(.eating)
                behaviorTimer = nextRandom(min: 2.0, max: 3.2)
            } else {
                setAnimationState(.sleeping)
                behaviorTimer = nextRandom(min: 2.8, max: 4.5)
            }
        }
    }

    private func randomPoint(in bounds: CGRect) -> CGPoint {
        CGPoint(
            x: bounds.minX + CGFloat(nextUnitRandom()) * bounds.width,
            y: bounds.minY + CGFloat(nextUnitRandom()) * bounds.height
        )
    }

    private func nextUnitRandom() -> Double {
        rngState = rngState &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        let shifted = (rngState >> 11) & 0x1F_FFFF_FFFF_FFFF
        return Double(shifted) / Double(0x1F_FFFF_FFFF_FFFF)
    }

    private func nextRandom(min low: Double, max high: Double) -> Double {
        low + nextUnitRandom() * (high - low)
    }
}

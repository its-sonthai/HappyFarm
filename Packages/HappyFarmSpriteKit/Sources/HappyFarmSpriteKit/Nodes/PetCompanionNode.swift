import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit

/// Autonomous Pet Companion entity powered by A* grid pathfinding, smooth follow steering,
/// keep-out personal spacing, direction hysteresis, and a 7-state animation machine.
@MainActor
public final class PetCompanionNode: SKNode {
    public let petId: String
    public private(set) var animationState: PetAnimationState = .idle
    public private(set) var velocity: CGVector = .zero
    public private(set) var facingRight: Bool = true
    public private(set) var activePathCoords: [GridCoord] = []
    public private(set) var pathfindingCallCount: Int = 0

    public let bodySprite: SKSpriteNode
    private let shadowSprite: SKSpriteNode

    private let walkSpeed: CGFloat
    private let runSpeed: CGFloat
    private let followStartDistance: CGFloat = 68.0
    private let stopDistance: CGFloat = 46.0
    private let keepOutDistance: CGFloat = 34.0
    private let sprintDistance: CGFloat = 158.0

    private var repathCooldown: TimeInterval = 0
    private var lastGoalTile: GridCoord?
    private var idleSeconds: TimeInterval = 0
    private var playTimeRemaining: TimeInterval = 0
    private var facingHoldTimer: TimeInterval = 0
    private var lastFarmerHeading: CGVector = CGVector(dx: 1, dy: 0)
    private var currentXScale: CGFloat = 1.0

    public var currentTexture: SKTexture? {
        bodySprite.texture
    }

    public init(petId: String, followSpeed: CGFloat = 152, initialPosition: CGPoint) {
        self.petId = petId
        self.walkSpeed = max(90, followSpeed * 0.72)
        self.runSpeed = max(145, followSpeed * 1.18)

        self.shadowSprite = CozyArtworkFactory.makeContactShadow(width: 42, height: 17, alpha: 0.38)
        self.shadowSprite.position = CGPoint(x: 0, y: -2)

        // Uniform 192x192 grounded canvas (paws pinned at y=168/192 -> anchor y=0.125 exact)
        self.bodySprite = SKSpriteNode(texture: nil, size: CGSize(width: 58, height: 58))
        self.bodySprite.anchorPoint = CGPoint(x: 0.5, y: 0.125)
        self.bodySprite.position = .zero

        super.init()

        self.position = initialPosition
        addChild(shadowSprite)
        addChild(bodySprite)
        setAnimationState(.idle, force: true)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func setAnimationState(_ next: PetAnimationState, force: Bool = false) {
        guard force || next != animationState else { return }
        animationState = next

        bodySprite.removeAction(forKey: "petAnim")
        let frames = FarmArtCatalog.petAnimationFrames(petId: petId, state: next)
        guard !frames.isEmpty else { return }

        bodySprite.texture = frames[0]
        if frames.count > 1 {
            let anim = SKAction.animate(
                with: frames,
                timePerFrame: next.timePerFrame,
                resize: false,
                restore: false
            )
            bodySprite.run(SKAction.repeatForever(anim), withKey: "petAnim")
        }
    }

    /// Plays an affectionate jump/wiggle reaction when petted or greeted by the player.
    public func triggerPlayfulReaction(duration: TimeInterval = 1.1) {
        playTimeRemaining = max(playTimeRemaining, duration)
        idleSeconds = 0
        setAnimationState(.playing, force: true)
    }

    /// Clears path cache so the pet immediately trots over when called.
    public func forceRepathNow() {
        repathCooldown = 0
        idleSeconds = 0
    }

    public func update(
        deltaTime dt: TimeInterval,
        farmerPosition: CGPoint,
        farmerVelocity: CGVector,
        projection: IsometricProjection,
        blockedTiles: Set<GridCoord>,
        gridBounds: GridSize,
        obstacleCenters: [(center: CGPoint, radius: CGFloat)]
    ) {
        let clampedDT = CGFloat(min(max(dt, 0.0), 0.05))
        guard clampedDT > 0 else { return }

        repathCooldown = max(0, repathCooldown - TimeInterval(clampedDT))
        facingHoldTimer = max(0, facingHoldTimer - TimeInterval(clampedDT))

        // Track Farmer's recent facing vector so pet naturally stations slightly behind/beside Farmer
        let fSpeed = hypot(farmerVelocity.dx, farmerVelocity.dy)
        if fSpeed > 10.0 {
            lastFarmerHeading = CGVector(dx: farmerVelocity.dx / fSpeed, dy: farmerVelocity.dy / fSpeed)
        }

        // 1. Playful interaction state takes priority briefly
        if playTimeRemaining > 0 {
            playTimeRemaining -= TimeInterval(clampedDT)
            velocity = .zero
            if playTimeRemaining <= 0 {
                setAnimationState(.idle)
            }
            updateSmoothFacing(dt: clampedDT)
            return
        }

        // Compute desired follow slot ~48pt behind-and-beside the Farmer (never overlapping!)
        let preferredSpot = CGPoint(
            x: farmerPosition.x - lastFarmerHeading.dx * 46.0 - lastFarmerHeading.dy * 16.0,
            y: farmerPosition.y - lastFarmerHeading.dy * 34.0 + lastFarmerHeading.dx * 10.0
        )

        let distToFarmer = hypot(farmerPosition.x - position.x, farmerPosition.y - position.y)
        let distToPreferred = hypot(preferredSpot.x - position.x, preferredSpot.y - position.y)

        // 2. If too close to Farmer, gently step back to keep personal spacing cleanly
        if distToFarmer < keepOutDistance {
            let nx = distToFarmer > 0.1 ? (position.x - farmerPosition.x) / distToFarmer : 1.0
            let ny = distToFarmer > 0.1 ? (position.y - farmerPosition.y) / distToFarmer : 0.0
            let pushSpeed: CGFloat = walkSpeed * 0.65
            velocity.dx += (nx * pushSpeed - velocity.dx) * min(1.0, 8.0 * clampedDT)
            velocity.dy += (ny * pushSpeed - velocity.dy) * min(1.0, 8.0 * clampedDT)
            position = CGPoint(x: position.x + velocity.dx * clampedDT, y: position.y + velocity.dy * clampedDT)
            activePathCoords.removeAll()
            idleSeconds = 0
            setAnimationState(.walking)
            updateFacingFromVelocity(clampedDT: clampedDT)
            return
        }

        // 3. Determine whether Pet should actively follow Farmer or rest peacefully nearby
        let isCurrentlyMoving = animationState == .following || animationState == .walking || animationState == .running
        let shouldFollow = isCurrentlyMoving ? (distToPreferred > stopDistance * 0.65 && distToFarmer > stopDistance) : (distToFarmer > followStartDistance)

        if !shouldFollow {
            activePathCoords.removeAll()
            let decel = min(1.0, 10.0 * clampedDT)
            velocity.dx *= (1.0 - decel)
            velocity.dy *= (1.0 - decel)
            if hypot(velocity.dx, velocity.dy) < 1.2 {
                velocity = .zero
            } else {
                position = CGPoint(x: position.x + velocity.dx * clampedDT, y: position.y + velocity.dy * clampedDT)
            }

            // Natural calm idle progression: idle -> sit -> cozy sleep!
            idleSeconds += TimeInterval(clampedDT)
            if idleSeconds > 11.0 {
                setAnimationState(.sleeping)
            } else if idleSeconds > 4.2 {
                setAnimationState(.sitting)
            } else {
                setAnimationState(.idle)
            }

            // Look politely toward Farmer when awake & settled
            if animationState != .sleeping && facingHoldTimer <= 0 && abs(farmerPosition.x - position.x) > 12 {
                let wantRight = farmerPosition.x >= position.x
                if wantRight != facingRight {
                    facingRight = wantRight
                    facingHoldTimer = 0.25
                }
            }
            updateSmoothFacing(dt: clampedDT)
            return
        }

        // 4. Active A* Grid Navigation & Smooth Following!
        idleSeconds = 0
        let startCoord = projection.worldToGrid(position)
        let goalCoord = projection.worldToGrid(preferredSpot)

        let needsRepath = activePathCoords.isEmpty
            || (repathCooldown <= 0 && lastGoalTile != goalCoord)
            || (repathCooldown <= 0 && distToFarmer > sprintDistance)

        if needsRepath {
            lastGoalTile = goalCoord
            repathCooldown = 0.34
            pathfindingCallCount += 1
            activePathCoords = GridPathfinder.findPath(
                from: startCoord,
                to: goalCoord,
                blocked: blockedTiles,
                bounds: gridBounds,
                allowDiagonals: true
            )
        }

        // Determine immediate steering waypoint
        var steerTarget = preferredSpot
        if let nextTile = activePathCoords.first {
            let tileWorld = projection.gridToWorld(nextTile)
            if hypot(tileWorld.x - position.x, tileWorld.y - position.y) < 18.0 {
                activePathCoords.removeFirst()
                if let followingTile = activePathCoords.first {
                    steerTarget = projection.gridToWorld(followingTile)
                }
            } else {
                steerTarget = tileWorld
            }
        }

        let dx = steerTarget.x - position.x
        let dy = steerTarget.y - position.y
        let segDist = hypot(dx, dy)

        let isFar = distToFarmer > sprintDistance || activePathCoords.count >= 4
        let desiredSpeed = isFar ? runSpeed : (distToFarmer > followStartDistance ? walkSpeed * 1.12 : walkSpeed)

        var desiredVx: CGFloat = segDist > 0.5 ? (dx / segDist) * desiredSpeed : 0
        var desiredVy: CGFloat = segDist > 0.5 ? (dy / segDist) * desiredSpeed : 0

        // Soft local obstacle separation backup so pet never clips visual corners
        for obs in obstacleCenters {
            let ox = position.x - obs.center.x
            let oy = position.y - obs.center.y
            let odist = hypot(ox, oy)
            let safe = obs.radius + 16.0
            if odist > 0.1 && odist < safe {
                let push = (safe - odist) / safe
                desiredVx += (ox / odist) * push * desiredSpeed * 0.9
                desiredVy += (oy / odist) * push * desiredSpeed * 0.7
            }
        }

        let accel = min(1.0, 9.0 * clampedDT)
        velocity.dx += (desiredVx - velocity.dx) * accel
        velocity.dy += (desiredVy - velocity.dy) * accel

        let nextPos = CGPoint(x: position.x + velocity.dx * clampedDT, y: position.y + velocity.dy * clampedDT)
        // Guard against stepping inside a blocked tile
        let nextTile = projection.worldToGrid(nextPos)
        if !blockedTiles.contains(nextTile) || blockedTiles.contains(startCoord) {
            position = nextPos
        } else {
            // Recompute A* detour immediately if nudged against a wall
            repathCooldown = 0
        }

        if isFar {
            setAnimationState(.running)
        } else if distToFarmer > followStartDistance {
            setAnimationState(.following)
        } else {
            setAnimationState(.walking)
        }

        updateFacingFromVelocity(clampedDT: clampedDT)
    }

    private func updateFacingFromVelocity(clampedDT: CGFloat) {
        // Direction hysteresis prevents jittering when moving near vertical lines
        if abs(velocity.dx) > 10.0 && facingHoldTimer <= 0 {
            let wantRight = velocity.dx > 0
            if wantRight != facingRight {
                facingRight = wantRight
                facingHoldTimer = 0.16
            }
        }
        updateSmoothFacing(dt: clampedDT)
    }

    private func updateSmoothFacing(dt: CGFloat) {
        let target: CGFloat = facingRight ? 1.0 : -1.0
        currentXScale += (target - currentXScale) * min(1.0, 14.0 * dt)
        bodySprite.xScale = abs(currentXScale) < 0.25 ? (target > 0 ? 0.25 : -0.25) : currentXScale
    }
}

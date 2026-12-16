import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit

@MainActor
public struct FarmerActionTask {
    public let approachPoint: CGPoint
    public let focusPoint: CGPoint
    public let actionState: FarmerAnimationState
    public let duration: TimeInterval
    public let onActionBegin: (@MainActor () -> Void)?

    public init(
        approachPoint: CGPoint,
        focusPoint: CGPoint,
        actionState: FarmerAnimationState,
        duration: TimeInterval = 0.56,
        onActionBegin: (@MainActor () -> Void)? = nil
    ) {
        self.approachPoint = approachPoint
        self.focusPoint = focusPoint
        self.actionState = actionState
        self.duration = duration
        self.onActionBegin = onActionBegin
    }
}

/// Playable / reactive animated Farmer character sized to exact 1:1 parity with Mina (87.65pt vs 87.35pt),
/// driven by true 8-directional hand-painted Idle/Walk/Run sprite sequences (zero broken horizontal mirroring),
/// velocity-matched stride speed, obstacle-aware steering, and synchronized action choreography.
@MainActor
public final class FarmerEntityNode: SKNode {
    /// Reference canvas display size: 110pt * (204px / 256px) = 87.65pt visual height, matching Mina's 87.35pt!
    public static let displayCanvasSize: CGFloat = 110.0
    public static let visualBodyHeightRatio: CGFloat = 204.0 / 256.0
    public static var renderedVisualHeight: CGFloat { displayCanvasSize * visualBodyHeightRatio }

    public private(set) var animationState: FarmerAnimationState = .idle
    public private(set) var facingDirection: CharacterFacing8 = .front
    public private(set) var velocity: CGVector = .zero
    public private(set) var isPerformingAction: Bool = false

    public var facingRight: Bool {
        facingDirection.isRightSide
    }

    public let bodySprite: SKSpriteNode
    private let shadowSprite: SKSpriteNode

    private let walkSpeed: CGFloat = 134
    private let runSpeed: CGFloat = 216
    private var activeTask: FarmerActionTask?
    private var queuedTasks: [FarmerActionTask] = []
    private var actionTimeRemaining: TimeInterval = 0
    private var directionHoldTimer: TimeInterval = 0

    public var currentTexture: SKTexture? {
        bodySprite.texture
    }

    public init(initialPosition: CGPoint) {
        self.shadowSprite = CozyArtworkFactory.makeContactShadow(width: 58, height: 22, alpha: 0.44)
        self.shadowSprite.position = CGPoint(x: 0, y: -2)

        // Uniform 256x256 boots-pinned canvas (boots at y=232/256 -> anchorPoint y = 24/256 = 0.09375 exact)
        self.bodySprite = SKSpriteNode(
            texture: nil,
            size: CGSize(width: Self.displayCanvasSize, height: Self.displayCanvasSize)
        )
        self.bodySprite.anchorPoint = CGPoint(x: 0.5, y: 0.09375)
        self.bodySprite.position = .zero
        self.bodySprite.xScale = 1.0

        super.init()

        self.position = initialPosition
        addChild(shadowSprite)
        addChild(bodySprite)
        setAnimationState(.idle, direction: .front, force: true)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Directs the farmer to walk/run to an adjacent stand point, face the crop/structure, and perform the action.
    public func performAction(
        _ actionState: FarmerAnimationState,
        targetPosition: CGPoint,
        duration: TimeInterval = 0.56,
        replaceQueue: Bool = false,
        onActionBegin: (@MainActor () -> Void)? = nil
    ) {
        let standLeft = position.x <= targetPosition.x
        let approach = CGPoint(
            x: targetPosition.x + (standLeft ? -34 : 34),
            y: targetPosition.y - 6
        )
        let task = FarmerActionTask(
            approachPoint: approach,
            focusPoint: targetPosition,
            actionState: actionState,
            duration: duration,
            onActionBegin: onActionBegin
        )

        if replaceQueue {
            queuedTasks.removeAll()
            activeTask = task
            isPerformingAction = false
            actionTimeRemaining = 0
        } else {
            if activeTask == nil {
                activeTask = task
                isPerformingAction = false
            } else {
                if queuedTasks.count >= 6 {
                    queuedTasks.removeFirst()
                }
                queuedTasks.append(task)
            }
        }
    }

    /// Directs the farmer to stroll smoothly to an open point on the farm.
    public func walkTo(_ destination: CGPoint) {
        let task = FarmerActionTask(
            approachPoint: destination,
            focusPoint: destination,
            actionState: .idle,
            duration: 0,
            onActionBegin: nil
        )
        queuedTasks.removeAll()
        activeTask = task
        isPerformingAction = false
        actionTimeRemaining = 0
    }

    public func setAnimationState(
        _ next: FarmerAnimationState,
        direction: CharacterFacing8? = nil,
        force: Bool = false
    ) {
        let targetDir = direction ?? facingDirection
        guard force || next != animationState || targetDir != facingDirection else { return }

        animationState = next
        facingDirection = targetDir

        // Strictly never mirror sprite horizontally — every direction & action has its own dedicated painted frames!
        bodySprite.xScale = 1.0
        bodySprite.removeAction(forKey: "farmerAnim")

        let frames = FarmArtCatalog.farmerAnimationFrames(state: next, direction: targetDir)
        guard !frames.isEmpty else { return }

        bodySprite.texture = frames[0]
        if frames.count > 1 {
            let anim = SKAction.animate(
                with: frames,
                timePerFrame: next.timePerFrame,
                resize: false,
                restore: false
            )
            bodySprite.run(SKAction.repeatForever(anim), withKey: "farmerAnim")
        }
    }

    /// Frame-driven movement, obstacle avoidance, true 8-directional turning, and action choreography.
    public func update(deltaTime dt: TimeInterval, obstacleCenters: [(center: CGPoint, radius: CGFloat)]) {
        let clampedDT = CGFloat(min(max(dt, 0.0), 0.05))
        guard clampedDT > 0 else { return }

        directionHoldTimer = max(0, directionHoldTimer - TimeInterval(clampedDT))

        // 1. Currently playing a synchronized farming action (planting / watering / harvesting / interacting)
        if isPerformingAction {
            velocity = .zero
            bodySprite.speed = 1.0
            actionTimeRemaining -= TimeInterval(clampedDT)

            if actionTimeRemaining <= 0 {
                isPerformingAction = false
                activeTask = queuedTasks.isEmpty ? nil : queuedTasks.removeFirst()
                if activeTask == nil {
                    setAnimationState(.idle, direction: facingDirection)
                }
            }
            return
        }

        // 2. Pull next queued task if idle
        if activeTask == nil, !queuedTasks.isEmpty {
            activeTask = queuedTasks.removeFirst()
        }

        guard let task = activeTask else {
            let decel = min(1.0, 10.0 * clampedDT)
            velocity.dx *= (1.0 - decel)
            velocity.dy *= (1.0 - decel)
            if hypot(velocity.dx, velocity.dy) < 1.0 {
                velocity = .zero
            }
            bodySprite.speed = 1.0
            if animationState != .idle {
                setAnimationState(.idle, direction: facingDirection)
            }
            return
        }

        // 3. Steer smoothly toward approachPoint with obstacle avoidance
        let dx = task.approachPoint.x - position.x
        let dy = task.approachPoint.y - position.y
        let dist = hypot(dx, dy)

        if dist < 10.0 {
            position = task.approachPoint
            velocity = .zero
            bodySprite.speed = 1.0

            let lookVec = CGVector(dx: task.focusPoint.x - position.x, dy: task.focusPoint.y - position.y)
            let targetDir = CharacterFacing8.from(vector: lookVec, fallback: facingDirection)

            if task.actionState == .idle || task.duration <= 0 {
                activeTask = queuedTasks.isEmpty ? nil : queuedTasks.removeFirst()
                setAnimationState(.idle, direction: targetDir)
            } else {
                isPerformingAction = true
                actionTimeRemaining = task.duration
                setAnimationState(task.actionState, direction: targetDir, force: true)
                task.onActionBegin?()
            }
            return
        }

        let shouldRun = dist > 150 || !queuedTasks.isEmpty
        let desiredSpeed = shouldRun ? runSpeed : walkSpeed
        let arrivalScale = min(1.0, dist / 26.0)
        var desiredVx = (dx / dist) * desiredSpeed * max(0.35, arrivalScale)
        var desiredVy = (dy / dist) * desiredSpeed * max(0.35, arrivalScale)

        // Obstacle avoidance steering so the farmer curves cleanly around buildings/trees
        for obstacle in obstacleCenters {
            let ox = position.x - obstacle.center.x
            let oy = position.y - obstacle.center.y
            let odist = hypot(ox, oy)
            let safeDist = obstacle.radius + 24.0
            if odist > 0.01 && odist < safeDist && hypot(task.approachPoint.x - obstacle.center.x, task.approachPoint.y - obstacle.center.y) > obstacle.radius * 0.6 {
                let push = (safeDist - odist) / safeDist
                desiredVx += (ox / odist) * push * desiredSpeed * 0.85
                desiredVy += (oy / odist) * push * desiredSpeed * 0.65
            }
        }

        // Smooth acceleration blending
        let accelBlend = min(1.0, 9.5 * clampedDT)
        velocity.dx += (desiredVx - velocity.dx) * accelBlend
        velocity.dy += (desiredVy - velocity.dy) * accelBlend

        position = CGPoint(
            x: position.x + velocity.dx * clampedDT,
            y: position.y + velocity.dy * clampedDT
        )

        let speed = hypot(velocity.dx, velocity.dy)
        let targetState: FarmerAnimationState = shouldRun ? .running : .walking
        let nextDir: CharacterFacing8
        if speed > 6.0 && directionHoldTimer <= 0 {
            let computed = CharacterFacing8.from(vector: velocity, fallback: facingDirection)
            if computed != facingDirection {
                directionHoldTimer = 0.06
            }
            nextDir = computed
        } else {
            nextDir = facingDirection
        }

        // Match leg cadence smoothly to real travel speed to prevent foot sliding
        let refSpeed = shouldRun ? runSpeed : walkSpeed
        bodySprite.speed = max(0.75, min(1.25, speed / max(1.0, refSpeed)))
        setAnimationState(targetState, direction: nextDir)
    }
}

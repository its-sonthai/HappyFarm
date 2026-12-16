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

/// Playable / reactive animated Farmer character with 7 multi-frame animation states,
/// smooth acceleration/deceleration, obstacle-aware steering, and synchronized action choreography.
@MainActor
public final class FarmerEntityNode: SKNode {
    public private(set) var animationState: FarmerAnimationState = .idle
    public private(set) var velocity: CGVector = .zero
    public private(set) var facingRight: Bool = true
    public private(set) var isPerformingAction: Bool = false

    public let bodySprite: SKSpriteNode
    private let shadowSprite: SKSpriteNode

    private let walkSpeed: CGFloat = 132
    private let runSpeed: CGFloat = 215
    private var activeTask: FarmerActionTask?
    private var queuedTasks: [FarmerActionTask] = []
    private var actionTimeRemaining: TimeInterval = 0
    private var currentXScaleSign: CGFloat = 1.0

    public var currentTexture: SKTexture? {
        bodySprite.texture
    }

    public init(initialPosition: CGPoint) {
        self.shadowSprite = CozyArtworkFactory.makeContactShadow(width: 46, height: 19, alpha: 0.44)
        self.shadowSprite.position = CGPoint(x: 0, y: -2)

        // Uniform 192x192 boots-pinned canvas (boots at y=169/192 -> anchorPoint y=0.12)
        self.bodySprite = SKSpriteNode(texture: nil, size: CGSize(width: 78, height: 78))
        self.bodySprite.anchorPoint = CGPoint(x: 0.5, y: 0.12)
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

    /// Directs the farmer to walk/run to an adjacent stand point, face the crop/structure, and perform the action.
    public func performAction(
        _ actionState: FarmerAnimationState,
        targetPosition: CGPoint,
        duration: TimeInterval = 0.56,
        replaceQueue: Bool = false,
        onActionBegin: (@MainActor () -> Void)? = nil
    ) {
        // Stand slightly to the left or right edge of the target so the farmer never stands on top of the crop
        let standLeft = position.x <= targetPosition.x
        let approach = CGPoint(
            x: targetPosition.x + (standLeft ? -30 : 30),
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
                // Keep sweep queue crisp (max 6 pending stops)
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

    public func setAnimationState(_ next: FarmerAnimationState, force: Bool = false) {
        guard force || next != animationState else { return }
        animationState = next

        bodySprite.removeAction(forKey: "farmerAnim")
        let frames = FarmArtCatalog.farmerAnimationFrames(state: next)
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

    /// Frame-driven movement, obstacle avoidance, natural turning, and action choreography.
    public func update(deltaTime dt: TimeInterval, obstacleCenters: [(center: CGPoint, radius: CGFloat)]) {
        let clampedDT = CGFloat(min(max(dt, 0.0), 0.05))
        guard clampedDT > 0 else { return }

        // 1. Currently playing a synchronized farming action (planting / watering / harvesting / interacting)
        if isPerformingAction {
            velocity = .zero
            actionTimeRemaining -= TimeInterval(clampedDT)
            updateSmoothFacing(dt: clampedDT)

            if actionTimeRemaining <= 0 {
                isPerformingAction = false
                activeTask = queuedTasks.isEmpty ? nil : queuedTasks.removeFirst()
                if activeTask == nil {
                    setAnimationState(.idle)
                }
            }
            return
        }

        // 2. Pull next queued task if idle
        if activeTask == nil, !queuedTasks.isEmpty {
            activeTask = queuedTasks.removeFirst()
        }

        guard let task = activeTask else {
            // Smoothly decelerate to idle
            let decel = min(1.0, 9.0 * clampedDT)
            velocity.dx *= (1.0 - decel)
            velocity.dy *= (1.0 - decel)
            if hypot(velocity.dx, velocity.dy) < 1.0 {
                velocity = .zero
            }
            if animationState != .idle {
                setAnimationState(.idle)
            }
            updateSmoothFacing(dt: clampedDT)
            return
        }

        // 3. Steer smoothly toward approachPoint with obstacle avoidance
        let dx = task.approachPoint.x - position.x
        let dy = task.approachPoint.y - position.y
        let dist = hypot(dx, dy)

        if dist < 10.0 {
            position = task.approachPoint
            velocity = .zero
            facingRight = task.focusPoint.x >= position.x

            if task.actionState == .idle || task.duration <= 0 {
                activeTask = queuedTasks.isEmpty ? nil : queuedTasks.removeFirst()
                setAnimationState(.idle)
            } else {
                isPerformingAction = true
                actionTimeRemaining = task.duration
                setAnimationState(task.actionState, force: true)
                task.onActionBegin?()
            }
            updateSmoothFacing(dt: clampedDT)
            return
        }

        let shouldRun = dist > 145 || !queuedTasks.isEmpty
        let desiredSpeed = shouldRun ? runSpeed : walkSpeed
        let arrivalScale = min(1.0, dist / 26.0)
        var desiredVx = (dx / dist) * desiredSpeed * max(0.35, arrivalScale)
        var desiredVy = (dy / dist) * desiredSpeed * max(0.35, arrivalScale)

        // Obstacle avoidance steering so the farmer curves cleanly around buildings/trees
        for obstacle in obstacleCenters {
            let ox = position.x - obstacle.center.x
            let oy = position.y - obstacle.center.y
            let odist = hypot(ox, oy)
            let safeDist = obstacle.radius + 22.0
            if odist > 0.01 && odist < safeDist && hypot(task.approachPoint.x - obstacle.center.x, task.approachPoint.y - obstacle.center.y) > obstacle.radius * 0.6 {
                let push = (safeDist - odist) / safeDist
                desiredVx += (ox / odist) * push * desiredSpeed * 0.85
                desiredVy += (oy / odist) * push * desiredSpeed * 0.65
            }
        }

        // Smooth acceleration blending
        let accelBlend = min(1.0, 9.0 * clampedDT)
        velocity.dx += (desiredVx - velocity.dx) * accelBlend
        velocity.dy += (desiredVy - velocity.dy) * accelBlend

        position = CGPoint(
            x: position.x + velocity.dx * clampedDT,
            y: position.y + velocity.dy * clampedDT
        )

        if abs(velocity.dx) > 4.0 {
            facingRight = velocity.dx > 0
        }
        setAnimationState(shouldRun ? .running : .walking)
        updateSmoothFacing(dt: clampedDT)
    }

    private func updateSmoothFacing(dt: CGFloat) {
        let targetSign: CGFloat = facingRight ? 1.0 : -1.0
        currentXScaleSign += (targetSign - currentXScaleSign) * min(1.0, 14.0 * dt)
        bodySprite.xScale = abs(currentXScaleSign) < 0.25 ? (targetSign > 0 ? 0.25 : -0.25) : currentXScaleSign
    }
}

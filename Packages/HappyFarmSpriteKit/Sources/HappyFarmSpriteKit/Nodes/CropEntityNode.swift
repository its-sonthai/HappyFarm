import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit

/// Single persistent Crop entity owned by each farm plot.
/// Never creates or stacks multiple stage sprites — strictly swaps `.texture` on its single `cropSprite`
/// with uniform 192x192 ground-anchored geometry, smooth stage transitions, and natural breeze sway.
@MainActor
public final class CropEntityNode: SKNode {
    public let plotId: UUID
    public private(set) var plotPosition: GridCoord
    public private(set) var cropType: String?
    public private(set) var growthStage: CropVisualStage = .emptySoil
    public private(set) var plantedAt: Date?
    public private(set) var growthDuration: TimeInterval = 0

    /// The single persistent visual sprite representing this plot's crop across all 7 stages.
    public let cropSprite: SKSpriteNode
    private let readySparkle: SKSpriteNode
    private var hasInitialized = false

    public var currentTexture: SKTexture? {
        cropSprite.texture
    }

    /// Always 0 (when empty soil) or 1 (single active stage texture) — guarantees zero stage overlap.
    public var activeCropSpriteCount: Int {
        cropSprite.isHidden ? 0 : 1
    }

    public init(plotId: UUID, plotPosition: GridCoord) {
        self.plotId = plotId
        self.plotPosition = plotPosition

        // Uniform 94x94 pt display box matching the 192x192 canvas baseline (y=156/192 -> anchor y=0.18)
        self.cropSprite = SKSpriteNode(texture: nil, size: CGSize(width: 94, height: 94))
        self.cropSprite.anchorPoint = CGPoint(x: 0.5, y: 0.18)
        self.cropSprite.position = CGPoint(x: 0, y: -10)
        self.cropSprite.isHidden = true

        self.readySparkle = CozyArtworkFactory.makeSprite(named: "fx_sparkle", targetWidth: 18)
        self.readySparkle.position = CGPoint(x: 20, y: 42)
        self.readySparkle.isHidden = true

        super.init()

        addChild(cropSprite)
        addChild(readySparkle)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func sync(with plot: FarmPlotState, catalog: GameCatalog, now: Date) {
        self.plotPosition = plot.coord

        let snapshot = FarmingEngine.growthSnapshot(for: plot, catalog: catalog, at: now)
        let nextCropType = plot.stage.cropId
        let nextStage = CropVisualStage.from(plotStage: plot.stage, progress: snapshot?.progress ?? 0)

        switch plot.stage {
        case .emptySoil:
            self.plantedAt = nil
            self.growthDuration = 0
        case .planted(let cropId, let planted):
            self.plantedAt = planted
            self.growthDuration = TimeInterval(catalog.crop(id: cropId)?.growDurationSeconds ?? 0)
        case .growing(let cropId, let planted, _):
            self.plantedAt = planted
            self.growthDuration = TimeInterval(catalog.crop(id: cropId)?.growDurationSeconds ?? 0)
        case .readyToHarvest(let cropId):
            self.growthDuration = TimeInterval(catalog.crop(id: cropId)?.growDurationSeconds ?? 0)
        }

        let stageOrCropChanged = (!hasInitialized) || (nextCropType != cropType) || (nextStage != growthStage)
        guard stageOrCropChanged else { return }

        let animateTransition = hasInitialized && nextStage != .preparedSoil
        let wasReadyForHarvest = (growthStage == .readyForHarvest && nextStage == .preparedSoil)
        hasInitialized = true
        cropType = nextCropType
        growthStage = nextStage

        applyTextureAndAnimation(
            cropId: nextCropType,
            stage: nextStage,
            animate: animateTransition,
            playHarvestClear: wasReadyForHarvest
        )
    }

    private func applyTextureAndAnimation(
        cropId: String?,
        stage: CropVisualStage,
        animate: Bool,
        playHarvestClear: Bool
    ) {
        cropSprite.removeAction(forKey: "cropTransition")
        cropSprite.removeAction(forKey: "cropSway")
        readySparkle.removeAction(forKey: "sparkleTwinkle")

        guard stage != .preparedSoil, let cropId else {
            if playHarvestClear {
                // Brief tactile harvest-pull shimmer before resetting cleanly to empty prepared soil
                let leaf = CozyArtworkFactory.makeSprite(named: "fx_leaf_fresh", targetWidth: 16)
                leaf.position = CGPoint(x: 0, y: 12)
                leaf.zPosition = 5
                addChild(leaf)
                leaf.run(SKAction.sequence([
                    SKAction.group([
                        SKAction.moveBy(x: 8, y: 26, duration: 0.28),
                        SKAction.rotate(byAngle: 1.4, duration: 0.28),
                        SKAction.fadeOut(withDuration: 0.28)
                    ]),
                    .removeFromParent()
                ]))
            }
            cropSprite.texture = nil
            cropSprite.isHidden = true
            cropSprite.zRotation = 0
            cropSprite.setScale(1.0)
            readySparkle.isHidden = true
            return
        }

        // Update texture in place on the SINGLE persistent SKSpriteNode (zero overlapping sprites!)
        cropSprite.texture = FarmArtCatalog.cropStageTexture(cropId: cropId, stage: stage)
        cropSprite.isHidden = false
        cropSprite.zRotation = 0

        if animate {
            cropSprite.setScale(0.84)
            let pop = SKAction.sequence([
                SKAction.scale(to: 1.05, duration: 0.18),
                SKAction.scale(to: 1.0, duration: 0.14)
            ])
            pop.timingMode = .easeOut
            cropSprite.run(pop, withKey: "cropTransition")
        } else {
            cropSprite.setScale(1.0)
        }

        // Subtle wind sway proportional to plant height (seeds stay grounded; taller plants sway naturally)
        let swayAngle: CGFloat
        let swayDuration: TimeInterval
        switch stage {
        case .preparedSoil, .seed:
            swayAngle = 0
            swayDuration = 0
        case .germination:
            swayAngle = 0.008
            swayDuration = 1.45
        case .seedling:
            swayAngle = 0.015
            swayDuration = 1.35
        case .young:
            swayAngle = 0.022
            swayDuration = 1.25
        case .growing:
            swayAngle = 0.030
            swayDuration = 1.15
        case .mature:
            swayAngle = 0.035
            swayDuration = 1.05
        case .readyForHarvest:
            swayAngle = 0.042
            swayDuration = 0.96
        }

        if swayAngle > 0 {
            let phaseDelay = Double(abs(plotId.hashValue) % 11) * 0.13
            let swingRight = SKAction.rotate(toAngle: swayAngle, duration: swayDuration)
            swingRight.timingMode = .easeInEaseOut
            let swingLeft = SKAction.rotate(toAngle: -swayAngle, duration: swayDuration)
            swingLeft.timingMode = .easeInEaseOut
            let swayLoop = SKAction.repeatForever(SKAction.sequence([swingRight, swingLeft]))
            cropSprite.run(SKAction.sequence([SKAction.wait(forDuration: phaseDelay), swayLoop]), withKey: "cropSway")
        }

        // Golden harvest twinkle exclusively on Ready-for-Harvest stage
        if stage == .readyForHarvest {
            readySparkle.isHidden = false
            let twinkle = SKAction.repeatForever(
                SKAction.sequence([
                    SKAction.group([SKAction.scale(to: 1.22, duration: 0.55), SKAction.fadeAlpha(to: 1.0, duration: 0.55)]),
                    SKAction.group([SKAction.scale(to: 0.72, duration: 0.55), SKAction.fadeAlpha(to: 0.42, duration: 0.55)])
                ])
            )
            readySparkle.run(twinkle, withKey: "sparkleTwinkle")
        } else {
            readySparkle.isHidden = true
        }
    }
}

import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit
import XCTest
@testable import HappyFarmSpriteKit

final class AnimationAndSceneIntegrationTests: XCTestCase {
    @MainActor
    private func makeFixture() throws -> (GameCatalog, MutableTestClock, FarmState) {
        let catalog = try GameCatalog.loadBundled()
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        let state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .en)
        return (catalog, clock, state)
    }

    // MARK: - Test 1: Plant Wheat and observe all 7 growth stages with zero previous-stage overlap

    @MainActor
    func test1Wheat7GrowthStagesSinglePersistentNodeAndZeroOverlap() throws {
        let (catalog, clock, initialState) = try makeFixture()
        var state = initialState
        let scene = FarmScene(size: CGSize(width: 393, height: 852))
        scene.sync(state: state, catalog: catalog, now: clock.now())

        let plotId = try XCTUnwrap(state.world.plots.keys.first)
        let cropNode = try XCTUnwrap(scene.cropNodes[plotId])
        let persistentSprite = cropNode.cropSprite

        // Stage 0: Empty Soil
        XCTAssertEqual(cropNode.growthStage, .emptySoil)
        XCTAssertEqual(cropNode.activeCropSpriteCount, 0)
        XCTAssertNil(cropNode.currentTexture)

        // Stage 1: Seed (planted, unwatered)
        _ = try GameEngine.apply(.plantCrop(plotId: plotId, cropId: "wheat"), to: &state, catalog: catalog, now: clock.now()).get()
        scene.sync(state: state, catalog: catalog, now: clock.now())
        XCTAssertEqual(cropNode.growthStage, .seed)
        XCTAssertEqual(cropNode.cropType, "wheat")
        XCTAssertEqual(cropNode.activeCropSpriteCount, 1)
        XCTAssertTrue(cropNode.cropSprite === persistentSprite, "Must reuse single persistent SKSpriteNode")
        let texSeed = try XCTUnwrap(cropNode.currentTexture)
        XCTAssertEqual(texSeed.size(), CGSize(width: 192, height: 192))

        // Water the Wheat (30s total growth duration) and observe Stages 2..7 by real elapsed time!
        _ = try GameEngine.apply(.waterPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now()).get()

        let progressionSamples: [(TimeInterval, CropVisualStage)] = [
            (2.0, .germination),    // 6.7%
            (7.5, .seedling),       // 25.0%
            (13.5, .young),         // 45.0%
            (19.5, .growing),       // 65.0%
            (26.0, .mature),        // 86.7%
            (31.0, .readyForHarvest) // 100%
        ]

        var seenTextures: [SKTexture] = [texSeed]
        let baseWateredTime = clock.now()

        for (elapsed, expectedStage) in progressionSamples {
            let sampleTime = baseWateredTime.addingTimeInterval(elapsed)
            GameEngine.tick(state: &state, catalog: catalog, now: sampleTime)
            scene.sync(state: state, catalog: catalog, now: sampleTime)

            XCTAssertEqual(cropNode.growthStage, expectedStage, "Wrong stage at elapsed=\(elapsed)s")
            XCTAssertEqual(cropNode.activeCropSpriteCount, 1, "Only 1 crop sprite must ever be active")
            XCTAssertTrue(cropNode.cropSprite === persistentSprite, "Must never create a new crop sprite on stage change")
            XCTAssertEqual(cropNode.cropSprite.anchorPoint.x, 0.5, accuracy: 0.001)
            XCTAssertEqual(cropNode.cropSprite.anchorPoint.y, 0.18, accuracy: 0.001)

            let tex = try XCTUnwrap(cropNode.currentTexture)
            XCTAssertEqual(tex.size(), CGSize(width: 192, height: 192), "All crop stages must share uniform canvas dimensions")
            XCTAssertFalse(seenTextures.contains(where: { $0 === tex }), "Stage \(expectedStage) must use its own distinct texture")
            seenTextures.append(tex)
        }

        XCTAssertEqual(seenTextures.count, 7, "Stages 1..7 must each have a distinct botanical texture")

        // Verify ALL 10 crops x 7 stages load uniform 192x192 textures, and Rice != Wheat!
        for crop in catalog.crops {
            for stage in CropVisualStage.allCases where stage != .preparedSoil {
                let tex = try XCTUnwrap(FarmArtCatalog.cropStageTexture(cropId: crop.id, stage: stage))
                XCTAssertEqual(tex.size(), CGSize(width: 192, height: 192))
            }
        }
        XCTAssertFalse(
            FarmArtCatalog.cropStageTexture(cropId: "rice", stage: .seed) === FarmArtCatalog.cropStageTexture(cropId: "wheat", stage: .seed)
        )
        XCTAssertFalse(
            FarmArtCatalog.cropStageTexture(cropId: "rice", stage: .readyForHarvest) === FarmArtCatalog.cropStageTexture(cropId: "wheat", stage: .readyForHarvest)
        )
    }

    // MARK: - Test 2: Place multiple crops next to each other without improper overlap

    @MainActor
    func test2AdjacentCropsCenterCleanlyAndSortFrontOverBack() throws {
        let (catalog, clock, initialState) = try makeFixture()
        var state = initialState
        let scene = FarmScene(size: CGSize(width: 393, height: 852))
        state.storage.items["seed_wheat"] = 10

        // Till 2 extra adjacent plots cleanly so we have a 2x2 grid at (16..17, 14..15)
        _ = try GameEngine.apply(.tillTile(at: GridCoord(x: 16, y: 15)), to: &state, catalog: catalog, now: clock.now()).get()
        _ = try GameEngine.apply(.tillTile(at: GridCoord(x: 17, y: 15)), to: &state, catalog: catalog, now: clock.now()).get()

        for plotId in state.world.plots.keys {
            _ = try GameEngine.apply(.plantCrop(plotId: plotId, cropId: "wheat"), to: &state, catalog: catalog, now: clock.now()).get()
            _ = try GameEngine.apply(.waterPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now()).get()
        }
        clock.advance(by: 35)
        GameEngine.tick(state: &state, catalog: catalog, now: clock.now())
        scene.sync(state: state, catalog: catalog, now: clock.now())

        let northPlot = try XCTUnwrap(state.world.plots.values.first { $0.coord == GridCoord(x: 16, y: 14) })
        let southPlot = try XCTUnwrap(state.world.plots.values.first { $0.coord == GridCoord(x: 16, y: 15) })
        let eastPlot = try XCTUnwrap(state.world.plots.values.first { $0.coord == GridCoord(x: 17, y: 14) })

        let northCrop = try XCTUnwrap(scene.cropNodes[northPlot.id])
        let southCrop = try XCTUnwrap(scene.cropNodes[southPlot.id])
        let eastCrop = try XCTUnwrap(scene.cropNodes[eastPlot.id])
        let southSoil = try XCTUnwrap(scene.plotNodes[southPlot.id])

        // Centered cleanly within each plot's isometric world position
        XCTAssertEqual(northCrop.position, scene.projection.gridToWorld(northPlot.coord))
        XCTAssertEqual(southCrop.position, scene.projection.gridToWorld(southPlot.coord))
        XCTAssertEqual(eastCrop.position, scene.projection.gridToWorld(eastPlot.coord))

        // Front-south crop renders cleanly over back-north crop; standing crops render over flat soil beds
        XCTAssertGreaterThan(southCrop.zPosition, northCrop.zPosition)
        XCTAssertGreaterThan(northCrop.zPosition, southSoil.zPosition)
        XCTAssertEqual(northCrop.activeCropSpriteCount, 1)
        XCTAssertEqual(southCrop.activeCropSpriteCount, 1)
    }

    // MARK: - Test 3: Chickens & Cows multi-frame walking/pecking/eating/sleeping animations with uniform frames

    @MainActor
    func test3ChickenAndCowMultiFrameAnimationsUniformSizeAndGroundedFeet() throws {
        let (catalog, _, _) = try makeFixture()
        // Verify ALL 6 animals x ALL 8 animation states have multi-frame 192x192 textures!
        for animal in catalog.animals {
            for animState in AnimalAnimationState.allCases {
                let frames = FarmArtCatalog.animalAnimationFrames(animalId: animal.id, state: animState)
                XCTAssertEqual(
                    frames.count,
                    animState.frameCount,
                    "Expected \(animState.frameCount) frames for \(animal.id)_\(animState.assetKey)"
                )
                for frame in frames {
                    XCTAssertEqual(frame.size(), CGSize(width: 192, height: 192), "Frame mismatch on \(animal.id)_\(animState.assetKey)")
                }
            }
        }

        // Drive Chicken & Cow entities through walking, eating, sleeping & producing states
        let chicken = AnimalEntityNode(animalInstanceId: UUID(), animalId: "chicken", initialPosition: .zero)
        let cow = AnimalEntityNode(animalInstanceId: UUID(), animalId: "cow", initialPosition: CGPoint(x: 40, y: 0))

        for animState in [AnimalAnimationState.walking, .eating, .drinking, .sleeping, .producing, .interacting, .idle] {
            chicken.setAnimationState(animState)
            cow.setAnimationState(animState)
            XCTAssertEqual(chicken.animationState, animState)
            XCTAssertEqual(cow.animationState, animState)
            XCTAssertNotNil(chicken.currentTexture)
            XCTAssertNotNil(cow.currentTexture)
            XCTAssertEqual(chicken.bodySprite.anchorPoint.x, 0.5, accuracy: 0.001)
            XCTAssertEqual(chicken.bodySprite.anchorPoint.y, 0.125, accuracy: 0.001)
            XCTAssertEqual(cow.bodySprite.anchorPoint.x, 0.5, accuracy: 0.001)
            XCTAssertEqual(cow.bodySprite.anchorPoint.y, 0.125, accuracy: 0.001)
        }
    }

    // MARK: - Test 4: Farmer depth sorting behind & in front of Buildings and Trees

    @MainActor
    func test4FarmerDepthSortingBehindAndInFrontOfBuildingsAndTrees() throws {
        let (catalog, clock, state) = try makeFixture()
        let scene = FarmScene(size: CGSize(width: 393, height: 852))
        scene.sync(state: state, catalog: catalog, now: clock.now())

        let farmhouse = try XCTUnwrap(scene.landmarkNodesByKey["farmhouse"])
        let northTree = try XCTUnwrap(scene.landmarkNodesByKey["tree_n"])

        // 1. Place Farmer north (behind) the Farmhouse -> strictly behind Farmhouse zPosition
        scene.setFarmerWorldPosition(CGPoint(x: farmhouse.position.x, y: farmhouse.position.y + 80))
        XCTAssertLessThan(scene.farmerNode.zPosition, farmhouse.zPosition, "Farmer north of farmhouse must render BEHIND it")

        // 2. Move Farmer south (in front) of the Farmhouse -> strictly in front of Farmhouse zPosition
        scene.setFarmerWorldPosition(CGPoint(x: farmhouse.position.x, y: farmhouse.position.y - 90))
        XCTAssertGreaterThan(scene.farmerNode.zPosition, farmhouse.zPosition, "Farmer south of farmhouse must render IN FRONT of it")

        // 3. Walk Farmer smoothly behind then in front of North Tree via simulation updates
        scene.setFarmerWorldPosition(CGPoint(x: northTree.position.x, y: northTree.position.y + 60))
        XCTAssertLessThan(scene.farmerNode.zPosition, northTree.zPosition)

        scene.farmerNode.walkTo(CGPoint(x: northTree.position.x, y: northTree.position.y - 60))
        for _ in 0..<120 {
            scene.stepSimulation(deltaTime: 1.0 / 60.0)
        }
        XCTAssertGreaterThan(scene.farmerNode.zPosition, northTree.zPosition, "Farmer walking south of tree must dynamically move in front")
    }

    // MARK: - Test 5: Farmer watering & harvesting animations synchronized with gameplay events

    @MainActor
    func test5FarmerWateringAndHarvestingSynchronizedWithGameplay() throws {
        let (catalog, clock, initialState) = try makeFixture()
        var state = initialState
        // Verify all 7 Farmer animation states load uniform 256x256 multi-frame textures
        for fState in FarmerAnimationState.allCases {
            let frames = FarmArtCatalog.farmerAnimationFrames(state: fState)
            XCTAssertEqual(frames.count, fState.frameCount)
            for frame in frames {
                XCTAssertEqual(frame.size(), CGSize(width: 256, height: 256))
            }
        }

        let scene = FarmScene(size: CGSize(width: 393, height: 852))
        scene.sync(state: state, catalog: catalog, now: clock.now())

        let plotId = try XCTUnwrap(state.world.plots.keys.first)
        let plotCoord = try XCTUnwrap(state.world.plots[plotId]?.coord)
        let plotPoint = scene.projection.gridToWorld(plotCoord)

        // Position farmer near the plot and plant Wheat
        scene.setFarmerWorldPosition(CGPoint(x: plotPoint.x - 50, y: plotPoint.y))
        _ = try GameEngine.apply(.plantCrop(plotId: plotId, cropId: "wheat"), to: &state, catalog: catalog, now: clock.now()).get()

        // Water the plot -> verify Farmer walks to plot, faces crop, enters .watering state!
        let waterOutcome = try GameEngine.apply(.waterPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now()).get()
        scene.sync(state: state, catalog: catalog, now: clock.now())
        scene.playEffects(for: waterOutcome.events, state: state, catalog: catalog)

        var sawWatering = false
        for _ in 0..<60 {
            scene.stepSimulation(deltaTime: 1.0 / 60.0)
            if scene.farmerNode.animationState == .watering {
                sawWatering = true
                XCTAssertTrue(scene.farmerNode.facingRight, "Farmer standing left of plot must face right toward crop")
                break
            }
        }
        XCTAssertTrue(sawWatering, "Farmer must enter .watering animation when watering a crop")

        // Advance time until Wheat is mature, let farmer finish watering, then harvest!
        for _ in 0..<45 { scene.stepSimulation(deltaTime: 1.0 / 60.0) }
        clock.advance(by: 35)
        let harvestOutcome = try GameEngine.apply(.harvestPlot(plotId: plotId), to: &state, catalog: catalog, now: clock.now()).get()
        scene.sync(state: state, catalog: catalog, now: clock.now())
        scene.playEffects(for: harvestOutcome.events, state: state, catalog: catalog)

        var sawHarvesting = false
        for _ in 0..<60 {
            scene.stepSimulation(deltaTime: 1.0 / 60.0)
            if scene.farmerNode.animationState == .harvesting {
                sawHarvesting = true
                break
            }
        }
        XCTAssertTrue(sawHarvesting, "Farmer must enter .harvesting animation when harvesting a crop")
        XCTAssertEqual(scene.cropNodes[plotId]?.growthStage, .emptySoil)
        XCTAssertEqual(scene.cropNodes[plotId]?.activeCropSpriteCount, 0)
        XCTAssertEqual(state.storage.quantity(of: "crop_wheat"), 2)
    }

    // MARK: - Test 6: 18 simultaneous autonomous animals across all 6 pens with smooth performance

    @MainActor
    func test6EighteenSimultaneousAnimalsAutonomousBehaviorAndPerformance() throws {
        let (catalog, clock, initialState) = try makeFixture()
        var state = initialState
        state.player.level = 25
        state.player.coins = 200_000
        for zone in catalog.world.landZones {
            _ = try GameEngine.apply(.unlockLandZone(zoneId: zone.id), to: &state, catalog: catalog, now: clock.now()).get()
        }

        // Build all 6 species pens and adopt 3 animals per pen (= 18 simultaneous animals!)
        let penOrigins: [GridCoord] = [
            GridCoord(x: 18, y: 12), GridCoord(x: 23, y: 11), GridCoord(x: 23, y: 16),
            GridCoord(x: 11, y: 23), GridCoord(x: 16, y: 23), GridCoord(x: 3, y: 12)
        ]
        for (idx, animal) in catalog.animals.enumerated() {
            _ = try GameEngine.apply(.buildAnimalPen(animalId: animal.id, origin: penOrigins[idx]), to: &state, catalog: catalog, now: clock.now()).get()
            let penId = try XCTUnwrap(state.world.pens.values.first { $0.animalId == animal.id }?.id)
            _ = try GameEngine.apply(.upgradeAnimalPen(penId: penId), to: &state, catalog: catalog, now: clock.now()).get()
            for _ in 0..<3 {
                _ = try GameEngine.apply(.buyAnimal(penId: penId), to: &state, catalog: catalog, now: clock.now()).get()
            }
            state.storage.items[animal.feedItemId] = 4
            _ = try GameEngine.apply(.feedAllHungryAnimals(penId: penId), to: &state, catalog: catalog, now: clock.now()).get()
        }

        let scene = FarmScene(size: CGSize(width: 393, height: 852))
        scene.sync(state: state, catalog: catalog, now: clock.now())

        let totalAnimals = scene.penNodes.values.reduce(0) { $0 + $1.animalNodes.count }
        XCTAssertEqual(totalAnimals, 18)

        let startPositions = scene.penNodes.values.flatMap { $0.animalNodes.values }.map { ($0.animalInstanceId, $0.position) }
        let startById = Dictionary(uniqueKeysWithValues: startPositions)

        // Simulate 180 frames (3 full seconds of 60 FPS autonomous AI + separation + depth sorting!)
        let t0 = CFAbsoluteTimeGetCurrent()
        for _ in 0..<180 {
            scene.stepSimulation(deltaTime: 1.0 / 60.0)
        }
        let elapsed = CFAbsoluteTimeGetCurrent() - t0
        XCTAssertLessThan(elapsed, 0.75, "180 frames of 18 animals + Farmer took \(elapsed)s")

        // Verify animals actually moved autonomously instead of freezing in place
        let movedCount = scene.penNodes.values
            .flatMap { $0.animalNodes.values }
            .filter { entity in
                guard let start = startById[entity.animalInstanceId] else { return false }
                return hypot(entity.position.x - start.x, entity.position.y - start.y) > 2.0
            }
            .count
        XCTAssertGreaterThan(movedCount, 4, "Autonomous animals should naturally wander inside their pens")
    }

    // MARK: - Polish & Juice: Day-Evening Atmosphere, Weather, Butterflies, Songbirds & Fireflies

    @MainActor
    func testPolishAtmosphereWildlifeSpritesAndTransitions() throws {
        // 1. Verify all multi-frame wildlife sprites & atmosphere FX load with uniform dimensions
        for variant in ["gold", "sky"] {
            let bFrames = FarmArtCatalog.butterflyAnimationFrames(variant: variant)
            XCTAssertEqual(bFrames.count, 4, "Ping-pong butterfly flap cycle must have 4 frames")
            for frame in bFrames {
                XCTAssertEqual(frame.size(), CGSize(width: 64, height: 64))
            }
        }
        let birdFrames = FarmArtCatalog.songbirdAnimationFrames()
        XCTAssertEqual(birdFrames.count, 4)
        for frame in birdFrames {
            XCTAssertEqual(frame.size(), CGSize(width: 96, height: 96))
        }
        for name in ["fx_petal_pink", "fx_leaf_fresh", "fx_firefly_glow", "fx_raindrop", "fx_sunbeam_soft", "fx_lantern_glow", "ui_time_sun", "ui_time_sunset"] {
            XCTAssertNotNil(FarmArtCatalog.texture(named: name), "Missing polish sprite \(name)")
        }

        // 2. Verify FarmTimeOfDay clock mapping across the 24-hour cycle
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        func dateAt(hour: Int) -> Date {
            utc.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: hour, minute: 30))!
        }
        XCTAssertEqual(FarmTimeOfDay.from(date: dateAt(hour: 8), calendar: utc), .morning)
        XCTAssertEqual(FarmTimeOfDay.from(date: dateAt(hour: 13), calendar: utc), .afternoon)
        XCTAssertEqual(FarmTimeOfDay.from(date: dateAt(hour: 18), calendar: utc), .goldenHour)
        XCTAssertEqual(FarmTimeOfDay.from(date: dateAt(hour: 22), calendar: utc), .twilight)

        // 3. Drive FarmScene through Sunny Morning -> Cozy Twilight -> Sunshower
        let (catalog, clock, state) = try makeFixture()
        let scene = FarmScene(size: CGSize(width: 393, height: 852))
        scene.sync(state: state, catalog: catalog, now: clock.now())

        XCTAssertEqual(scene.wildlife.butterflyCount, 4)
        XCTAssertEqual(scene.wildlife.songbirdCount, 2)
        XCTAssertEqual(scene.wildlife.fireflyCount, 8)

        // Sunny Morning: butterflies flutter, lanterns & fireflies stay off
        scene.setAtmosphere(timeOfDay: .morning, weather: .sunny, autoSync: false)
        for _ in 0..<120 { scene.stepSimulation(deltaTime: 1.0 / 60.0) }
        XCTAssertGreaterThan(scene.wildlife.activeButterfliesVisible, 0)
        XCTAssertEqual(scene.wildlife.activeFirefliesVisible, 0)
        XCTAssertLessThan(scene.atmosphere.currentLanternGlowAlpha, 0.05)

        // Cozy Twilight + Blossom Breeze: lanterns & fireflies illuminate warmly, butterflies rest
        scene.setAtmosphere(timeOfDay: .twilight, weather: .blossomBreeze, autoSync: false)
        for _ in 0..<150 { scene.stepSimulation(deltaTime: 1.0 / 60.0) }
        XCTAssertGreaterThan(scene.atmosphere.currentLanternGlowAlpha, 0.75)
        XCTAssertGreaterThan(scene.wildlife.activeFirefliesVisible, 0)
        XCTAssertEqual(scene.wildlife.activeButterfliesVisible, 0)
    }

    // MARK: - Phase 2: Farmer Scale Parity with Mina & True 8-Directional Unmirrored Animations

    @MainActor
    func testPhase2FarmerMinaScaleParityAndTrue8DirectionalAnimations() throws {
        // 1. Verify Farmer visual body height matches Mina (char_girl at targetWidth 54pt) within 2%
        let minaTexture = try XCTUnwrap(FarmArtCatalog.texture(named: "char_girl"))
        let minaRenderedHeight = 54.0 * (minaTexture.size().height / minaTexture.size().width)
        let farmerRenderedHeight = FarmerEntityNode.renderedVisualHeight
        let diffRatio = abs(farmerRenderedHeight - minaRenderedHeight) / minaRenderedHeight
        XCTAssertLessThan(diffRatio, 0.02, "Farmer (\(farmerRenderedHeight)pt) must match Mina (\(minaRenderedHeight)pt) height")

        // 2. Verify all 8 directions x (idle, walking, running) have dedicated 256x256 frame sequences
        let locomotionStates: [FarmerAnimationState] = [.idle, .walking, .running]
        for direction in CharacterFacing8.allCases {
            for state in locomotionStates {
                let frames = FarmArtCatalog.farmerAnimationFrames(state: state, direction: direction)
                XCTAssertEqual(frames.count, state.frameCount, "Missing frames for \(state)_\(direction)")
                for frame in frames {
                    XCTAssertEqual(frame.size(), CGSize(width: 256, height: 256))
                }
            }
        }

        // 3. Verify all 4 action states have distinct left & right painted sequences (no horizontal mirroring!)
        for action in [FarmerAnimationState.planting, .watering, .harvesting, .interacting] {
            let rightFrames = FarmArtCatalog.farmerAnimationFrames(state: action, direction: .right)
            let leftFrames = FarmArtCatalog.farmerAnimationFrames(state: action, direction: .left)
            XCTAssertEqual(rightFrames.count, 4)
            XCTAssertEqual(leftFrames.count, 4)
            XCTAssertFalse(rightFrames[0] === leftFrames[0], "Left & Right \(action) must use dedicated painted textures")
        }

        // 4. Verify Farmer walking along all 8 compass vectors switches facingDirection cleanly with xScale == 1.0
        let compassTargets: [(CGPoint, CharacterFacing8)] = [
            (CGPoint(x: 0, y: -120), .front),
            (CGPoint(x: 120, y: -120), .frontRight),
            (CGPoint(x: 120, y: 0), .right),
            (CGPoint(x: 120, y: 120), .backRight),
            (CGPoint(x: 0, y: 120), .back),
            (CGPoint(x: -120, y: 120), .backLeft),
            (CGPoint(x: -120, y: 0), .left),
            (CGPoint(x: -120, y: -120), .frontLeft)
        ]
        for (target, expectedDir) in compassTargets {
            let farmer = FarmerEntityNode(initialPosition: .zero)
            farmer.walkTo(target)
            for _ in 0..<10 {
                farmer.update(deltaTime: 1.0 / 60.0, obstacleCenters: [])
            }
            XCTAssertEqual(farmer.facingDirection, expectedDir, "Wrong 8-way facing toward \(target)")
            XCTAssertEqual(farmer.bodySprite.xScale, 1.0, accuracy: 0.001, "Must never horizontally flip farmer sprite")
            XCTAssertEqual(farmer.bodySprite.anchorPoint.y, 0.09375, accuracy: 0.001)
        }
    }

    // MARK: - Phase 3: Pet Companion 7-State Animations, A* Follow AI & Idle Personality

    @MainActor
    func testPhase3PetCompanion7AnimationsAStarFollowAndIdleBehavior() throws {
        let (catalog, clock, initialState) = try makeFixture()
        var state = initialState

        // 1. Verify all 4 pets x all 7 PetAnimationStates load uniform 192x192 frames
        for pet in catalog.pets {
            for animState in PetAnimationState.allCases {
                let frames = FarmArtCatalog.petAnimationFrames(petId: pet.id, state: animState)
                XCTAssertEqual(frames.count, animState.frameCount, "Missing frames for \(pet.id)_\(animState)")
                for frame in frames {
                    XCTAssertEqual(frame.size(), CGSize(width: 192, height: 192))
                }
            }
        }

        let scene = FarmScene(size: CGSize(width: 393, height: 852))
        scene.sync(state: state, catalog: catalog, now: clock.now())
        let pet = try XCTUnwrap(scene.companionPetNode)
        XCTAssertEqual(pet.petId, "pet_corgi")

        // 2. Move Farmer across the yard -> Pet follows autonomously using throttled A* pathfinding!
        let startPetPos = pet.position
        let farTarget = scene.projection.gridToWorld(GridCoord(x: 17, y: 17))
        scene.setFarmerWorldPosition(farTarget)
        for _ in 0..<180 {
            scene.stepSimulation(deltaTime: 1.0 / 60.0)
        }
        let movedDist = hypot(pet.position.x - startPetPos.x, pet.position.y - startPetPos.y)
        let finalGap = hypot(pet.position.x - scene.farmerNode.position.x, pet.position.y - scene.farmerNode.position.y)
        XCTAssertGreaterThan(movedDist, 60.0, "Pet companion must actively follow the Farmer")
        XCTAssertLessThan(finalGap, 95.0, "Pet companion must catch up close to the Farmer")
        XCTAssertGreaterThan(finalGap, 26.0, "Pet companion must never stand directly on top of the Farmer")
        XCTAssertGreaterThan(pet.pathfindingCallCount, 0)
        XCTAssertLessThan(pet.pathfindingCallCount, 20, "A* pathfinding must be throttled for battery efficiency")

        // 3. Farmer stands still -> Pet naturally settles idle -> sitting -> sleeping!
        for _ in 0..<320 {
            scene.stepSimulation(deltaTime: 1.0 / 50.0)
        }
        XCTAssertTrue(pet.animationState == .sitting || pet.animationState == .sleeping, "Settled pet should sit or sleep calmly")

        // 4. Petting triggers joyful playing reaction!
        let petOutcome = try GameEngine.apply(.petCompanion(petId: "pet_corgi"), to: &state, catalog: catalog, now: clock.now()).get()
        scene.playEffects(for: petOutcome.events, state: state, catalog: catalog)
        XCTAssertEqual(pet.animationState, .playing)

        // 5. Deselecting companion removes PetCompanionNode cleanly from the scene
        _ = try GameEngine.apply(.deselectCompanionPet, to: &state, catalog: catalog, now: clock.now()).get()
        scene.sync(state: state, catalog: catalog, now: clock.now())
        XCTAssertNil(scene.companionPetNode)
    }

    // MARK: - Phase 7 & 10: Landscape Camera Framing, Follow Player, Dynamic Bounds & Env FX Toggle

    @MainActor
    func testPhase10LandscapeCameraFollowDynamicBoundsAndEnvToggle() throws {
        let (catalog, clock, initialState) = try makeFixture()
        var state = initialState
        let scene = FarmScene(size: CGSize(width: 852, height: 393))
        scene.sync(state: state, catalog: catalog, now: clock.now())

        // 1. Landscape framing uses wide scale tailored for iPhone & iPad Landscape
        XCTAssertEqual(scene.recommendedScale(for: CGSize(width: 852, height: 393)), 0.86, accuracy: 0.001)
        XCTAssertEqual(scene.recommendedScale(for: CGSize(width: 1180, height: 820)), 0.78, accuracy: 0.001)

        // 2. Camera Follow tracks Farmer smoothly and auto-pauses when player manually pans!
        scene.toggleCameraFollow()
        XCTAssertTrue(scene.isCameraFollowingPlayer)
        let targetPt = scene.projection.gridToWorld(GridCoord(x: 18, y: 18))
        scene.setFarmerWorldPosition(targetPt)
        for _ in 0..<60 { scene.stepSimulation(deltaTime: 1.0 / 60.0) }
        XCTAssertLessThan(hypot(scene.currentCameraPosition.x - targetPt.x, scene.currentCameraPosition.y - targetPt.y), 20.0)

        scene.panCamera(byViewDelta: CGPoint(x: 30, y: 10))
        XCTAssertFalse(scene.isCameraFollowingPlayer, "Manual pan must disable camera follow so gestures never fight")

        // 3. Unlocking a new Land Zone expands clamped camera bounds cleanly!
        state.player.level = 10
        state.player.coins = 5000
        let farEastPt = scene.projection.gridToWorld(GridCoord(x: 30, y: 10))
        let clampedBefore = scene.clampedCameraPosition(farEastPt)
        _ = try GameEngine.apply(.unlockLandZone(zoneId: "zone_east_meadow"), to: &state, catalog: catalog, now: clock.now()).get()
        scene.sync(state: state, catalog: catalog, now: clock.now())
        let clampedAfter = scene.clampedCameraPosition(farEastPt)
        XCTAssertGreaterThan(clampedAfter.x, clampedBefore.x, "Unlocking East Meadow must expand camera bounds")

        // 4. Environment Effects toggle cleanly hides/restores atmosphere & foreground wildlife
        scene.environmentEffectsEnabled = false
        XCTAssertTrue(scene.atmosphere.cameraOverlayNode.isHidden)
        scene.environmentEffectsEnabled = true
        XCTAssertFalse(scene.atmosphere.cameraOverlayNode.isHidden)

        // 5. All 7 weathers & 6 time-of-day states drive smooth real visual transitions
        XCTAssertEqual(FarmWeather.allCases.count, 7)
        XCTAssertEqual(FarmTimeOfDay.allCases.count, 6)
        scene.configureEnvironment(
            timeOfDay: .night,
            weather: .snowy,
            intensity: .medium,
            autoDayNight: false,
            autoWeather: false,
            weatherEffectsEnabled: true
        )
        for _ in 0..<75 { scene.stepSimulation(deltaTime: 1.0 / 30.0) }
        XCTAssertGreaterThan(scene.atmosphere.activeSnowParticleCount, 30)
        XCTAssertGreaterThan(scene.atmosphere.currentLanternGlowAlpha, 0.85)

        // 6. Starter village has ONLY 1 House (Farmhouse) + all 4 rotatable fence textures (including horizontal!)
        XCTAssertNotNil(scene.landmarkNodesByKey["farmhouse"])
        XCTAssertNil(scene.landmarkNodesByKey["storageBarn"], "Starter yard should only have 1 Farmhouse; players build extra structures")
        XCTAssertNil(scene.landmarkNodesByKey["marketStall"], "Starter yard should only have 1 Farmhouse; players build extra structures")

        var fenceTextures: [SKTexture] = []
        for rot in 0..<4 {
            let name = FarmArtCatalog.decorationSpriteName(decorationId: "deco_wood_fence", rotation: rot)
            XCTAssertEqual(name, "prop_fence_rot\(rot)")
            let tex = try XCTUnwrap(FarmArtCatalog.texture(named: name))
            XCTAssertEqual(tex.size(), CGSize(width: 256, height: 256))
            XCTAssertFalse(fenceTextures.contains(where: { $0 === tex }), "Fence rotation \(rot) must have distinct art")
            fenceTextures.append(tex)
        }
    }
}

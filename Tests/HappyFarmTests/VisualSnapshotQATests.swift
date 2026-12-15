import Foundation
import HappyFarmCore
import HappyFarmPersistence
import HappyFarmSpriteKit
import HappyFarmUI
import SpriteKit
import SwiftUI
import XCTest
@testable import HappyFarm

#if canImport(UIKit)
import UIKit
#endif

final class VisualSnapshotQATests: XCTestCase {
    @MainActor
    func testCaptureRichVillageSnapshotsAcrossIPhoneResolutions() throws {
        #if canImport(UIKit)
        let catalog = try GameCatalog.loadBundled()
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        let repo = InMemoryFarmRepository()

        // Populate a rich playable Level 6 farm showing all 4 crop stages, animated pens, and active factories
        var state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .vi)
        state.player.level = 6
        state.player.coins = 2500
        state.player.gems = 45
        state.storage.items["seed_wheat"] = 8
        state.storage.items["seed_carrot"] = 6
        state.storage.items["seed_corn"] = 5
        state.storage.items["crop_wheat"] = 12
        state.storage.items["crop_corn"] = 8
        state.storage.items["feed_chicken"] = 4

        let plotIds = Array(state.world.plots.keys)
        if plotIds.count >= 6 {
            state.world.plots[plotIds[0]]?.stage = .readyToHarvest(cropId: "wheat")
            state.world.plots[plotIds[1]]?.stage = .readyToHarvest(cropId: "carrot")
            state.world.plots[plotIds[2]]?.stage = .growing(cropId: "corn", plantedAt: clock.now().addingTimeInterval(-150), wateredAt: clock.now().addingTimeInterval(-140))
            state.world.plots[plotIds[3]]?.stage = .growing(cropId: "tomato", plantedAt: clock.now().addingTimeInterval(-600), wateredAt: clock.now().addingTimeInterval(-580))
            state.world.plots[plotIds[4]]?.stage = .planted(cropId: "wheat", plantedAt: clock.now())
            state.world.plots[plotIds[5]]?.stage = .emptySoil
        }

        _ = GameEngine.apply(.buildAnimalPen(animalId: "chicken", origin: GridCoord(x: 18, y: 12)), to: &state, catalog: catalog, now: clock.now())
        if let coopId = state.world.pens.keys.first {
            _ = GameEngine.apply(.buyAnimal(penId: coopId), to: &state, catalog: catalog, now: clock.now())
            _ = GameEngine.apply(.buyAnimal(penId: coopId), to: &state, catalog: catalog, now: clock.now())
            _ = GameEngine.apply(.feedAllHungryAnimals(penId: coopId), to: &state, catalog: catalog, now: clock.now())
        }

        _ = GameEngine.apply(.buildProductionBuilding(buildingId: "feed_mill", origin: GridCoord(x: 14, y: 16)), to: &state, catalog: catalog, now: clock.now())
        _ = GameEngine.apply(.buildProductionBuilding(buildingId: "bakery", origin: GridCoord(x: 17, y: 16)), to: &state, catalog: catalog, now: clock.now())
        if let millId = state.world.buildings.values.first(where: { $0.buildingId == "feed_mill" })?.id {
            _ = GameEngine.apply(.enqueueRecipe(buildingInstanceId: millId, recipeId: "recipe_flour"), to: &state, catalog: catalog, now: clock.now())
        }

        try repo.save(state, at: clock.now())
        let store = GameStore(catalog: catalog, repository: repo, clock: clock)

        let profiles: [(String, CGSize)] = [
            ("iPhoneSE", CGSize(width: 375, height: 667)),
            ("iPhone16Pro", CGSize(width: 393, height: 852)),
            ("iPhone16ProMax", CGSize(width: 430, height: 932)),
            ("iPadAir", CGSize(width: 820, height: 1180))
        ]

        for (label, size) in profiles {
            let skView = SKView(frame: CGRect(origin: .zero, size: size))
            let scene = FarmScene(size: size)
            scene.sync(state: store.state, catalog: catalog, now: clock.now())
            skView.presentScene(scene)
            skView.layoutIfNeeded()

            let renderer = UIGraphicsImageRenderer(size: size)
            let sceneSnapshot = renderer.image { _ in
                skView.drawHierarchy(in: skView.bounds, afterScreenUpdates: true)
            }
            XCTAssertGreaterThan(sceneSnapshot.size.width, 300)
            XCTAssertGreaterThan(sceneSnapshot.size.height, 600)

            let attachment = XCTAttachment(image: sceneSnapshot)
            attachment.name = "FarmScene_\(label)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        #endif
    }
}

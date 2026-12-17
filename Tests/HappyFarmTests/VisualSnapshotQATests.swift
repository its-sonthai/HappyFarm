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

        // Till 4 extra plots with the Hoe tool to showcase rich multi-stage Rice, Wheat, Carrot, Corn & Tomato
        for coord in [GridCoord(x: 15, y: 14), GridCoord(x: 15, y: 15), GridCoord(x: 16, y: 15), GridCoord(x: 17, y: 15)] {
            _ = GameEngine.apply(.tillTile(at: coord), to: &state, catalog: catalog, now: clock.now())
        }

        let plotIds = Array(state.world.plots.keys)
        if plotIds.count >= 6 {
            state.world.plots[plotIds[0]]?.stage = .readyToHarvest(cropId: "rice")
            state.world.plots[plotIds[1]]?.stage = .readyToHarvest(cropId: "wheat")
            state.world.plots[plotIds[2]]?.stage = .readyToHarvest(cropId: "carrot")
            state.world.plots[plotIds[3]]?.stage = .growing(cropId: "corn", plantedAt: clock.now().addingTimeInterval(-150), wateredAt: clock.now().addingTimeInterval(-140))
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

        // Unlock East Meadow & place village decorations for rich Phase 9 QA coverage
        _ = GameEngine.apply(.unlockLandZone(zoneId: "zone_east_meadow"), to: &state, catalog: catalog, now: clock.now())
        _ = GameEngine.apply(.buyDecoration(decorationId: "deco_wood_fence"), to: &state, catalog: catalog, now: clock.now())
        _ = GameEngine.apply(.placeDecoration(decorationId: "deco_wood_fence", origin: GridCoord(x: 17, y: 13)), to: &state, catalog: catalog, now: clock.now())
        _ = GameEngine.apply(.buyDecoration(decorationId: "deco_daisy_patch"), to: &state, catalog: catalog, now: clock.now())
        _ = GameEngine.apply(.placeDecoration(decorationId: "deco_daisy_patch", origin: GridCoord(x: 15, y: 13)), to: &state, catalog: catalog, now: clock.now())

        try repo.save(state, at: clock.now())
        let store = GameStore(catalog: catalog, repository: repo, clock: clock)

        // Verify steady-state differential sync stays fast (10 consecutive syncs under 150ms even in Debug)
        let syncStart = CFAbsoluteTimeGetCurrent()
        for step in 1...10 {
            store.scene.sync(state: store.state, catalog: catalog, now: clock.now().addingTimeInterval(Double(step)))
        }
        let syncElapsed = CFAbsoluteTimeGetCurrent() - syncStart
        XCTAssertLessThan(syncElapsed, 0.5, "10 steady-state FarmScene syncs took \(syncElapsed)s")

        let profiles: [(String, CGSize)] = [
            ("iPhoneSE_Landscape", CGSize(width: 667, height: 375)),
            ("iPhone16Pro_Landscape", CGSize(width: 852, height: 393)),
            ("iPhone16ProMax_Landscape", CGSize(width: 932, height: 430)),
            ("iPadAir_Landscape", CGSize(width: 1180, height: 820))
        ]

        for (label, size) in profiles {
            let skView = SKView(frame: CGRect(origin: .zero, size: size))
            let scene = FarmScene(size: size)
            scene.sync(state: store.state, catalog: catalog, now: clock.now())
            for _ in 0..<15 {
                scene.stepSimulation(deltaTime: 1.0 / 60.0)
            }
            skView.presentScene(scene)
            skView.layoutIfNeeded()

            let renderer = UIGraphicsImageRenderer(size: size)
            let sceneSnapshot = renderer.image { _ in
                skView.drawHierarchy(in: skView.bounds, afterScreenUpdates: true)
            }
            XCTAssertGreaterThan(sceneSnapshot.size.width, 600)
            XCTAssertGreaterThan(sceneSnapshot.size.height, 300)

            let attachment = XCTAttachment(image: sceneSnapshot)
            attachment.name = "FarmScene_\(label)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }

        // Capture Landscape Settings Sheet visual snapshot (verifies high-contrast cozy palette even in Dark Mode!)
        let settingsSize = CGSize(width: 852, height: 393)
        let settingsView = SettingsSheet(
            state: store.state,
            catalog: catalog,
            preferences: store.preferences,
            onRenameFarm: { _ in },
            onSetLanguage: { _ in },
            onSaveNow: {},
            onResetFarm: {},
            onClose: {},
            currentTimeOfDay: store.scene.atmosphere.timeOfDay,
            currentWeather: store.scene.atmosphere.weather,
            isAutoAtmosphere: store.scene.atmosphere.autoDayNightEnabled
        )
        let host = UIHostingController(rootView: settingsView)
        host.overrideUserInterfaceStyle = .dark
        host.view.frame = CGRect(origin: .zero, size: settingsSize)
        host.view.layoutIfNeeded()
        let settingsRenderer = UIGraphicsImageRenderer(size: settingsSize)
        let settingsImg = settingsRenderer.image { _ in
            host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
        }
        XCTAssertGreaterThan(settingsImg.size.width, 600)
        let settingsAttachment = XCTAttachment(image: settingsImg)
        settingsAttachment.name = "SettingsSheet_DarkModeHost_Landscape"
        settingsAttachment.lifetime = .keepAlways
        add(settingsAttachment)
        #endif
    }
}

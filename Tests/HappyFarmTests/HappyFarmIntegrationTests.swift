import AVFoundation
import Foundation
import HappyFarmCore
import HappyFarmMonetization
import HappyFarmPersistence
import HappyFarmSpriteKit
import HappyFarmUI
import XCTest
@testable import HappyFarm

@MainActor
private final class SpyNotificationScheduler: FarmNotificationScheduling {
    var backgroundScheduleCount = 0
    var foregroundClearCount = 0
    var lastEnabledFlag: Bool?

    func scheduleOnBackground(state: FarmState, catalog: GameCatalog, now: Date, enabled: Bool) {
        backgroundScheduleCount += 1
        lastEnabledFlag = enabled
    }

    func clearPendingOnForeground() {
        foregroundClearCount += 1
    }
}

final class HappyFarmIntegrationTests: XCTestCase {
    @MainActor
    func testGameStoreEndToEndFarmingLoopAndPersistence() throws {
        let catalog = try GameCatalog.loadBundled()
        let repo = InMemoryFarmRepository()
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))

        let store = GameStore(catalog: catalog, repository: repo, clock: clock)
        XCTAssertEqual(store.state.player.level, 1)
        XCTAssertEqual(store.state.world.plots.count, 2)
        XCTAssertEqual(store.state.world.availablePlotsToPlace, 4)

        // Till 4 more plots using the Hoe tool so we have 6 tilled soil plots total
        store.activeTool = .hoe
        for coord in [GridCoord(x: 16, y: 15), GridCoord(x: 17, y: 15), GridCoord(x: 18, y: 14), GridCoord(x: 18, y: 15)] {
            store.handleSceneInteraction(.tappedTile(coord))
        }
        XCTAssertEqual(store.state.world.plots.count, 6)
        XCTAssertEqual(store.state.world.availablePlotsToPlace, 0)

        // Buy 2 more Wheat seeds so we have 6 total
        XCTAssertNoThrow(try store.dispatch(.buySeed(cropId: "wheat", quantity: 2)).get())
        XCTAssertEqual(store.state.storage.quantity(of: "seed_wheat"), 6)

        // Sweep-plant Wheat across all 6 plots
        store.activeTool = .plant(cropId: "wheat")
        for plotId in store.state.world.plots.keys {
            store.handleSceneInteraction(.sweptPlot(plotId, tool: .plant(cropId: "wheat")))
        }
        XCTAssertEqual(store.state.storage.quantity(of: "seed_wheat"), 0)

        // Sweep-water all 6 plots
        store.activeTool = .water
        for plotId in store.state.world.plots.keys {
            store.handleSceneInteraction(.sweptPlot(plotId, tool: .water))
        }

        // Advance time 30 seconds and tick
        clock.advance(by: 30)
        store.tickNow()
        XCTAssertTrue(store.state.world.plots.values.allSatisfy { $0.stage == .readyToHarvest(cropId: "wheat") })

        // Sweep-harvest all 6 plots -> 12 Wheat in Silo
        store.activeTool = .harvest
        for plotId in store.state.world.plots.keys {
            store.handleSceneInteraction(.sweptPlot(plotId, tool: .harvest))
        }
        XCTAssertEqual(store.state.storage.quantity(of: "crop_wheat"), 12)
        XCTAssertTrue(store.state.world.plots.values.allSatisfy { $0.stage == .emptySoil })

        // Sell all 12 Wheat -> +60 Coins
        let coinsBeforeSell = store.state.player.coins
        XCTAssertNoThrow(try store.dispatch(.sellItemDirectly(itemId: "crop_wheat", quantity: 12)).get())
        XCTAssertEqual(store.state.player.coins, coinsBeforeSell + 60)

        // Persist and reload cleanly into a fresh GameStore
        store.persistNow()
        let reloadedStore = GameStore(catalog: catalog, repository: repo, clock: clock)
        XCTAssertEqual(reloadedStore.state, store.state)
    }

    @MainActor
    func testGameStoreAnimalAndProductionEndToEndChain() throws {
        let catalog = try GameCatalog.loadBundled()
        let repo = InMemoryFarmRepository()
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))

        // Bootstrap an already-progressed Level 3 state into repo
        var seedState = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .en)
        seedState.player.level = 3
        seedState.player.coins = 2000
        seedState.storage.items["crop_wheat"] = 6
        seedState.storage.items["crop_corn"] = 2
        try repo.save(seedState, at: clock.now())

        let store = GameStore(catalog: catalog, repository: repo, clock: clock)

        // Place Feed Mill, Chicken Coop, and Bakery via scene placement interaction
        store.activeTool = .placeProductionBuilding(buildingId: "feed_mill")
        store.handleSceneInteraction(.tappedTile(GridCoord(x: 14, y: 16)))
        XCTAssertEqual(store.activeTool, .inspect)

        store.activeTool = .placeAnimalPen(animalId: "chicken")
        store.handleSceneInteraction(.tappedTile(GridCoord(x: 18, y: 12)))
        XCTAssertEqual(store.activeTool, .inspect)

        store.activeTool = .placeProductionBuilding(buildingId: "bakery")
        store.handleSceneInteraction(.tappedTile(GridCoord(x: 17, y: 16)))

        let feedMillId = try XCTUnwrap(store.state.world.buildings.values.first { $0.buildingId == "feed_mill" }?.id)
        let bakeryId = try XCTUnwrap(store.state.world.buildings.values.first { $0.buildingId == "bakery" }?.id)
        let coopId = try XCTUnwrap(store.state.world.pens.values.first { $0.animalId == "chicken" }?.id)

        // Craft 3 Chicken Feed & 1 Flour at Feed Mill
        XCTAssertNoThrow(try store.dispatch(.enqueueRecipe(buildingInstanceId: feedMillId, recipeId: "recipe_feed_chicken")).get())
        XCTAssertNoThrow(try store.dispatch(.enqueueRecipe(buildingInstanceId: feedMillId, recipeId: "recipe_flour")).get())

        clock.advance(by: 120)
        store.tickNow()
        XCTAssertNoThrow(try store.dispatch(.collectProductionOutput(buildingInstanceId: feedMillId)).get())
        XCTAssertNoThrow(try store.dispatch(.collectProductionOutput(buildingInstanceId: feedMillId)).get())
        XCTAssertEqual(store.state.storage.quantity(of: "feed_chicken"), 3)
        XCTAssertEqual(store.state.storage.quantity(of: "good_flour"), 1)

        // Adopt a Chicken, feed it, wait 5 min, collect Egg
        XCTAssertNoThrow(try store.dispatch(.buyAnimal(penId: coopId)).get())
        XCTAssertNoThrow(try store.dispatch(.feedAllHungryAnimals(penId: coopId)).get())
        clock.advance(by: 300)
        store.tickNow()
        XCTAssertNoThrow(try store.dispatch(.collectAllAnimalProducts(penId: coopId)).get())
        XCTAssertEqual(store.state.storage.quantity(of: "prod_egg"), 1)

        // Craft second Flour & bake 1 Bread at Bakery
        XCTAssertNoThrow(try store.dispatch(.enqueueRecipe(buildingInstanceId: feedMillId, recipeId: "recipe_flour")).get())
        clock.advance(by: 60)
        XCTAssertNoThrow(try store.dispatch(.collectProductionOutput(buildingInstanceId: feedMillId)).get())
        XCTAssertNoThrow(try store.dispatch(.enqueueRecipe(buildingInstanceId: bakeryId, recipeId: "recipe_bread")).get())
        clock.advance(by: 180)
        XCTAssertNoThrow(try store.dispatch(.collectProductionOutput(buildingInstanceId: bakeryId)).get())
        XCTAssertEqual(store.state.storage.quantity(of: "good_bread"), 1)
    }

    @MainActor
    func testGameStoreOrdersQuestsDailyAndExpansionIntegration() throws {
        let catalog = try GameCatalog.loadBundled()
        let repo = InMemoryFarmRepository()
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))

        let store = GameStore(catalog: catalog, repository: repo, clock: clock)

        // Claim Day 1 Daily Reward
        XCTAssertNoThrow(try store.dispatch(.claimDailyReward).get())
        XCTAssertEqual(store.state.quests.dailyRewardStreak, 1)

        // Upgrade Silo (+20 -> 60)
        XCTAssertNoThrow(try store.dispatch(.upgradeStorage(bucket: .silo)).get())
        XCTAssertEqual(store.state.storage.siloCapacity, 60)

        // Tapping physical Order Board opens Market; tapping Storage Barn opens Storage; tapping Farmhouse opens Settings
        store.handleSceneInteraction(.tappedLandmark(.orderBoard))
        XCTAssertEqual(store.marketOpenSignal, 1)
        store.handleSceneInteraction(.tappedLandmark(.storageBarn))
        XCTAssertEqual(store.storageOpenSignal, 1)
        store.handleSceneInteraction(.tappedLandmark(.farmhouse))
        XCTAssertEqual(store.settingsOpenSignal, 1)
    }

    @MainActor
    func testPhase6OnboardingFiveStepProgressionAndSkip() throws {
        let catalog = try GameCatalog.loadBundled()
        let repo = InMemoryFarmRepository()
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        let suiteName = "happyfarm.test.ftue.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = GameStore(catalog: catalog, repository: repo, clock: clock, preferences: FarmPreferences(defaults: defaults))
        XCTAssertEqual(store.state.player.ftueStep, 0)
        XCTAssertTrue(OnboardingGuide.isActive(ftueStep: store.state.player.ftueStep))

        let plotId = try XCTUnwrap(store.state.world.plots.keys.first)

        // Step 0 -> 1: Plant Wheat
        XCTAssertNoThrow(try store.dispatch(.plantCrop(plotId: plotId, cropId: "wheat")).get())
        XCTAssertEqual(store.state.player.ftueStep, 1)

        // Step 1 -> 2: Water plot
        XCTAssertNoThrow(try store.dispatch(.waterPlot(plotId: plotId)).get())
        XCTAssertEqual(store.state.player.ftueStep, 2)

        // Step 2 -> 3: Harvest plot
        clock.advance(by: 30)
        XCTAssertNoThrow(try store.dispatch(.harvestPlot(plotId: plotId)).get())
        XCTAssertEqual(store.state.player.ftueStep, 3)

        // Step 3 -> 4: Sell item or claim quest
        XCTAssertNoThrow(try store.dispatch(.sellItemDirectly(itemId: "crop_wheat", quantity: 1)).get())
        XCTAssertEqual(store.state.player.ftueStep, 4)

        // Step 4 -> 5: Finish tutorial
        XCTAssertNoThrow(try store.dispatch(.advanceFTUE(step: OnboardingGuide.completedStep)).get())
        XCTAssertEqual(store.state.player.ftueStep, 5)
        XCTAssertFalse(OnboardingGuide.isActive(ftueStep: store.state.player.ftueStep))
    }

    @MainActor
    func testPhase6PreferencesAudioHapticsRenameAndReset() throws {
        let catalog = try GameCatalog.loadBundled()
        let repo = InMemoryFarmRepository()
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        let suiteName = "happyfarm.test.prefs.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let prefs = FarmPreferences(defaults: defaults)
        prefs.bgmVolume = 1.4 // clamps to 1.0
        prefs.sfxVolume = -0.3 // clamps to 0.0
        prefs.hapticsEnabled = false
        prefs.notificationsEnabled = false

        XCTAssertEqual(prefs.bgmVolume, 1.0, accuracy: 0.001)
        XCTAssertEqual(prefs.sfxVolume, 0.0, accuracy: 0.001)
        XCTAssertFalse(CozyHaptics.isEnabled)
        XCTAssertEqual(CozyAudioService.shared.bgmVolume, 1.0, accuracy: 0.001)
        XCTAssertEqual(CozyAudioService.shared.sfxVolume, 0.0, accuracy: 0.001)

        // Reload preferences from same UserDefaults suite
        let reloadedPrefs = FarmPreferences(defaults: defaults)
        XCTAssertEqual(reloadedPrefs.bgmVolume, 1.0, accuracy: 0.001)
        XCTAssertEqual(reloadedPrefs.sfxVolume, 0.0, accuracy: 0.001)
        XCTAssertFalse(reloadedPrefs.hapticsEnabled)
        XCTAssertFalse(reloadedPrefs.notificationsEnabled)

        // Restore haptics for clean state
        reloadedPrefs.hapticsEnabled = true
        XCTAssertTrue(CozyHaptics.isEnabled)

        // Rename farm, earn coins, then reset back to fresh starter farm preserving language
        let store = GameStore(catalog: catalog, repository: repo, clock: clock, preferences: reloadedPrefs)
        XCTAssertNoThrow(try store.dispatch(.setLanguage(.en)).get())
        XCTAssertNoThrow(try store.dispatch(.renameFarm("Sunny Clover Farm")).get())
        XCTAssertEqual(store.state.player.farmName, "Sunny Clover Farm")

        XCTAssertNoThrow(try store.dispatch(.claimDailyReward).get())
        XCTAssertEqual(store.state.quests.dailyRewardStreak, 1)

        store.resetFarm()
        XCTAssertEqual(store.state.player.farmName, "My Little Village")
        XCTAssertEqual(store.state.player.language, .en)
        XCTAssertEqual(store.state.player.level, 1)
        XCTAssertEqual(store.state.player.ftueStep, 0)
        XCTAssertEqual(store.state.quests.dailyRewardStreak, 0)
    }

    @MainActor
    func testPhase7SwiftDataOfflineReturnAutoSaveAndNotificationLifecycle() throws {
        let catalog = try GameCatalog.loadBundled()
        let repo = try SwiftDataFarmRepository(inMemory: true)
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        let spyScheduler = SpyNotificationScheduler()
        let suiteName = "happyfarm.test.phase7.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let prefs = FarmPreferences(defaults: defaults)

        let store = GameStore(
            catalog: catalog,
            repository: repo,
            clock: clock,
            preferences: prefs,
            notificationScheduler: spyScheduler
        )

        // Plant & water Carrot (120s), then background app -> triggers immediate persist & schedules notifications
        let plotId = try XCTUnwrap(store.state.world.plots.keys.first)
        XCTAssertNoThrow(try store.dispatch(.plantCrop(plotId: plotId, cropId: "carrot")).get())
        XCTAssertNoThrow(try store.dispatch(.waterPlot(plotId: plotId)).get())
        XCTAssertTrue(store.hasUnsavedChanges)

        store.onSceneEnteredBackground()
        XCTAssertFalse(store.hasUnsavedChanges)
        XCTAssertEqual(spyScheduler.backgroundScheduleCount, 1)
        XCTAssertEqual(spyScheduler.lastEnabledFlag, true)

        // Simulate 2 hours passing offline, then cold-launching a fresh GameStore from SwiftData
        clock.advance(by: 7_200)
        let reopenedStore = GameStore(
            catalog: catalog,
            repository: repo,
            clock: clock,
            preferences: prefs,
            notificationScheduler: spyScheduler
        )
        let summary = try XCTUnwrap(reopenedStore.offlineSummary)
        XCTAssertTrue(summary.hasNotableProgress)
        XCTAssertEqual(summary.maturedCropsCount, 1)
        XCTAssertEqual(reopenedStore.state.world.plots[plotId]?.stage, .readyToHarvest(cropId: "carrot"))

        reopenedStore.dismissOfflineSummary()
        XCTAssertNil(reopenedStore.offlineSummary)

        reopenedStore.onSceneBecameActive()
        XCTAssertEqual(spyScheduler.foregroundClearCount, 1)
    }

    @MainActor
    func testPhase8StoreKitPurchaseDeduplicationRestoreAndVoluntaryAdIntegration() async throws {
        let catalog = try GameCatalog.loadBundled()
        let repo = try SwiftDataFarmRepository(inMemory: true)
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        let mockBackend = MockStoreKitBackend()
        let storeManager = StoreKitManager(backend: mockBackend)
        let suiteName = "happyfarm.test.phase8.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = GameStore(
            catalog: catalog,
            repository: repo,
            clock: clock,
            preferences: FarmPreferences(defaults: defaults),
            storeManager: storeManager,
            rewardedAdService: MockRewardedAdService(outcome: .rewarded)
        )

        let coinsBefore = store.state.player.coins
        let gemsBefore = store.state.player.gems

        // Purchase Starter Pack via StoreKitManager -> automatically triggers verified receipt & persists
        let purchaseOutcome = await storeManager.purchase(.starterPack)
        guard case .purchased = purchaseOutcome else {
            return XCTFail("Expected Starter Pack purchase to succeed")
        }
        XCTAssertEqual(store.state.player.coins, coinsBefore + 1000)
        XCTAssertEqual(store.state.player.gems, gemsBefore + 80)
        XCTAssertEqual(store.state.storage.storedDecorations["deco_cozy_well"], 1)
        XCTAssertFalse(store.hasUnsavedChanges)

        // Restore Purchases replays Starter Pack receipt, which MUST NOT double-grant currency
        let restoreOutcome = await storeManager.restorePurchases()
        guard case .restored = restoreOutcome else {
            return XCTFail("Expected restore to return Starter Pack receipt")
        }
        XCTAssertEqual(store.state.player.coins, coinsBefore + 1000)
        XCTAssertEqual(store.state.player.gems, gemsBefore + 80)

        // Claim voluntary rewarded ad bonus
        _ = try store.dispatch(.claimRewardedAdBonus(kind: .cozyCoinsAndGem)).get()
        XCTAssertEqual(store.state.player.coins, coinsBefore + 1000 + MonetizationEngine.adCozyGiftCoins)
        XCTAssertEqual(store.state.player.gems, gemsBefore + 80 + MonetizationEngine.adCozyGiftGems)

        // Verify persisted safely in SwiftData
        let reloaded = try XCTUnwrap(try repo.load())
        XCTAssertEqual(reloaded.player.gems, store.state.player.gems)
        XCTAssertTrue(reloaded.monetization.ownedNonConsumableProductIds.contains(FarmProductID.starterPack.rawValue))
    }

    @MainActor
    func testPhase9ZeroRetainCycleOnGameStoreAndSceneDeallocation() throws {
        let catalog = try GameCatalog.loadBundled()
        let repo = InMemoryFarmRepository()
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        let suiteName = "happyfarm.test.phase9.leak.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        weak var weakStore: GameStore?
        weak var weakScene: FarmScene?
        weak var weakStoreManager: StoreKitManager?

        do {
            let storeManager = StoreKitManager(backend: MockStoreKitBackend())
            let store = GameStore(
                catalog: catalog,
                repository: repo,
                clock: clock,
                preferences: FarmPreferences(defaults: defaults),
                storeManager: storeManager
            )
            weakStore = store
            weakScene = store.scene
            weakStoreManager = storeManager

            store.tickNow()
            store.handleSceneInteraction(.tappedLandmark(.farmhouse))
            XCTAssertNotNil(weakStore)
            XCTAssertNotNil(weakScene)
            XCTAssertNotNil(weakStoreManager)
        }

        XCTAssertNil(weakStore, "GameStore must deallocate without retain cycles")
        XCTAssertNil(weakScene, "FarmScene must deallocate without retain cycles")
        XCTAssertNil(weakStoreManager, "StoreKitManager must deallocate without retain cycles")
    }

    @MainActor
    func testPhase10AppBundleComplianceAndPrivacyManifest() throws {
        let appBundle = Bundle(for: GameStore.self)

        // 1. Verify Apple Privacy Manifest is bundled and declares zero tracking
        let privacyURL = try XCTUnwrap(
            appBundle.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"),
            "PrivacyInfo.xcprivacy must be bundled inside HappyFarm.app"
        )
        let privacyData = try Data(contentsOf: privacyURL)
        let privacyPlist = try XCTUnwrap(
            PropertyListSerialization.propertyList(from: privacyData, format: nil) as? [String: Any]
        )
        XCTAssertEqual(privacyPlist["NSPrivacyTracking"] as? Bool, false)
        let accessedAPIs = privacyPlist["NSPrivacyAccessedAPITypes"] as? [[String: Any]] ?? []
        XCTAssertFalse(accessedAPIs.isEmpty)

        // 2. Verify Info.plist release version, export compliance & bilingual localizations
        let info = try XCTUnwrap(appBundle.infoDictionary)
        XCTAssertEqual(info["CFBundleShortVersionString"] as? String, "1.0.0")
        XCTAssertEqual(info["ITSAppUsesNonExemptEncryption"] as? Bool, false)
        let localizations = info["CFBundleLocalizations"] as? [String] ?? []
        XCTAssertTrue(localizations.contains("en"))
        XCTAssertTrue(localizations.contains("vi"))

        // 3. Verify Xcode testing StoreConfig.storekit is excluded from the app bundle
        XCTAssertNil(appBundle.url(forResource: "StoreConfig", withExtension: "storekit"))
    }

    // MARK: - Acceptance Test 7: Close and reopen verifies exact crop visual growth stage & production progress

    @MainActor
    func testAcceptanceTest7CloseAndReopenRestoresExactCropStageAndProductionProgress() throws {
        let catalog = try GameCatalog.loadBundled()
        let repo = try SwiftDataFarmRepository(inMemory: true)
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        let suiteName = "happyfarm.test.accept7.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let prefs = FarmPreferences(defaults: defaults)

        var seedState = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .en)
        seedState.player.level = 3
        seedState.player.coins = 2000
        seedState.storage.items["seed_carrot"] = 4
        seedState.storage.items["crop_wheat"] = 6
        try repo.save(seedState, at: clock.now())

        let store = GameStore(catalog: catalog, repository: repo, clock: clock, preferences: prefs)
        let plotIds = Array(store.state.world.plots.keys.prefix(2))
        let plotA = plotIds[0]
        let plotB = plotIds[1]

        // Plant & water 2 Carrots (120s growth) + build Feed Mill & enqueue 2 Flour (60s each)
        _ = try store.dispatch(.plantCrop(plotId: plotA, cropId: "carrot")).get()
        _ = try store.dispatch(.waterPlot(plotId: plotA)).get()
        _ = try store.dispatch(.plantCrop(plotId: plotB, cropId: "carrot")).get()
        _ = try store.dispatch(.waterPlot(plotId: plotB)).get()

        _ = try store.dispatch(.buildProductionBuilding(buildingId: "feed_mill", origin: GridCoord(x: 14, y: 16))).get()
        let millId = try XCTUnwrap(store.state.world.buildings.keys.first)
        _ = try store.dispatch(.enqueueRecipe(buildingInstanceId: millId, recipeId: "recipe_flour")).get()
        _ = try store.dispatch(.enqueueRecipe(buildingInstanceId: millId, recipeId: "recipe_flour")).get()

        // Close the app (background persist)
        store.onSceneEnteredBackground()

        // Reopen 72 seconds later -> Carrot at 60% = .growing stage; 1st Flour done (in tray), 2nd Flour 20% done!
        clock.advance(by: 72)
        let reopenedMid = GameStore(catalog: catalog, repository: repo, clock: clock, preferences: prefs)
        XCTAssertEqual(reopenedMid.scene.cropNodes[plotA]?.growthStage, .growing)
        XCTAssertEqual(reopenedMid.scene.cropNodes[plotA]?.activeCropSpriteCount, 1)
        XCTAssertEqual(reopenedMid.state.world.buildings[millId]?.completedOutputs.count, 1)
        XCTAssertEqual(reopenedMid.state.world.buildings[millId]?.queue.count, 1)

        // Close again and reopen 60 seconds later (132s total) -> both Carrots .readyForHarvest & both Flour completed!
        reopenedMid.onSceneEnteredBackground()
        clock.advance(by: 60)
        let reopenedDone = GameStore(catalog: catalog, repository: repo, clock: clock, preferences: prefs)
        XCTAssertEqual(reopenedDone.scene.cropNodes[plotA]?.growthStage, .readyForHarvest)
        XCTAssertEqual(reopenedDone.scene.cropNodes[plotB]?.growthStage, .readyForHarvest)
        XCTAssertEqual(reopenedDone.state.world.buildings[millId]?.completedOutputs.count, 2)
        XCTAssertTrue(reopenedDone.state.world.buildings[millId]?.queue.isEmpty ?? false)
    }

    @MainActor
    func testPolishProceduralAudioSynthesizesAllEffectsAndPastoralLoopClipFree() throws {
        let audio = CozyAudioService.shared

        for effect in CozySoundEffect.allCases {
            let buffer = try XCTUnwrap(
                audio.synthesizeEffectBuffer(for: effect),
                "Failed to synthesize SFX buffer for \(effect)"
            )
            XCTAssertGreaterThan(buffer.frameLength, 0)
            let channel = try XCTUnwrap(buffer.floatChannelData?[0])
            var maxAbs: Float = 0
            for idx in 0..<Int(buffer.frameLength) {
                let mag = abs(channel[idx])
                if mag > maxAbs { maxAbs = mag }
            }
            XCTAssertGreaterThan(maxAbs, 0.05, "SFX \(effect) must produce audible waveform")
            XCTAssertLessThanOrEqual(maxAbs, 1.0, "SFX \(effect) must never clip")
        }

        let bgm = try XCTUnwrap(audio.synthesizePastoralBGMBuffer())
        XCTAssertEqual(bgm.frameLength, 16 * 44_100)
        let bgmChannel = try XCTUnwrap(bgm.floatChannelData?[0])
        var bgmPeak: Float = 0
        for idx in stride(from: 0, to: Int(bgm.frameLength), by: 16) {
            let mag = abs(bgmChannel[idx])
            if mag > bgmPeak { bgmPeak = mag }
        }
        XCTAssertGreaterThan(bgmPeak, 0.05)
        XCTAssertLessThanOrEqual(bgmPeak, 1.0)
    }
}

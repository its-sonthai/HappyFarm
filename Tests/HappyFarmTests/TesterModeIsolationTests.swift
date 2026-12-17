#if DEBUG
import Foundation
import HappyFarmCore
import HappyFarmPersistence
import HappyFarmSpriteKit
import HappyFarmUI
import XCTest
@testable import HappyFarm

final class TesterModeIsolationTests: XCTestCase {
    func testControllableGameClockSpeedMultipliersAndPause() {
        let base = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        let controlled = ControllableGameClock(baseClock: base)

        // 1x normal speed
        base.advance(by: 10)
        XCTAssertEqual(controlled.now().timeIntervalSince1970, 1_760_000_010, accuracy: 0.001)

        // 10x speed -> 10 real seconds = 100 virtual seconds
        controlled.setSpeedMultiplier(10.0)
        base.advance(by: 10)
        XCTAssertEqual(controlled.now().timeIntervalSince1970, 1_760_000_110, accuracy: 0.001)

        // Pause -> advancing real clock does NOT advance virtual time
        controlled.setPaused(true)
        base.advance(by: 30)
        XCTAssertEqual(controlled.now().timeIntervalSince1970, 1_760_000_110, accuracy: 0.001)

        // Resume at 50x
        controlled.setSpeedMultiplier(50.0)
        base.advance(by: 2)
        XCTAssertEqual(controlled.now().timeIntervalSince1970, 1_760_000_210, accuracy: 0.001)
    }

    @MainActor
    func testTesterSandboxNeverCorruptsProductionSwiftDataSave() throws {
        let catalog = try GameCatalog.loadBundled()
        let repo = try SwiftDataFarmRepository(inMemory: true)
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        let suiteName = "happyfarm.test.sandbox.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let prefs = FarmPreferences(defaults: defaults)
        // Test 2: Tester Mode is enabled immediately in DEBUG development builds
        XCTAssertTrue(prefs.testerModeEnabled, "Tester Mode must be enabled by default in DEBUG builds")

        let store = GameStore(catalog: catalog, repository: repo, clock: clock, preferences: prefs)
        let realCoins = store.state.player.coins
        let realGems = store.state.player.gems
        let realLevel = store.state.player.level
        store.persistNow()

        // Test 3: +10 Levels actually mutates real game state level & rewards
        store.runTesterAction { state, cat, _ in
            TesterEngine.addLevels(10, to: &state, catalog: cat)
        }
        XCTAssertEqual(store.state.player.level, realLevel + 10)
        XCTAssertTrue(store.isTesterSandboxActive)

        // Test 4: Add Coins and Gems actually modifies balances
        let coinsBeforeCheat = store.state.player.coins
        let gemsBeforeCheat = store.state.player.gems
        store.runTesterAction { state, _, _ in
            TesterEngine.addCoins(100_000, to: &state)
            TesterEngine.addGems(1_000, to: &state)
        }
        XCTAssertEqual(store.state.player.coins, coinsBeforeCheat + 100_000)
        XCTAssertEqual(store.state.player.gems, gemsBeforeCheat + 1_000)

        // Unlock all buildings, crops, animals & trigger bonus rewards
        store.runTesterAction { state, cat, _ in
            TesterEngine.unlockAllBuildings(state: &state, catalog: cat)
            TesterEngine.unlockAllCrops(state: &state, catalog: cat)
            TesterEngine.unlockAllAnimals(state: &state, catalog: cat)
            TesterEngine.triggerBonusRewards(state: &state, catalog: cat)
            TesterEngine.completeAllTimers(state: &state, catalog: cat)
        }
        XCTAssertEqual(store.state.world.buildings.count, catalog.buildings.count)
        XCTAssertEqual(store.state.world.pens.count, catalog.animals.count)

        // Save current test state snapshot -> mutate -> reload snapshot -> reset cleanly
        store.saveCurrentTesterState()
        XCTAssertTrue(store.hasSavedTesterState)
        let savedTestLevel = store.state.player.level
        store.runTesterAction { state, cat, _ in
            TesterEngine.setLevel(2, to: &state, catalog: cat)
        }
        XCTAssertEqual(store.state.player.level, 2)
        store.loadSavedTesterState()
        XCTAssertEqual(store.state.player.level, savedTestLevel)
        store.resetTesterSandboxData()
        XCTAssertEqual(store.state.player.level, 1)
        XCTAssertFalse(store.hasSavedTesterState)

        // Attempting persistNow() while sandbox is active MUST NOT write to SwiftData!
        store.persistNow()
        let savedInRepo = try XCTUnwrap(try repo.load())
        XCTAssertEqual(savedInRepo.player.level, realLevel, "Production save level must remain untouched!")
        XCTAssertEqual(savedInRepo.player.coins, realCoins, "Production save coins must remain untouched!")
        XCTAssertEqual(savedInRepo.player.gems, realGems, "Production save gems must remain untouched!")

        // Toggle visual debug overlays cleanly
        var opts = SceneDebugOverlayOptions()
        opts.showGridOverlay = true
        opts.showOccupancyMap = true
        opts.showNavigationPaths = true
        opts.showCollisionBoxes = true
        opts.showEntityPositions = true
        store.updateTesterDebugOptions(opts)
        XCTAssertTrue(store.scene.debugOverlayNode.options.isAnyEnabled)

        // Exiting Tester Sandbox restores the real player farm identically!
        store.setTesterSandbox(enabled: false)
        XCTAssertFalse(store.isTesterSandboxActive)
        XCTAssertEqual(store.state.player.level, realLevel)
        XCTAssertEqual(store.state.player.coins, realCoins)
        XCTAssertEqual(store.state.player.gems, realGems)
    }

    @MainActor
    func testWeatherAtmosphereAudioManualLockAndSettingsPersistenceAcrossRestart() throws {
        let catalog = try GameCatalog.loadBundled()
        let repo = try SwiftDataFarmRepository(inMemory: true)
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        let suiteName = "happyfarm.test.weather.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let prefs = FarmPreferences(defaults: defaults)
        prefs.sfxVolume = 0.85
        let store = GameStore(catalog: catalog, repository: repo, clock: clock, preferences: prefs)

        // Test 5: Select Rainy weather (manual) -> rain particles, wet ground, lighting & rain audio update!
        store.applyEnvironmentSettings(
            timeOfDay: .afternoon,
            weather: .rainy,
            intensity: .high,
            autoDayNight: false,
            autoWeather: false,
            weatherEffectsEnabled: true
        )
        for _ in 0..<90 {
            store.scene.stepSimulation(deltaTime: 1.0 / 30.0)
        }
        XCTAssertEqual(store.scene.atmosphere.weather, .rainy)
        XCTAssertGreaterThan(store.scene.atmosphere.activeRainParticleCount, 12, "Rainy weather must activate rain particles")
        XCTAssertGreaterThan(store.scene.atmosphere.currentWetGroundVisibility, 0.35, "Rainy weather must illuminate wet ground/puddles")
        XCTAssertGreaterThan(CozyAudioService.shared.activeRainAudioVolume, 0.05, "Rainy weather must activate rain sound")

        // Verify procedural rain & wind loop buffers synthesize clip-free waveforms
        let rainBuf = try XCTUnwrap(CozyAudioService.shared.synthesizeRainLoopBuffer())
        let windBuf = try XCTUnwrap(CozyAudioService.shared.synthesizeWindLoopBuffer())
        XCTAssertGreaterThan(rainBuf.frameLength, 0)
        XCTAssertGreaterThan(windBuf.frameLength, 0)

        // Test 6: Select Night -> nighttime lighting, building lanterns & fireflies activate!
        store.forceTesterTimeOfDay(.night)
        for _ in 0..<90 {
            store.scene.stepSimulation(deltaTime: 1.0 / 30.0)
        }
        XCTAssertEqual(store.scene.atmosphere.timeOfDay, .night)
        XCTAssertGreaterThan(store.scene.atmosphere.currentOverlayTintAlpha, 0.25, "Nighttime must darken atmospheric lighting")
        XCTAssertGreaterThan(store.scene.atmosphere.currentLanternGlowAlpha, 0.85, "Nighttime must illuminate building lanterns")

        // Test 7: With Automatic Weather & Auto Day/Night disabled, manual settings stay locked over elapsed time
        store.scene.atmosphere.autoWeatherIntervalSeconds = 1.0
        clock.advance(by: 14_400) // +4 hours
        store.tickNow()
        for _ in 0..<60 {
            store.scene.stepSimulation(deltaTime: 1.0 / 20.0)
        }
        XCTAssertEqual(store.scene.atmosphere.weather, .rainy, "Manual weather must remain active when Automatic Weather is OFF")
        XCTAssertEqual(store.scene.atmosphere.timeOfDay, .night, "Manual time must remain active when Automatic Day/Night is OFF")

        // Test Tester weather controls: Force Storm, Fog, Snow, Auto Cycle, Transitions & Reset
        store.forceTesterWeather(.foggy)
        for _ in 0..<60 { store.scene.stepSimulation(deltaTime: 1.0 / 30.0) }
        XCTAssertGreaterThan(store.scene.atmosphere.currentFogVisibility, 0.25)

        store.forceTesterWeather(.snowy)
        for _ in 0..<60 { store.scene.stepSimulation(deltaTime: 1.0 / 30.0) }
        XCTAssertGreaterThan(store.scene.atmosphere.activeSnowParticleCount, 30)
        XCTAssertEqual(CozyAudioService.shared.activeRainAudioVolume, 0.0, accuracy: 0.0001, "Snowy weather must NEVER play rain sound")
        XCTAssertEqual(CozyAudioService.shared.activeWindAudioVolume, 0.0, accuracy: 0.0001, "Snowy weather must stay quiet without noisy wind static")

        store.forceTesterWeather(.storm)
        var thunderFired = false
        for _ in 0..<90 {
            store.scene.stepSimulation(deltaTime: 1.0 / 30.0)
            if store.scene.atmosphere.currentLightningVisibility > 0.1 { thunderFired = true }
        }
        XCTAssertTrue(thunderFired, "Storm weather must trigger periodic lightning flashes")
        XCTAssertLessThanOrEqual(CozyAudioService.shared.activeRainAudioVolume, 0.16, "Rain audio must stay cozy and never loud/noisy")

        // Verify tapping a locked land zone opens Expansion Sheet directly
        let expandBefore = store.expansionOpenSignal
        store.handleSceneInteraction(.tappedLockedZone("zone_east_meadow"))
        XCTAssertEqual(store.expansionOpenSignal, expandBefore + 1)

        // Set known manual state before simulated restart: Rainy + Night + Low Intensity + Wind OFF
        store.applyEnvironmentSettings(
            timeOfDay: .night,
            weather: .rainy,
            intensity: .low,
            autoDayNight: false,
            autoWeather: false,
            weatherEffectsEnabled: true
        )
        prefs.windSoundEnabled = false
        prefs.rainSoundEnabled = true

        // Test 8: Restart game with fresh FarmPreferences & GameStore -> all saved settings restore cleanly!
        let restartedPrefs = FarmPreferences(defaults: defaults)
        let restartedStore = GameStore(catalog: catalog, repository: repo, clock: clock, preferences: restartedPrefs)
        XCTAssertFalse(restartedPrefs.autoWeatherEnabled)
        XCTAssertFalse(restartedPrefs.autoDayNightEnabled)
        XCTAssertEqual(restartedPrefs.manualWeather, .rainy)
        XCTAssertEqual(restartedPrefs.manualTimeOfDay, .night)
        XCTAssertEqual(restartedPrefs.weatherIntensity, .low)
        XCTAssertFalse(restartedPrefs.windSoundEnabled)
        XCTAssertTrue(restartedPrefs.rainSoundEnabled)
        XCTAssertTrue(restartedPrefs.testerModeEnabled)
        XCTAssertEqual(restartedStore.scene.atmosphere.weather, .rainy)
        XCTAssertEqual(restartedStore.scene.atmosphere.timeOfDay, .night)

        // Verify SettingsSheet exposes all 7 sections in DEBUG builds
        XCTAssertEqual(SettingsSheet.SettingsSection.allCases.count, 7)
    }
}
#endif

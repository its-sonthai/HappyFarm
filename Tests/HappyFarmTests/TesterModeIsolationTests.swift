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

        let store = GameStore(catalog: catalog, repository: repo, clock: clock, preferences: FarmPreferences(defaults: defaults))
        let realCoins = store.state.player.coins
        let realLevel = store.state.player.level
        store.persistNow()

        // Run massive Tester Mode cheats (auto-enables isolated sandbox!)
        store.runTesterAction { state, cat, _ in
            TesterEngine.unlockAllContent(state: &state, catalog: cat)
            TesterEngine.addCoins(100_000, to: &state)
            TesterEngine.addGems(1_000, to: &state)
            TesterEngine.spawnAllAnimals(state: &state, catalog: cat)
            TesterEngine.completeAllTimers(state: &state, catalog: cat)
        }
        XCTAssertTrue(store.isTesterSandboxActive)
        XCTAssertEqual(store.state.player.level, 30)
        XCTAssertGreaterThan(store.state.player.coins, 100_000)

        // Attempting persistNow() while sandbox is active MUST NOT write to SwiftData!
        store.persistNow()
        let savedInRepo = try XCTUnwrap(try repo.load())
        XCTAssertEqual(savedInRepo.player.level, realLevel, "Production save level must remain untouched!")
        XCTAssertEqual(savedInRepo.player.coins, realCoins, "Production save coins must remain untouched!")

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
    }
}
#endif

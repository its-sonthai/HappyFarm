import Foundation
import XCTest
@testable import HappyFarmCore

final class AnimalEngineTests: XCTestCase {
    private var catalog: GameCatalog!
    private var clock: MutableTestClock!
    private var state: FarmState!

    override func setUpWithError() throws {
        catalog = try GameCatalog.loadBundled()
        clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .en)
    }

    func testBuildPenValidatesLevelCoinsAndDuplicate() throws {
        // Level 1 cannot build Chicken Coop (requires Lv 2)
        let locked = GameEngine.apply(.buildAnimalPen(animalId: "chicken", origin: GridCoord(x: 18, y: 12)), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(locked, .failure(.itemLocked(requiredLevel: 2)))

        state.player.level = 2
        state.player.coins = 100
        let tooPoor = GameEngine.apply(.buildAnimalPen(animalId: "chicken", origin: GridCoord(x: 18, y: 12)), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(tooPoor, .failure(.insufficientCoins(required: 150, available: 100)))

        state.player.coins = 500
        let outcome = try GameEngine.apply(.buildAnimalPen(animalId: "chicken", origin: GridCoord(x: 18, y: 12)), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.player.coins, 350)
        XCTAssertEqual(state.world.pens.count, 1)
        XCTAssertTrue(outcome.events.contains { if case .penBuilt(_, "chicken") = $0 { return true }; return false })

        // Cannot build a duplicate Chicken Coop
        let dup = GameEngine.apply(.buildAnimalPen(animalId: "chicken", origin: GridCoord(x: 18, y: 16)), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(dup, .failure(.alreadyBuilt("pen_chicken")))
    }

    func testFullAnimalLifecycleFeedProduceCollect() throws {
        state.player.level = 2
        state.player.coins = 500
        state.storage.items["feed_chicken"] = 3

        _ = try GameEngine.apply(.buildAnimalPen(animalId: "chicken", origin: GridCoord(x: 18, y: 12)), to: &state, catalog: catalog, now: clock.now()).get()
        let penId = try XCTUnwrap(state.world.pens.keys.first)

        // Buy 1 Chicken (80 Coins)
        _ = try GameEngine.apply(.buyAnimal(penId: penId), to: &state, catalog: catalog, now: clock.now()).get()
        let chickenId = try XCTUnwrap(state.world.pens[penId]?.animals.first?.id)
        XCTAssertEqual(state.world.pens[penId]?.animals.first?.status, .hungry)

        // Feed chicken -> .producing, consumes 1 feed_chicken
        _ = try GameEngine.apply(.feedAnimal(penId: penId, animalInstanceId: chickenId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.storage.quantity(of: "feed_chicken"), 2)
        if case .producing = state.world.pens[penId]?.animals.first?.status {
            // Expected
        } else {
            XCTFail("Expected chicken to enter .producing state")
        }

        // Cannot collect early
        clock.advance(by: 150)
        let early = GameEngine.apply(.collectAnimalProduct(penId: penId, animalInstanceId: chickenId), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(early, .failure(.animalNotReady))

        // Advance remaining 150s (total 300s = 5 min)
        clock.advance(by: 150)
        GameEngine.tick(state: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(state.world.pens[penId]?.animals.first?.status, .readyToCollect)

        // Collect Egg -> Barn +1 prod_egg, XP +12, Chicken returns to .hungry
        let xpBefore = state.player.xp
        _ = try GameEngine.apply(.collectAnimalProduct(penId: penId, animalInstanceId: chickenId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.storage.quantity(of: "prod_egg"), 1)
        XCTAssertEqual(state.player.xp, xpBefore + 12)
        XCTAssertEqual(state.world.pens[penId]?.animals.first?.status, .hungry)
    }

    func testFeedAllAndCollectAllRespectFeedAndBarnCapacity() throws {
        state.player.level = 2
        state.player.coins = 1000
        state.storage.items["feed_chicken"] = 2 // Only 2 feed bags for 3 chickens

        _ = try GameEngine.apply(.buildAnimalPen(animalId: "chicken", origin: GridCoord(x: 18, y: 12)), to: &state, catalog: catalog, now: clock.now()).get()
        let penId = try XCTUnwrap(state.world.pens.keys.first)

        for _ in 0..<3 {
            _ = try GameEngine.apply(.buyAnimal(penId: penId), to: &state, catalog: catalog, now: clock.now()).get()
        }

        // Tier 1 holds max 3 chickens
        let fourth = GameEngine.apply(.buyAnimal(penId: penId), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(fourth, .failure(.penFull(capacity: 3)))

        // Feed all -> feeds 2 out of 3 hungry chickens using available 2 feed bags
        _ = try GameEngine.apply(.feedAllHungryAnimals(penId: penId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.storage.quantity(of: "feed_chicken"), 0)
        let producingCount = state.world.pens[penId]?.animals.filter { if case .producing = $0.status { return true }; return false }.count
        XCTAssertEqual(producingCount, 2)

        // Advance 300s -> 2 ready to collect
        clock.advance(by: 300)
        GameEngine.tick(state: &state, catalog: catalog, now: clock.now())

        // Fill Barn to 40/40 -> collecting must fail safely without losing eggs!
        state.storage.items["good_bread"] = 40
        let fullBarn = GameEngine.apply(.collectAllAnimalProducts(penId: penId), to: &state, catalog: catalog, now: clock.now())
        XCTAssertEqual(fullBarn, .failure(.storageFull(bucket: .barn, needed: 1, available: 0)))

        // Free 1 slot -> collects 1 egg, leaves 1 egg ready on the second chicken
        state.storage.items["good_bread"] = 39
        _ = try GameEngine.apply(.collectAllAnimalProducts(penId: penId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.storage.quantity(of: "prod_egg"), 1)
        let stillReady = state.world.pens[penId]?.animals.filter { $0.status == .readyToCollect }.count
        XCTAssertEqual(stillReady, 1)
    }

    func testPenUpgradeAndMasterRancherPerkSpeedUpProduction() throws {
        state.player.level = 8
        state.player.coins = 2000
        _ = try GameEngine.apply(.buildAnimalPen(animalId: "chicken", origin: GridCoord(x: 18, y: 12)), to: &state, catalog: catalog, now: clock.now()).get()
        let penId = try XCTUnwrap(state.world.pens.keys.first)

        // Upgrade to Tier 2 (capacity 5, 0.92x speed)
        _ = try GameEngine.apply(.upgradeAnimalPen(penId: penId), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.world.pens[penId]?.tier, 2)

        let chickenDef = try XCTUnwrap(catalog.animal(id: "chicken"))
        let tier2Dur = AnimalEngine.effectiveProductionDuration(for: chickenDef, penTier: 2, perks: [])
        XCTAssertEqual(tier2Dur, 276) // 300 * 0.92

        let withPerkDur = AnimalEngine.effectiveProductionDuration(for: chickenDef, penTier: 2, perks: [.masterRancher])
        XCTAssertEqual(withPerkDur, 248) // round(300 * 0.92 * 0.90)
    }
}

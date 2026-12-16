import Foundation
import XCTest
@testable import HappyFarmCore

final class InitialFarmStateTests: XCTestCase {
    private var catalog: GameCatalog!

    override func setUpWithError() throws {
        catalog = try GameCatalog.loadBundled()
    }

    func testInitialFarmStateUsesCatalogDefaults() {
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        let state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .vi)

        XCTAssertEqual(state.schemaVersion, FarmState.currentSchemaVersion)
        XCTAssertEqual(state.player.level, 1)
        XCTAssertEqual(state.player.xp, 0)
        XCTAssertEqual(state.player.coins, catalog.world.startingCoins)
        XCTAssertEqual(state.player.gems, catalog.world.startingGems)
        XCTAssertEqual(state.world.plots.count, 2)
        XCTAssertEqual(state.world.availablePlotsToPlace, 4)
        XCTAssertEqual(state.world.plots.count + state.world.availablePlotsToPlace, 6)
        XCTAssertFalse(state.world.naturalObstacles.isEmpty)
        XCTAssertTrue(state.world.plots.values.allSatisfy { $0.stage == .emptySoil })
        XCTAssertEqual(state.storage.quantity(of: "seed_wheat"), 4)
        XCTAssertEqual(state.storage.quantity(of: "seed_carrot"), 2)
        XCTAssertEqual(state.storage.siloCapacity, 40)
        XCTAssertEqual(state.storage.barnCapacity, 40)
        XCTAssertEqual(state.quests.activeMainQuestId, "mq_01")
        XCTAssertEqual(state.quests.dailyMissions.count, 4)
    }

    func testFarmStateCodableRoundTrip() throws {
        let now = Date(timeIntervalSince1970: 1_760_000_000)
        let original = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: now, language: .en)

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let encoded = try encoder.encode(original)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(FarmState.self, from: encoded)

        XCTAssertEqual(original, decoded)
    }

    func testWorldLayoutPlacementValidation() {
        let now = Date(timeIntervalSince1970: 1_760_000_000)
        let state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: now)

        // Open space inside starter unlocked rect
        let openRect = GridRect(x: 18, y: 12, width: 2, height: 2)
        XCTAssertNoThrow(try WorldLayoutQueries.validatePlacement(rect: openRect, in: state, catalog: catalog).get())

        // Overlapping farmhouse landmark
        let farmhouseOverlap = GridRect(x: 10, y: 10, width: 2, height: 2)
        if case .failure(.tileOccupied) = WorldLayoutQueries.validatePlacement(rect: farmhouseOverlap, in: state, catalog: catalog) {
            // Expected
        } else {
            XCTFail("Expected tileOccupied error when overlapping farmhouse")
        }

        // Inside locked East Meadow zone
        let lockedRect = GridRect(x: 23, y: 12, width: 2, height: 2)
        if case .failure(.tileLocked) = WorldLayoutQueries.validatePlacement(rect: lockedRect, in: state, catalog: catalog) {
            // Expected
        } else {
            XCTFail("Expected tileLocked error for locked land zone")
        }

        // Outside 32x32 world bounds
        let outOfBounds = GridRect(x: 31, y: 31, width: 2, height: 2)
        if case .failure(.tileOutOfBounds) = WorldLayoutQueries.validatePlacement(rect: outOfBounds, in: state, catalog: catalog) {
            // Expected
        } else {
            XCTFail("Expected tileOutOfBounds error outside map boundaries")
        }
    }

    func testMutableTestClockAdvancesDeterministically() {
        let start = Date(timeIntervalSince1970: 1_760_000_000)
        let clock = MutableTestClock(initialDate: start)
        clock.advance(by: 125)
        XCTAssertEqual(clock.now(), start.addingTimeInterval(125))
    }
}

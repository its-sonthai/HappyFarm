import Foundation
import HappyFarmCore
import XCTest
@testable import HappyFarmPersistence

final class FarmPersistenceTests: XCTestCase {
    func testSaveEnvelopeRoundTripAndChecksumDetection() throws {
        let catalog = try GameCatalog.loadBundled()
        let now = Date(timeIntervalSince1970: 1_760_000_000)
        let state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: now)

        let envelope = try FarmSaveEnvelope.encode(state: state, at: now)
        let decoded = try envelope.decodeState()
        XCTAssertEqual(decoded, state)

        let tampered = FarmSaveEnvelope(
            schemaVersion: envelope.schemaVersion,
            savedAt: envelope.savedAt,
            payload: envelope.payload,
            checksum: envelope.checksum ^ 0xFF
        )
        XCTAssertThrowsError(try tampered.decodeState()) { error in
            XCTAssertEqual(error as? FarmPersistenceError, .checksumMismatch)
        }
    }

    func testInMemoryRepositorySaveLoadAndReset() throws {
        let catalog = try GameCatalog.loadBundled()
        let now = Date(timeIntervalSince1970: 1_760_000_000)
        var state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: now)
        let repo = InMemoryFarmRepository()

        XCTAssertNil(try repo.load())

        try repo.save(state, at: now)
        XCTAssertEqual(try repo.load(), state)

        state.player.coins += 500
        try repo.save(state, at: now.addingTimeInterval(10))
        XCTAssertEqual(try repo.load()?.player.coins, catalog.world.startingCoins + 500)

        try repo.reset()
        XCTAssertNil(try repo.load())
    }
}

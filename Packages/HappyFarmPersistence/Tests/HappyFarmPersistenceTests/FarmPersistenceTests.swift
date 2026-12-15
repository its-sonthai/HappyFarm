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

    func testFarmStateMigratorRejectsUnsupportedFutureSchemaVersion() throws {
        let catalog = try GameCatalog.loadBundled()
        let now = Date(timeIntervalSince1970: 1_760_000_000)
        let state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: now)
        let envelope = try FarmSaveEnvelope.encode(state: state, at: now)

        let futureEnvelope = FarmSaveEnvelope(
            schemaVersion: FarmState.currentSchemaVersion + 10,
            savedAt: now,
            payload: envelope.payload,
            checksum: envelope.checksum
        )
        XCTAssertThrowsError(try futureEnvelope.decodeState()) { error in
            XCTAssertEqual(
                error as? FarmPersistenceError,
                .unsupportedSchemaVersion(FarmState.currentSchemaVersion + 10)
            )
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

    #if canImport(SwiftData)
    func testSwiftDataRepositoryInMemorySaveLoadAndReset() throws {
        let catalog = try GameCatalog.loadBundled()
        let now = Date(timeIntervalSince1970: 1_760_000_000)
        var state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: now, language: .en)
        let repo = try SwiftDataFarmRepository(inMemory: true)

        XCTAssertNil(try repo.load())

        try repo.save(state, at: now)
        XCTAssertEqual(try repo.load(), state)

        state.player.coins += 350
        state.player.farmName = "Golden Meadow"
        try repo.save(state, at: now.addingTimeInterval(30))

        let reloaded = try XCTUnwrap(try repo.load())
        XCTAssertEqual(reloaded.player.coins, catalog.world.startingCoins + 350)
        XCTAssertEqual(reloaded.player.farmName, "Golden Meadow")

        try repo.reset()
        XCTAssertNil(try repo.load())
    }

    func testSwiftDataRepositoryOnDiskPersistenceAcrossInstances() throws {
        let catalog = try GameCatalog.loadBundled()
        let now = Date(timeIntervalSince1970: 1_760_000_000)
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("HappyFarmSwiftDataTest-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storeURL = tempDir.appendingPathComponent("farm.store")
        var state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: now, language: .vi)
        state.player.coins = 1234
        state.player.gems = 77

        do {
            let writerRepo = try SwiftDataFarmRepository(storeURL: storeURL)
            try writerRepo.save(state, at: now)
        }

        let readerRepo = try SwiftDataFarmRepository(storeURL: storeURL)
        let reloaded = try XCTUnwrap(try readerRepo.load())
        XCTAssertEqual(reloaded, state)
    }

    func testSwiftDataDualSlotRecoveryFromCorruptedPrimary() throws {
        let catalog = try GameCatalog.loadBundled()
        let now = Date(timeIntervalSince1970: 1_760_000_000)
        let repo = try SwiftDataFarmRepository(inMemory: true)

        // Save #1 -> primary = v1
        var v1 = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: now, language: .en)
        v1.player.coins = 500
        try repo.save(v1, at: now)

        // Save #2 -> backup = v1, primary = v2
        var v2 = v1
        v2.player.coins = 999
        try repo.save(v2, at: now.addingTimeInterval(60))

        // Corrupt primary payload -> must recover intact v1 from backup and self-heal primary
        try repo.corruptPrimaryPayloadForTesting()
        let recoveredFromPayloadCorruption = try XCTUnwrap(try repo.load())
        XCTAssertEqual(recoveredFromPayloadCorruption.player.coins, 500)

        // Save #3 -> backup = v1 (500), primary = v3 (1500); corrupt primary checksum -> recovers v1 (500)
        var v3 = v1
        v3.player.coins = 1500
        try repo.save(v3, at: now.addingTimeInterval(120))
        try repo.corruptPrimaryChecksumForTesting()

        let recoveredFromChecksumCorruption = try XCTUnwrap(try repo.load())
        XCTAssertEqual(recoveredFromChecksumCorruption.player.coins, 500)
    }

    func testSwiftDataRapid50SaveStressPreservesLatestAndBackupSlots() throws {
        let catalog = try GameCatalog.loadBundled()
        let baseDate = Date(timeIntervalSince1970: 1_760_000_000)
        let repo = try SwiftDataFarmRepository(inMemory: true)
        var state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: baseDate, language: .vi)

        for i in 1...50 {
            state.player.coins = i * 100
            try repo.save(state, at: baseDate.addingTimeInterval(Double(i)))
        }

        let latest = try XCTUnwrap(try repo.load())
        XCTAssertEqual(latest.player.coins, 5000)

        // Corrupting save #50 must immediately fall back to save #49 (4900 Coins)
        try repo.corruptPrimaryPayloadForTesting()
        let fallback = try XCTUnwrap(try repo.load())
        XCTAssertEqual(fallback.player.coins, 4900)
    }
    #endif
}

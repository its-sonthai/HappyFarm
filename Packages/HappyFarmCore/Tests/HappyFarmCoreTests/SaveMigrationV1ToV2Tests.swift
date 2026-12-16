import Foundation
import HappyFarmCore
import XCTest

/// Verifies that real v1 player save payloads (without `pets`, `terrainOverrides`, `naturalObstacles`,
/// `expansionMaterials`, or `decoration.rotation`) migrate cleanly to schema v2 without losing any progress!
final class SaveMigrationV1ToV2Tests: XCTestCase {
    func testLegacyV1SaveDecodesCleanlyPreservingAllPlayerProgress() throws {
        let catalog = try GameCatalog.loadBundled()
        let now = Date(timeIntervalSince1970: 1_760_000_000)

        // Build a real state, encode to JSON, then strip ALL v2 fields to simulate an exact legacy v1 save payload!
        var base = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: now, language: .vi, farmName: "Làng Cũ V1")
        base.player.level = 7
        base.player.coins = 4321
        base.player.gems = 88
        let deco = PlacedDecorationState(id: UUID(), decorationId: "deco_wood_fence", origin: GridCoord(x: 15, y: 15), rotation: 0)
        base.world.decorations[deco.id] = deco

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let fullData = try encoder.encode(base)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: fullData) as? [String: Any])

        // Strip v2 top-level & nested keys and set schemaVersion = 1
        json["schemaVersion"] = 1
        json.removeValue(forKey: "pets")
        if var world = json["world"] as? [String: Any] {
            world.removeValue(forKey: "terrainOverrides")
            world.removeValue(forKey: "naturalObstacles")
            world.removeValue(forKey: "expansionMaterials")
            if var decos = world["decorations"] as? [String: [String: Any]] {
                for (k, var d) in decos {
                    d.removeValue(forKey: "rotation")
                    decos[k] = d
                }
                world["decorations"] = decos
            }
            json["world"] = world
        }

        let legacyV1Data = try JSONSerialization.data(withJSONObject: json)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let migrated = try decoder.decode(FarmState.self, from: legacyV1Data)
        XCTAssertEqual(migrated.player.farmName, "Làng Cũ V1")
        XCTAssertEqual(migrated.player.level, 7)
        XCTAssertEqual(migrated.player.coins, 4321)
        XCTAssertEqual(migrated.player.gems, 88)
        XCTAssertEqual(migrated.world.plots.count, base.world.plots.count)
        XCTAssertEqual(migrated.world.decorations[deco.id]?.decorationId, "deco_wood_fence")
        XCTAssertEqual(migrated.world.decorations[deco.id]?.rotation, 0)
        XCTAssertEqual(migrated.pets.activePetId, "pet_corgi", "Legacy saves should automatically receive starter Corgi companion")
        XCTAssertTrue(migrated.world.terrainOverrides.isEmpty)
        XCTAssertEqual(migrated.world.expansionMaterials["wood"], 2)
    }
}

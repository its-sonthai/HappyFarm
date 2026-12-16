import Foundation
import HappyFarmCore
import XCTest

final class PetCompanionEngineTests: XCTestCase {
    func testAStarNavigatesAroundFarmhouseWithoutCornerCutting() throws {
        let catalog = try GameCatalog.loadBundled()
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        let state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .en)
        let blocked = GridPathfinder.solidBlockedTiles(in: state, catalog: catalog)
        let bounds = GridSize(width: catalog.world.gridWidth, height: catalog.world.gridHeight)

        // Farmhouse occupies (10..12, 10..12). Start directly north (11, 9), goal directly south (11, 13)!
        let start = GridCoord(x: 11, y: 9)
        let goal = GridCoord(x: 11, y: 13)
        let path = GridPathfinder.findPath(from: start, to: goal, blocked: blocked, bounds: bounds)

        XCTAssertFalse(path.isEmpty, "A* must find a detour around the Farmhouse")
        XCTAssertEqual(path.last, goal)

        // Verify ZERO path tiles step inside blocked rects
        for step in path {
            XCTAssertFalse(blocked.contains(step), "Path must never enter blocked tile \(step)")
        }
    }

    func testAdoptSwitchDeselectAndPetCompanionValidation() throws {
        let catalog = try GameCatalog.loadBundled()
        let clock = MutableTestClock(initialDate: Date(timeIntervalSince1970: 1_760_000_000))
        var state = InitialFarmStateFactory.makeInitialState(catalog: catalog, now: clock.now(), language: .en)

        // Starter state owns Corgi & has Corgi active
        XCTAssertEqual(catalog.pets.count, 4)
        XCTAssertEqual(state.pets.activePetId, "pet_corgi")
        XCTAssertTrue(state.pets.ownedPetIds.contains("pet_corgi"))

        // Kitten requires Level 2 -> blocked at Level 1
        let lockedRes = GameEngine.apply(.adoptPet(petId: "pet_kitten"), to: &state, catalog: catalog, now: clock.now())
        guard case .failure(.itemLocked(requiredLevel: 2)) = lockedRes else {
            return XCTFail("Expected Kitten adoption to require Level 2")
        }

        // Level up & fund coins -> adopt Kitten -> switches active companion cleanly (still strictly 1 active!)
        state.player.level = 2
        state.player.coins = 500
        let adoptOut = try GameEngine.apply(.adoptPet(petId: "pet_kitten"), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertTrue(adoptOut.events.contains(.petAdopted(petId: "pet_kitten")))
        XCTAssertEqual(state.pets.activePetId, "pet_kitten")
        XCTAssertEqual(state.pets.ownedPetIds, ["pet_corgi", "pet_kitten"])
        XCTAssertEqual(state.player.coins, 180)

        // Pet Mochi -> affection increments cleanly
        _ = try GameEngine.apply(.petCompanion(petId: "pet_kitten"), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.pets.affection(for: "pet_kitten"), 2)

        // Deselect companion -> activePetId becomes nil while preserving all owned pets
        _ = try GameEngine.apply(.deselectCompanionPet, to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertNil(state.pets.activePetId)
        XCTAssertEqual(state.pets.ownedPetIds, ["pet_corgi", "pet_kitten"])

        // Switch back to Corgi
        _ = try GameEngine.apply(.selectCompanionPet(petId: "pet_corgi"), to: &state, catalog: catalog, now: clock.now()).get()
        XCTAssertEqual(state.pets.activePetId, "pet_corgi")
    }
}

import CoreGraphics
import HappyFarmCore
import XCTest
@testable import HappyFarmSpriteKit

final class IsometricProjectionTests: XCTestCase {
    func testGridToWorldAndBackRoundTripAcrossEntireMap() {
        let projection = IsometricProjection(tileWidth: 96, tileHeight: 48)
        for y in 0..<32 {
            for x in 0..<32 {
                let coord = GridCoord(x: x, y: y)
                let worldPoint = projection.gridToWorld(coord)
                let recovered = projection.worldToGrid(worldPoint)
                XCTAssertEqual(recovered, coord, "Failed round-trip at (\(x), \(y))")
            }
        }
    }

    func testDepthSortingRendersFrontTilesOverBackTiles() {
        let projection = IsometricProjection()
        let backTile = GridCoord(x: 10, y: 10)
        let frontTile = GridCoord(x: 11, y: 11)

        XCTAssertLessThan(
            projection.zPosition(for: backTile, layer: .farmPlot),
            projection.zPosition(for: frontTile, layer: .farmPlot)
        )
        XCTAssertLessThan(
            projection.zPosition(for: frontTile, layer: .terrain),
            projection.zPosition(for: backTile, layer: .farmPlot)
        )
    }

    @MainActor
    func testAllBundledStorybookSpritesLoadCleanly() {
        let requiredSprites = [
            "ground_meadow",
            "landmark_farmhouse",
            "landmark_order_truck",
            "prop_oak_tree",
            "prop_apple_tree",
            "prop_wishing_well",
            "prop_fence_flowers",
            "char_girl",
            "char_boy",
            "pet_corgi",
            "pet_kitten",
            "plot_soil_dry",
            "plot_soil_watered",
            "building_feed_mill",
            "building_bakery",
            "building_dairy_factory",
            "building_juice_factory",
            "building_jam_factory",
            "crop_wheat", "crop_carrot", "crop_corn", "crop_potato", "crop_rice",
            "crop_tomato", "crop_strawberry", "crop_sunflower", "crop_watermelon", "crop_pumpkin",
            "animal_chicken", "animal_cow", "animal_duck", "animal_sheep", "animal_goat", "animal_pig",
            "ui_coin", "ui_gem", "ui_water_can", "ui_harvest_basket",
            "ui_seed_pouch", "ui_barn", "ui_chick", "ui_craft"
        ]

        for name in requiredSprites {
            let tex = FarmArtCatalog.texture(named: name)
            XCTAssertNotNil(tex, "Missing bundled sprite texture: \(name)")
            if let tex {
                XCTAssertGreaterThan(tex.size().width, 10, "Zero-width texture: \(name)")
                XCTAssertGreaterThan(tex.size().height, 10, "Zero-height texture: \(name)")
            }
        }
    }
}

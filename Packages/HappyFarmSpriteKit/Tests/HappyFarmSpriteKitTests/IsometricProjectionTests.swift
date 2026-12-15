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
    func testAll100BundledProductionSpritesLoadAtRetinaResolution() {
        let requiredSprites = [
            // Terrain, Paths, Landmarks & Environment
            "ground_meadow", "path_cobble_tile",
            "landmark_farmhouse", "landmark_order_truck", "landmark_storage_barn", "landmark_market_stall",
            "prop_oak_tree", "prop_apple_tree", "prop_wishing_well", "prop_fence_flowers",
            "prop_pond", "prop_rocks", "prop_berry_bush", "prop_wildflowers", "prop_locked_sign",
            // Chibi Villagers & Pets
            "char_girl", "char_boy", "pet_corgi", "pet_kitten",
            // Soil Stages
            "plot_soil_dry", "plot_soil_planted", "plot_soil_watered",
            // 6 Animal Enclosures
            "pen_chicken_coop", "pen_cow_pasture", "pen_duck_pond",
            "pen_sheep_pen", "pen_goat_meadow", "pen_pig_sty",
            // 5 Production Factories
            "building_feed_mill", "building_bakery", "building_dairy_factory",
            "building_juice_factory", "building_jam_factory",
            // 10 Mature Crops + 10 Growing Stages
            "crop_wheat", "crop_carrot", "crop_corn", "crop_potato", "crop_rice",
            "crop_tomato", "crop_strawberry", "crop_sunflower", "crop_watermelon", "crop_pumpkin",
            "crop_wheat_growing", "crop_carrot_growing", "crop_corn_growing", "crop_potato_growing", "crop_rice_growing",
            "crop_tomato_growing", "crop_strawberry_growing", "crop_sunflower_growing", "crop_watermelon_growing", "crop_pumpkin_growing",
            // 6 Animals x 3 Animation Frames (Idle, Walk, Eat)
            "animal_chicken", "animal_chicken_walk", "animal_chicken_eat",
            "animal_cow", "animal_cow_walk", "animal_cow_eat",
            "animal_duck", "animal_duck_walk", "animal_duck_eat",
            "animal_sheep", "animal_sheep_walk", "animal_sheep_eat",
            "animal_goat", "animal_goat_walk", "animal_goat_eat",
            "animal_pig", "animal_pig_walk", "animal_pig_eat",
            // 6 Animal Products + 6 Crafted Goods Icons
            "prod_egg", "prod_duck_egg", "prod_milk", "prod_goat_milk", "prod_wool", "prod_truffle",
            "good_flour", "good_bread", "good_cheese", "good_butter", "good_juice", "good_jam",
            // FX Particles + UI Icons
            "fx_droplet", "fx_sparkle", "fx_heart", "fx_puff",
            "ui_coin", "ui_gem", "ui_water_can", "ui_harvest_basket",
            "ui_seed_pouch", "ui_barn", "ui_chick", "ui_craft",
            "ui_lock", "ui_speedup", "ui_hammer", "ui_recenter", "ui_close"
        ]

        XCTAssertEqual(requiredSprites.count, 100)

        for name in requiredSprites {
            let tex = FarmArtCatalog.texture(named: name)
            XCTAssertNotNil(tex, "Missing bundled production sprite texture: \(name)")
            if let tex {
                XCTAssertGreaterThan(tex.size().width, 40, "Low-res/empty texture width: \(name)")
                XCTAssertGreaterThan(tex.size().height, 40, "Low-res/empty texture height: \(name)")
            }
        }
    }

    @MainActor
    func testArtCatalogCachesTexturesAndSwiftUIImagesAndClearsCleanly() {
        FarmArtCatalog.clearCaches()
        XCTAssertEqual(FarmArtCatalog.cachedTextureCount, 0)
        XCTAssertEqual(FarmArtCatalog.cachedSwiftUIImageCount, 0)

        let t1 = FarmArtCatalog.texture(named: "ui_coin")
        let t2 = FarmArtCatalog.texture(named: "ui_coin")
        XCTAssertNotNil(t1)
        XCTAssertTrue(t1 === t2)
        XCTAssertEqual(FarmArtCatalog.cachedTextureCount, 1)

        let img1 = FarmArtCatalog.swiftUIImage(named: "ui_gem")
        let img2 = FarmArtCatalog.swiftUIImage(named: "ui_gem")
        XCTAssertNotNil(img1)
        XCTAssertNotNil(img2)
        XCTAssertEqual(FarmArtCatalog.cachedSwiftUIImageCount, 1)

        FarmArtCatalog.clearCaches()
        XCTAssertEqual(FarmArtCatalog.cachedTextureCount, 0)
        XCTAssertEqual(FarmArtCatalog.cachedSwiftUIImageCount, 0)
    }
}

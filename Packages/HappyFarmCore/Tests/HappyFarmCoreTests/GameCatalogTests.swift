import Foundation
import XCTest
@testable import HappyFarmCore

final class GameCatalogTests: XCTestCase {
    private var catalog: GameCatalog!

    override func setUpWithError() throws {
        catalog = try GameCatalog.loadBundled()
    }

    func testBundledCatalogCountsMatchDesignSpec() {
        XCTAssertEqual(catalog.items.count, 52)
        XCTAssertEqual(catalog.crops.count, 10)
        XCTAssertEqual(catalog.animals.count, 6)
        XCTAssertEqual(catalog.buildings.count, 5)
        XCTAssertEqual(catalog.recipes.count, 26)
        XCTAssertEqual(catalog.levels.count, 30)
        XCTAssertEqual(catalog.mainQuests.count, 15)
        XCTAssertEqual(catalog.dailyMissionTemplates.count, 12)
        XCTAssertEqual(catalog.dailyRewards.count, 7)
        XCTAssertEqual(catalog.world.landZones.count, 6)
        XCTAssertEqual(catalog.world.decorations.count, 15)
    }

    func testCropsActiveVsIdleEconomyBalance() throws {
        let sortedCrops = catalog.crops.sorted { $0.growDurationSeconds < $1.growDurationSeconds }
        var previousCPM = Double.greatestFiniteMagnitude
        var previousNetProfit = 0

        for crop in sortedCrops {
            let harvestItem = try XCTUnwrap(catalog.item(id: crop.harvestItemId))
            let gross = harvestItem.baseSellPrice * crop.harvestYield
            let netProfit = gross - crop.seedCost
            let minutes = Double(crop.growDurationSeconds) / 60.0
            let cpm = Double(netProfit) / minutes

            XCTAssertGreaterThan(netProfit, 0, "Crop \(crop.id) must have positive profit")
            XCTAssertGreaterThan(netProfit, previousNetProfit, "Longer crop \(crop.id) should yield higher profit per harvest")
            XCTAssertLessThanOrEqual(cpm, previousCPM + 0.001, "Active-to-idle CPM curve should decrease smoothly at \(crop.id)")

            previousNetProfit = netProfit
            previousCPM = cpm
        }
    }

    func testAllProductionRecipesAddMeaningfulValue() throws {
        for recipe in catalog.recipes {
            let outputItem = try XCTUnwrap(catalog.item(id: recipe.output.itemId))
            let outputValue = Double(outputItem.baseSellPrice * recipe.output.quantity)
            let inputValue = try recipe.inputs.reduce(0.0) { partial, stack in
                let inputItem = try XCTUnwrap(catalog.item(id: stack.itemId))
                return partial + Double(inputItem.baseSellPrice * stack.quantity)
            }

            XCTAssertGreaterThan(inputValue, 0, "Recipe \(recipe.id) must have positive input value")
            let multiplier = outputValue / inputValue
            XCTAssertGreaterThanOrEqual(
                multiplier,
                1.45,
                "Recipe \(recipe.id) multiplier \(multiplier) is below 1.45x processing margin"
            )
        }
    }

    func testAllRequiredProductionChainsExist() {
        XCTAssertNotNil(catalog.recipe(id: "recipe_flour"))
        XCTAssertNotNil(catalog.recipe(id: "recipe_bread"))
        XCTAssertNotNil(catalog.recipe(id: "recipe_cheese"))
        XCTAssertNotNil(catalog.recipe(id: "recipe_strawberry_jam"))
        XCTAssertNotNil(catalog.recipe(id: "recipe_tomato_juice"))
        XCTAssertNotNil(catalog.recipe(id: "recipe_truffle_cheese"))
    }

    func testThirtyLevelCurveAndPlotProgression() {
        var previousXP = 0
        var totalPlots = catalog.world.startingPlots.count

        for index in 0..<catalog.levels.count {
            let def = catalog.levels[index]
            XCTAssertEqual(def.level, index + 1)
            totalPlots += def.additionalPlots

            if def.level < 30 {
                XCTAssertGreaterThan(def.xpRequiredForNext, previousXP, "XP curve must strictly increase at Lv \(def.level)")
                previousXP = def.xpRequiredForNext
            } else {
                XCTAssertEqual(def.xpRequiredForNext, 0)
                XCTAssertTrue(def.perks.contains(.villageMayor))
            }
        }

        XCTAssertEqual(totalPlots, 36, "Starter 6 plots + level unlocks should total 36 farm plots")
    }

    func testAnimalsHaveThreePenTiersAndPositiveMargin() throws {
        for animal in catalog.animals {
            XCTAssertEqual(animal.penTiers.count, 3, "Animal \(animal.id) should define 3 pen upgrade tiers")
            let product = try XCTUnwrap(catalog.item(id: animal.productItemId))
            let feed = try XCTUnwrap(catalog.item(id: animal.feedItemId))
            XCTAssertGreaterThan(product.baseSellPrice, feed.baseSellPrice, "Animal \(animal.id) product should exceed feed price")
        }
    }
}

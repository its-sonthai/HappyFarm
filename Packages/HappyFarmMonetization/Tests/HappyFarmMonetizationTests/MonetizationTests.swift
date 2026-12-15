import Foundation
import HappyFarmCore
import XCTest
@testable import HappyFarmMonetization

final class MonetizationTests: XCTestCase {
    func testAllStoreProductsHaveValidCatalogDecorationsAndPositiveRewards() throws {
        let catalog = try GameCatalog.loadBundled()
        XCTAssertEqual(StoreProductCatalog.allSpecs.count, FarmProductID.allCases.count)

        for spec in StoreProductCatalog.allSpecs {
            XCTAssertGreaterThan(spec.rewardCoins + spec.rewardGems + spec.rewardDecorationIds.count, 0)
            XCTAssertFalse(spec.fallbackDisplayPrice.isEmpty)
            for decoId in spec.rewardDecorationIds {
                XCTAssertNotNil(catalog.decoration(id: decoId), "Missing catalog decoration \(decoId) for \(spec.id)")
            }
        }
    }

    @MainActor
    func testStoreKitManagerLoadsPricesPurchasesAndRestoresWithMockBackend() async throws {
        let backend = MockStoreKitBackend(simulatedPrices: [.starterPack: "49.000 ₫"])
        let manager = StoreKitManager(backend: backend)

        var receivedReceipts: [VerifiedPurchaseReceipt] = []
        manager.onVerifiedReceipt = { receipt in
            receivedReceipts.append(receipt)
        }

        await manager.loadProducts()
        XCTAssertTrue(manager.isStoreLoaded)
        XCTAssertEqual(manager.displayPrice(for: .starterPack), "49.000 ₫")
        XCTAssertEqual(manager.displayPrice(for: .gemsHandful), "$0.99")

        // Successful purchase of Starter Pack
        let outcome = await manager.purchase(.starterPack)
        guard case .purchased(let receipt) = outcome else {
            return XCTFail("Expected .purchased outcome, got \(outcome)")
        }
        XCTAssertEqual(receipt.productId, .starterPack)
        XCTAssertEqual(receivedReceipts.count, 1)

        // Cancelled purchase does not emit receipt
        backend.nextPurchaseOutcome = .userCancelled
        let cancelOutcome = await manager.purchase(.gemsHandful)
        XCTAssertEqual(cancelOutcome, .userCancelled)
        XCTAssertEqual(receivedReceipts.count, 1)

        // Unverified StoreKit signature does not emit receipt
        backend.nextPurchaseOutcome = .verificationFailed
        let unverifiedOutcome = await manager.purchase(.gemsPouch)
        XCTAssertEqual(unverifiedOutcome, .verificationFailed)
        XCTAssertEqual(receivedReceipts.count, 1)

        // Restore non-consumables replays stored receipt cleanly
        backend.nextPurchaseOutcome = nil
        let restoreOutcome = await manager.restorePurchases()
        guard case .restored(let restored) = restoreOutcome else {
            return XCTFail("Expected .restored outcome, got \(restoreOutcome)")
        }
        XCTAssertEqual(restored.count, 1)
        XCTAssertEqual(restored.first?.productId, .starterPack)
    }

    func testMockRewardedAdServiceReturnsConfiguredOutcomes() async {
        let rewardedService = MockRewardedAdService(outcome: .rewarded)
        let ready = await rewardedService.isAdReady(for: .mysterySeedBox)
        let outcome = await rewardedService.showAd(for: .mysterySeedBox)
        XCTAssertTrue(ready)
        XCTAssertEqual(outcome, .rewarded)

        let unavailableService = MockRewardedAdService(outcome: .unavailable)
        let ready2 = await unavailableService.isAdReady(for: .speedUpTimer15Min)
        let outcome2 = await unavailableService.showAd(for: .speedUpTimer15Min)
        XCTAssertFalse(ready2)
        XCTAssertEqual(outcome2, .unavailable)
    }
}

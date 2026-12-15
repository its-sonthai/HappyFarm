import Foundation
import HappyFarmCore
import Observation
import StoreKit

@MainActor
public protocol StoreKitBackend: AnyObject {
    func fetchDisplayPrices(for productIds: [FarmProductID]) async -> [FarmProductID: String]
    func purchase(_ productId: FarmProductID) async -> PurchaseOutcome
    func restoreEntitlements() async -> RestoreOutcome
    func observeTransactionUpdates(onVerified: @escaping @MainActor (VerifiedPurchaseReceipt) -> Void) -> Task<Void, Never>
}

@MainActor
public final class LiveStoreKitBackend: StoreKitBackend {
    private var productsById: [FarmProductID: Product] = [:]

    public init() {}

    public func fetchDisplayPrices(for productIds: [FarmProductID]) async -> [FarmProductID: String] {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else {
            return [:]
        }
        let rawIds = productIds.map(\.rawValue)
        do {
            let loaded = try await Product.products(for: rawIds)
            var prices: [FarmProductID: String] = [:]
            for product in loaded {
                if let farmId = FarmProductID(rawValue: product.id) {
                    productsById[farmId] = product
                    prices[farmId] = product.displayPrice
                }
            }
            return prices
        } catch {
            return [:]
        }
    }

    public func purchase(_ productId: FarmProductID) async -> PurchaseOutcome {
        if productsById[productId] == nil {
            _ = await fetchDisplayPrices(for: [productId])
        }
        guard let product = productsById[productId] else {
            return .storeUnavailable
        }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    let receipt = VerifiedPurchaseReceipt(
                        productId: productId,
                        transactionId: String(transaction.id)
                    )
                    await transaction.finish()
                    return .purchased(receipt)
                case .unverified:
                    return .verificationFailed
                }
            case .userCancelled:
                return .userCancelled
            case .pending:
                return .pendingApproval
            @unknown default:
                return .failed("Unknown StoreKit purchase result.")
            }
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    public func restoreEntitlements() async -> RestoreOutcome {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else {
            return .nothingToRestore
        }
        do {
            try await AppStore.sync()
            var receipts: [VerifiedPurchaseReceipt] = []
            for await verification in Transaction.currentEntitlements {
                if case .verified(let transaction) = verification,
                   transaction.revocationDate == nil,
                   let farmId = FarmProductID(rawValue: transaction.productID) {
                    receipts.append(
                        VerifiedPurchaseReceipt(
                            productId: farmId,
                            transactionId: String(transaction.id)
                        )
                    )
                }
            }
            return receipts.isEmpty ? .nothingToRestore : .restored(receipts)
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    public func observeTransactionUpdates(
        onVerified: @escaping @MainActor (VerifiedPurchaseReceipt) -> Void
    ) -> Task<Void, Never> {
        Task { @MainActor in
            guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
            for await verification in Transaction.updates {
                guard case .verified(let transaction) = verification else { continue }
                if let farmId = FarmProductID(rawValue: transaction.productID) {
                    let receipt = VerifiedPurchaseReceipt(
                        productId: farmId,
                        transactionId: String(transaction.id)
                    )
                    onVerified(receipt)
                }
                await transaction.finish()
            }
        }
    }
}

@MainActor
public final class MockStoreKitBackend: StoreKitBackend {
    public var simulatedPrices: [FarmProductID: String]
    public var nextPurchaseOutcome: PurchaseOutcome?
    public var restorableReceipts: [VerifiedPurchaseReceipt]
    private var nextTransactionCounter: Int = 1000

    public init(
        simulatedPrices: [FarmProductID: String] = [:],
        nextPurchaseOutcome: PurchaseOutcome? = nil,
        restorableReceipts: [VerifiedPurchaseReceipt] = []
    ) {
        self.simulatedPrices = simulatedPrices
        self.nextPurchaseOutcome = nextPurchaseOutcome
        self.restorableReceipts = restorableReceipts
    }

    public func fetchDisplayPrices(for productIds: [FarmProductID]) async -> [FarmProductID: String] {
        var prices: [FarmProductID: String] = [:]
        for id in productIds {
            if let custom = simulatedPrices[id] {
                prices[id] = custom
            } else if let spec = StoreProductCatalog.spec(for: id) {
                prices[id] = spec.fallbackDisplayPrice
            }
        }
        return prices
    }

    public func purchase(_ productId: FarmProductID) async -> PurchaseOutcome {
        if let forced = nextPurchaseOutcome {
            return forced
        }
        nextTransactionCounter += 1
        let receipt = VerifiedPurchaseReceipt(
            productId: productId,
            transactionId: "mock_tx_\(productId.rawValue)_\(nextTransactionCounter)"
        )
        if StoreProductCatalog.spec(for: productId)?.isNonConsumable == true {
            restorableReceipts.append(receipt)
        }
        return .purchased(receipt)
    }

    public func restoreEntitlements() async -> RestoreOutcome {
        restorableReceipts.isEmpty ? .nothingToRestore : .restored(restorableReceipts)
    }

    public func observeTransactionUpdates(
        onVerified: @escaping @MainActor (VerifiedPurchaseReceipt) -> Void
    ) -> Task<Void, Never> {
        Task {}
    }
}

@MainActor
@Observable
public final class StoreKitManager {
    public private(set) var displayPrices: [FarmProductID: String] = [:]
    public private(set) var isStoreLoaded: Bool = false
    public private(set) var isBusy: Bool = false

    public var onVerifiedReceipt: (@MainActor (VerifiedPurchaseReceipt) -> Void)?

    private let backend: StoreKitBackend
    private var updatesTask: Task<Void, Never>?

    public init(backend: StoreKitBackend? = nil) {
        self.backend = backend ?? LiveStoreKitBackend()
    }

    public func displayPrice(for productId: FarmProductID) -> String {
        displayPrices[productId] ?? StoreProductCatalog.spec(for: productId)?.fallbackDisplayPrice ?? ""
    }

    public func start() {
        guard updatesTask == nil else { return }
        updatesTask = backend.observeTransactionUpdates { [weak self] receipt in
            self?.onVerifiedReceipt?(receipt)
        }
    }

    public func loadProducts() async {
        let fetched = await backend.fetchDisplayPrices(for: FarmProductID.allCases)
        displayPrices = fetched
        isStoreLoaded = !fetched.isEmpty
    }

    public func purchase(_ productId: FarmProductID) async -> PurchaseOutcome {
        guard !isBusy else { return .pendingApproval }
        isBusy = true
        defer { isBusy = false }

        let outcome = await backend.purchase(productId)
        if case .purchased(let receipt) = outcome {
            onVerifiedReceipt?(receipt)
        }
        return outcome
    }

    public func restorePurchases() async -> RestoreOutcome {
        guard !isBusy else { return .nothingToRestore }
        isBusy = true
        defer { isBusy = false }

        let outcome = await backend.restoreEntitlements()
        if case .restored(let receipts) = outcome {
            for receipt in receipts {
                onVerifiedReceipt?(receipt)
            }
        }
        return outcome
    }
}

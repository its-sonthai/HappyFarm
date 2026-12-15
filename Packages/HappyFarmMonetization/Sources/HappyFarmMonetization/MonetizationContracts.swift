import Foundation
import HappyFarmCore

public enum FarmProductID: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case starterPack = "com.happyfarm.iap.starter_pack"
    case gemsHandful = "com.happyfarm.iap.gems_50"
    case gemsPouch = "com.happyfarm.iap.gems_160"
    case gemsBasket = "com.happyfarm.iap.gems_420"
    case gemsChest = "com.happyfarm.iap.gems_1000"
    case springBlossomCosmetics = "com.happyfarm.iap.cosmetic_spring"
    case lanternFestivalCosmetics = "com.happyfarm.iap.cosmetic_lantern"

    public var id: String { rawValue }
}

public struct StoreProductSpec: Equatable, Hashable, Sendable, Identifiable {
    public let productId: FarmProductID
    public let title: LocalizedText
    public let subtitle: LocalizedText
    public let fallbackDisplayPrice: String
    public let isNonConsumable: Bool
    public let rewardCoins: Int
    public let rewardGems: Int
    public let rewardDecorationIds: [String]
    public let artName: String

    public var id: String { productId.rawValue }

    public init(
        productId: FarmProductID,
        title: LocalizedText,
        subtitle: LocalizedText,
        fallbackDisplayPrice: String,
        isNonConsumable: Bool,
        rewardCoins: Int,
        rewardGems: Int,
        rewardDecorationIds: [String],
        artName: String
    ) {
        self.productId = productId
        self.title = title
        self.subtitle = subtitle
        self.fallbackDisplayPrice = fallbackDisplayPrice
        self.isNonConsumable = isNonConsumable
        self.rewardCoins = rewardCoins
        self.rewardGems = rewardGems
        self.rewardDecorationIds = rewardDecorationIds
        self.artName = artName
    }
}

public enum StoreProductCatalog {
    public static let allSpecs: [StoreProductSpec] = [
        StoreProductSpec(
            productId: .starterPack,
            title: LocalizedText(en: "Cozy Starter Pack", vi: "Gói Khởi Đầu Ấm Áp"),
            subtitle: LocalizedText(en: "1,000 Coins + 80 Gems + Wishing Well (One-time)", vi: "1.000 Xu + 80 Gems + Giếng Cổ (Mua 1 lần)"),
            fallbackDisplayPrice: "$1.99",
            isNonConsumable: true,
            rewardCoins: 1000,
            rewardGems: 80,
            rewardDecorationIds: ["deco_cozy_well"],
            artName: "landmark_farmhouse"
        ),
        StoreProductSpec(
            productId: .gemsHandful,
            title: LocalizedText(en: "Handful of Gems", vi: "Túi Kim Cương Nhỏ"),
            subtitle: LocalizedText(en: "50 Sparkly Gems", vi: "50 Kim Cương lấp lánh"),
            fallbackDisplayPrice: "$0.99",
            isNonConsumable: false,
            rewardCoins: 0,
            rewardGems: 50,
            rewardDecorationIds: [],
            artName: "ui_gem"
        ),
        StoreProductSpec(
            productId: .gemsPouch,
            title: LocalizedText(en: "Pouch of Gems", vi: "Bao Kim Cương"),
            subtitle: LocalizedText(en: "160 Gems (+10 bonus)", vi: "160 Kim Cương (+10 tặng thêm)"),
            fallbackDisplayPrice: "$2.99",
            isNonConsumable: false,
            rewardCoins: 0,
            rewardGems: 160,
            rewardDecorationIds: [],
            artName: "ui_gem"
        ),
        StoreProductSpec(
            productId: .gemsBasket,
            title: LocalizedText(en: "Basket of Gems", vi: "Giỏ Kim Cương"),
            subtitle: LocalizedText(en: "420 Gems (Popular value)", vi: "420 Kim Cương (Ưa chuộng)"),
            fallbackDisplayPrice: "$6.99",
            isNonConsumable: false,
            rewardCoins: 0,
            rewardGems: 420,
            rewardDecorationIds: [],
            artName: "ui_gem"
        ),
        StoreProductSpec(
            productId: .gemsChest,
            title: LocalizedText(en: "Village Gem Chest", vi: "Rương Kim Cương Làng"),
            subtitle: LocalizedText(en: "1,000 Gems (Best value)", vi: "1.000 Kim Cương (Tiết kiệm nhất)"),
            fallbackDisplayPrice: "$14.99",
            isNonConsumable: false,
            rewardCoins: 0,
            rewardGems: 1000,
            rewardDecorationIds: [],
            artName: "ui_gem"
        ),
        StoreProductSpec(
            productId: .springBlossomCosmetics,
            title: LocalizedText(en: "Spring Blossom Decor Set", vi: "Bộ Trang Trí Vườn Xuân"),
            subtitle: LocalizedText(en: "Flower Arch + Oak Bench + Garden Tea Table + 40 Gems", vi: "Vòm Hoa + Ghế Gỗ + Bàn Trà + 40 Gems"),
            fallbackDisplayPrice: "$2.99",
            isNonConsumable: true,
            rewardCoins: 0,
            rewardGems: 40,
            rewardDecorationIds: ["deco_flower_arch", "deco_garden_bench", "deco_cozy_cafe"],
            artName: "prop_berry_bush"
        ),
        StoreProductSpec(
            productId: .lanternFestivalCosmetics,
            title: LocalizedText(en: "Lantern Festival Decor Set", vi: "Bộ Trang Trí Lễ Hội Đèn Lồng"),
            subtitle: LocalizedText(en: "2 Festival Lanterns + Wooden Footbridge + 60 Gems", vi: "2 Đèn Lồng + Cầu Gỗ Nhỏ + 60 Gems"),
            fallbackDisplayPrice: "$3.99",
            isNonConsumable: true,
            rewardCoins: 0,
            rewardGems: 60,
            rewardDecorationIds: ["deco_lantern_post", "deco_lantern_post", "deco_pond_bridge"],
            artName: "prop_wishing_well"
        )
    ]

    public static func spec(for productId: FarmProductID) -> StoreProductSpec? {
        allSpecs.first { $0.productId == productId }
    }

    public static func spec(rawProductId: String) -> StoreProductSpec? {
        guard let id = FarmProductID(rawValue: rawProductId) else { return nil }
        return spec(for: id)
    }
}

public struct VerifiedPurchaseReceipt: Equatable, Sendable {
    public let productId: FarmProductID
    public let transactionId: String

    public init(productId: FarmProductID, transactionId: String) {
        self.productId = productId
        self.transactionId = transactionId
    }
}

public enum PurchaseOutcome: Equatable, Sendable {
    case purchased(VerifiedPurchaseReceipt)
    case userCancelled
    case pendingApproval
    case storeUnavailable
    case verificationFailed
    case failed(String)
}

public enum RestoreOutcome: Equatable, Sendable {
    case restored([VerifiedPurchaseReceipt])
    case nothingToRestore
    case failed(String)
}

public enum RewardedAdPlacement: String, CaseIterable, Codable, Sendable {
    case speedUpTimer15Min
    case doubleDailyReward
    case mysterySeedBox
}

public enum AdRewardOutcome: Equatable, Sendable {
    case rewarded
    case dismissedWithoutReward
    case unavailable
}

public protocol RewardedAdService: Sendable {
    func isAdReady(for placement: RewardedAdPlacement) async -> Bool
    func showAd(for placement: RewardedAdPlacement) async -> AdRewardOutcome
}

public struct MockRewardedAdService: RewardedAdService, Sendable {
    public let outcome: AdRewardOutcome

    public init(outcome: AdRewardOutcome = .rewarded) {
        self.outcome = outcome
    }

    public func isAdReady(for placement: RewardedAdPlacement) async -> Bool {
        outcome != .unavailable
    }

    public func showAd(for placement: RewardedAdPlacement) async -> AdRewardOutcome {
        outcome
    }
}

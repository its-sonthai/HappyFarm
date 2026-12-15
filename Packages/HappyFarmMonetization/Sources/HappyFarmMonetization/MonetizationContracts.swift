import Foundation
import HappyFarmCore

public enum FarmProductID: String, CaseIterable, Codable, Sendable {
    case starterPack = "com.happyfarm.iap.starter_pack"
    case gemsHandful = "com.happyfarm.iap.gems_50"
    case gemsPouch = "com.happyfarm.iap.gems_160"
    case gemsBasket = "com.happyfarm.iap.gems_420"
    case gemsChest = "com.happyfarm.iap.gems_1000"
    case springBlossomCosmetics = "com.happyfarm.iap.cosmetic_spring"
    case lanternFestivalCosmetics = "com.happyfarm.iap.cosmetic_lantern"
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

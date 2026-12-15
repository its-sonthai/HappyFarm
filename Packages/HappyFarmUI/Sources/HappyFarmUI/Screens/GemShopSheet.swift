import HappyFarmCore
import HappyFarmMonetization
import HappyFarmSpriteKit
import SwiftUI

public struct GemShopSheet: View {
    public let state: FarmState
    public let now: Date
    public let storeManager: StoreKitManager
    public let onPurchaseProduct: (FarmProductID) -> Void
    public let onRestorePurchases: () -> Void
    public let onWatchRewardedAd: (RewardedAdBonusKind) -> Void
    public let onClose: () -> Void

    public init(
        state: FarmState,
        now: Date,
        storeManager: StoreKitManager,
        onPurchaseProduct: @escaping (FarmProductID) -> Void,
        onRestorePurchases: @escaping () -> Void,
        onWatchRewardedAd: @escaping (RewardedAdBonusKind) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.state = state
        self.now = now
        self.storeManager = storeManager
        self.onPurchaseProduct = onPurchaseProduct
        self.onRestorePurchases = onRestorePurchases
        self.onWatchRewardedAd = onWatchRewardedAd
        self.onClose = onClose
    }

    private var language: AppLanguage { state.player.language }
    private var remainingAds: Int { MonetizationEngine.remainingDailyAds(in: state, now: now) }

    private var starterSpec: StoreProductSpec? {
        StoreProductCatalog.spec(for: .starterPack)
    }

    private var gemPackSpecs: [StoreProductSpec] {
        StoreProductCatalog.allSpecs.filter { !$0.isNonConsumable }
    }

    private var cosmeticBundleSpecs: [StoreProductSpec] {
        StoreProductCatalog.allSpecs.filter { $0.isNonConsumable && $0.productId != .starterPack }
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    voluntaryBonusSection

                    if let starter = starterSpec {
                        starterHeroCard(spec: starter)
                    }

                    sectionHeader(language == .vi ? "Gói Kim Cương (Tùy Chọn)" : "Sparkly Gem Packs (Optional)")
                    ForEach(gemPackSpecs) { spec in
                        productRow(spec: spec, palette: .gemViolet)
                    }

                    sectionHeader(language == .vi ? "Bộ Trang Trí Đặc Biệt" : "Cozy Cosmetic Bundles")
                    ForEach(cosmeticBundleSpecs) { spec in
                        productRow(spec: spec, palette: .honeyAmber)
                    }

                    restoreFooter
                }
                .padding()
            }
            .background(Color(hex: "#FBF1D9").ignoresSafeArea())
            .navigationTitle(language == .vi ? "Cửa Hàng Làng Ấm Áp" : "Cozy Village Boutique")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language == .vi ? "Đóng" : "Close") { onClose() }
                        .foregroundStyle(CozyTheme.espressoOutline)
                }
                ToolbarItem(placement: .principal) {
                    CozyResourcePill(artName: "ui_gem", value: "\(state.player.gems)")
                }
            }
        }
    }

    private func sectionHeader(_ text: String) -> some View {
        HStack {
            Text(text)
                .font(.system(size: 14, weight: .heavy, design: .rounded))
                .foregroundStyle(CozyTheme.espressoOutline)
            Spacer()
        }
        .padding(.top, 4)
    }

    private var voluntaryBonusSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                FarmArtImage(name: "fx_sparkle", size: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(language == .vi ? "Quà Hỗ Trợ Tự Nguyện" : "Voluntary Cozy Gifts")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline)
                    Text(
                        language == .vi
                            ? "100% tự nguyện • Không bao giờ ép xem quảng cáo (Còn \(remainingAds)/\(MonetizationEngine.maxRewardedAdsPerDay) lượt hôm nay)"
                            : "100% optional • Never forced (\(remainingAds)/\(MonetizationEngine.maxRewardedAdsPerDay) gifts left today)"
                    )
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(CozyTheme.leafGreen)
                }
                Spacer()
            }

            HStack(spacing: 8) {
                CozyGlossyActionButton(
                    title: language == .vi ? "+120 Xu & +1 Gem" : "+120 Coins & +1 Gem",
                    palette: .leafGreen,
                    enabled: remainingAds > 0 && !storeManager.isBusy
                ) {
                    onWatchRewardedAd(.cozyCoinsAndGem)
                }

                Spacer()

                CozyGlossyActionButton(
                    title: language == .vi ? "+3 Hạt Giống" : "+3 Mystery Seeds",
                    palette: .skyBlue,
                    enabled: remainingAds > 0 && !storeManager.isBusy
                ) {
                    onWatchRewardedAd(.mysterySeedBox)
                }
            }
        }
        .padding(14)
        .background(Color(hex: "#FFFBF0"))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(CozyTheme.leafGreen.opacity(0.75), lineWidth: 2))
    }

    private func starterHeroCard(spec: StoreProductSpec) -> some View {
        let isOwned = state.monetization.ownedNonConsumableProductIds.contains(spec.productId.rawValue)

        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(hex: "#F6E2B3"))
                    .frame(width: 62, height: 62)
                FarmArtImage(name: spec.artName, size: 52)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(spec.title.text(for: language))
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline)
                Text(spec.subtitle.text(for: language))
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.75))
            }

            Spacer()

            if isOwned {
                Text(language == .vi ? "Đã sở hữu" : "Owned")
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(CozyTheme.leafGreen)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(CozyTheme.leafGreen.opacity(0.16))
                    .clipShape(Capsule())
            } else {
                CozyGlossyActionButton(
                    title: storeManager.displayPrice(for: spec.productId),
                    palette: .honeyAmber,
                    enabled: !storeManager.isBusy
                ) {
                    onPurchaseProduct(spec.productId)
                }
            }
        }
        .padding(14)
        .background(Color(hex: "#FFF4CC"))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(CozyTheme.honeyAmber, lineWidth: 2.4))
    }

    private func productRow(spec: StoreProductSpec, palette: GlossyButtonPalette) -> some View {
        let isOwned = spec.isNonConsumable && state.monetization.ownedNonConsumableProductIds.contains(spec.productId.rawValue)

        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(hex: "#F4E2BC"))
                    .frame(width: 50, height: 50)
                FarmArtImage(name: spec.artName, size: 38)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(spec.title.text(for: language))
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline)
                Text(spec.subtitle.text(for: language))
                    .font(.system(size: 11.5, weight: .medium, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.72))
            }

            Spacer()

            if isOwned {
                Text(language == .vi ? "Đã sở hữu" : "Owned")
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(CozyTheme.leafGreen)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(CozyTheme.leafGreen.opacity(0.16))
                    .clipShape(Capsule())
            } else {
                CozyGlossyActionButton(
                    title: storeManager.displayPrice(for: spec.productId),
                    palette: palette,
                    enabled: !storeManager.isBusy
                ) {
                    onPurchaseProduct(spec.productId)
                }
            }
        }
        .padding(12)
        .background(Color(hex: "#FFFBF0"))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.8))
    }

    private var restoreFooter: some View {
        VStack(spacing: 8) {
            CozyGlossyActionButton(
                title: language == .vi ? "Khôi phục giao dịch đã mua" : "Restore Purchases",
                palette: .skyBlue,
                enabled: !storeManager.isBusy
            ) {
                onRestorePurchases()
            }

            Text(
                language == .vi
                    ? "Mọi giao dịch đều được bảo vệ qua Apple StoreKit 2 và hoàn toàn không bắt buộc để tận hưởng trọn vẹn trò chơi."
                    : "All purchases are verified securely via Apple StoreKit 2 and are 100% optional to enjoy the entire game."
            )
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundStyle(CozyTheme.espressoOutline.opacity(0.65))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
        }
        .padding(.top, 6)
        .padding(.bottom, 12)
    }
}

import HappyFarmCore
import HappyFarmSpriteKit
import SwiftUI

public struct AnimalShopSheet: View {
    public let state: FarmState
    public let catalog: GameCatalog
    public let onStartPlacePen: (String) -> Void
    public let onBuyAnimal: (UUID) -> Void
    public let onUpgradePen: (UUID) -> Void
    public let onClose: () -> Void

    public init(
        state: FarmState,
        catalog: GameCatalog,
        onStartPlacePen: @escaping (String) -> Void,
        onBuyAnimal: @escaping (UUID) -> Void,
        onUpgradePen: @escaping (UUID) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.state = state
        self.catalog = catalog
        self.onStartPlacePen = onStartPlacePen
        self.onBuyAnimal = onBuyAnimal
        self.onUpgradePen = onUpgradePen
        self.onClose = onClose
    }

    private var language: AppLanguage { state.player.language }

    public var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(catalog.animals.sorted { $0.unlockLevel < $1.unlockLevel }) { animal in
                        animalCard(animal: animal)
                    }
                }
                .padding()
            }
            .background(Color(hex: "#FBF1D9").ignoresSafeArea())
            .navigationTitle(language == .vi ? "Cửa Hàng Chăn Nuôi" : "Animal Shop")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language == .vi ? "Đóng" : "Close") { onClose() }
                        .foregroundStyle(CozyTheme.espressoOutline)
                }
                ToolbarItem(placement: .principal) {
                    CozyResourcePill(artName: "ui_coin", value: "\(state.player.coins)")
                }
            }
        }
    }

    @ViewBuilder
    private func animalCard(animal: AnimalDefinition) -> some View {
        let isUnlocked = state.player.level >= animal.unlockLevel
        let builtPen = state.world.pens.values.first { $0.animalId == animal.id }
        let productName = catalog.item(id: animal.productItemId)?.name.text(for: language) ?? animal.productItemId
        let productPrice = catalog.item(id: animal.productItemId)?.baseSellPrice ?? 0
        let feedName = catalog.item(id: animal.feedItemId)?.name.text(for: language) ?? animal.feedItemId

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color(hex: "#F4E2BC"))
                        .frame(width: 62, height: 62)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(Color(hex: "#C9A16B"), lineWidth: 1.8)
                        )
                    FarmArtImage(name: FarmArtCatalog.animalSpriteName(animalId: animal.id), size: 50)
                        .opacity(isUnlocked ? 1.0 : 0.4)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(animal.name.text(for: language))
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline)
                        if let pen = builtPen {
                            let cap = animal.tierSpec(for: pen.tier)?.capacity ?? 3
                            Text("\(pen.animals.count)/\(cap)")
                                .font(.system(size: 11, weight: .heavy, design: .rounded))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(CozyTheme.leafGreen.opacity(0.18))
                                .foregroundStyle(CozyTheme.leafGreen)
                                .clipShape(Capsule())
                        }
                    }

                    Text(
                        language == .vi
                            ? "Tạo: \(productName) (\(productPrice) Xu) • \(DurationFormatter.shortLabel(seconds: animal.productionDurationSeconds, language: .vi))"
                            : "Produces: \(productName) (\(productPrice) Coins) • \(DurationFormatter.shortLabel(seconds: animal.productionDurationSeconds, language: .en))"
                    )
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.75))

                    Text(language == .vi ? "Thức ăn: \(feedName)" : "Feed: \(feedName)")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline.opacity(0.62))
                }

                Spacer()
            }

            if !isUnlocked {
                HStack(spacing: 5) {
                    FarmArtImage(name: "ui_lock", size: 16)
                    Text(language == .vi ? "Mở khóa ở Cấp \(animal.unlockLevel)" : "Unlocks at Level \(animal.unlockLevel)")
                }
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(CozyTheme.espressoOutline.opacity(0.6))
            } else if let pen = builtPen {
                let cap = animal.tierSpec(for: pen.tier)?.capacity ?? 3
                let canBuy = pen.animals.count < cap && state.player.coins >= animal.animalCost
                let nextTier = animal.tierSpec(for: pen.tier + 1)

                HStack(spacing: 8) {
                    CozyGlossyActionButton(
                        title: pen.animals.count >= cap
                            ? (language == .vi ? "Chuồng đầy" : "Pen Full")
                            : (language == .vi ? "Mua +1 • \(animal.animalCost) Xu" : "Adopt +1 • \(animal.animalCost)"),
                        palette: .leafGreen,
                        enabled: canBuy
                    ) {
                        CozyHaptics.success()
                        onBuyAnimal(pen.id)
                    }

                    if let nextTier {
                        let canUpgrade = state.player.level >= nextTier.requiredLevel && state.player.coins >= nextTier.upgradeCostCoins
                        CozyGlossyActionButton(
                            title: state.player.level < nextTier.requiredLevel
                                ? "Lv \(nextTier.requiredLevel)"
                                : (language == .vi ? "Nâng bậc \(nextTier.tier) • \(nextTier.upgradeCostCoins)" : "Tier \(nextTier.tier) • \(nextTier.upgradeCostCoins)"),
                            palette: .honeyAmber,
                            enabled: canUpgrade
                        ) {
                            CozyHaptics.success()
                            onUpgradePen(pen.id)
                        }
                    }
                }
            } else {
                let canBuild = state.player.coins >= animal.penBuildCost
                CozyGlossyActionButton(
                    title: language == .vi
                        ? "Xây \(animal.penName.vi) • \(animal.penBuildCost) Xu"
                        : "Build \(animal.penName.en) • \(animal.penBuildCost) Coins",
                    palette: .honeyAmber,
                    enabled: canBuild
                ) {
                    onStartPlacePen(animal.id)
                }
            }
        }
        .padding(14)
        .background(Color(hex: "#FFFBF0"))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color(hex: "#D4B180"), lineWidth: 2)
        )
        .shadow(color: Color(hex: "#8C5E35").opacity(0.12), radius: 4, y: 3)
    }
}

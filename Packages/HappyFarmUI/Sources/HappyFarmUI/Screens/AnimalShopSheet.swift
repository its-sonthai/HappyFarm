import HappyFarmCore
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
            .background(CozyTheme.vanillaCream.ignoresSafeArea())
            .navigationTitle(language == .vi ? "Cửa Hàng Chăn Nuôi" : "Animal Shop")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language == .vi ? "Đóng" : "Close") { onClose() }
                        .foregroundStyle(CozyTheme.espressoOutline)
                }
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 6) {
                        Image(systemName: "dollarsign.circle.fill")
                            .foregroundStyle(CozyTheme.honeyAmber)
                        Text("\(state.player.coins)")
                            .font(.headline.bold())
                            .foregroundStyle(CozyTheme.espressoOutline)
                    }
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
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color(hex: animal.accentColorHex).opacity(isUnlocked ? 0.65 : 0.2))
                        .frame(width: 52, height: 52)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(CozyTheme.espressoOutline.opacity(0.35), lineWidth: 1.8)
                        )
                    Image(systemName: "pawprint.fill")
                        .font(.title3)
                        .foregroundStyle(CozyTheme.espressoOutline)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(animal.name.text(for: language))
                            .font(.headline)
                            .foregroundStyle(CozyTheme.espressoOutline)
                        if let pen = builtPen {
                            let cap = animal.tierSpec(for: pen.tier)?.capacity ?? 3
                            Text("\(pen.animals.count)/\(cap)")
                                .font(.caption.bold())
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
                    .font(.caption)
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.75))

                    Text(language == .vi ? "Thức ăn: \(feedName)" : "Feed: \(feedName)")
                        .font(.caption2)
                        .foregroundStyle(CozyTheme.espressoOutline.opacity(0.65))
                }

                Spacer()
            }

            if !isUnlocked {
                Label(
                    language == .vi ? "Mở khóa ở Cấp \(animal.unlockLevel)" : "Unlocks at Level \(animal.unlockLevel)",
                    systemImage: "lock.fill"
                )
                .font(.caption.bold())
                .foregroundStyle(CozyTheme.espressoOutline.opacity(0.6))
            } else if let pen = builtPen {
                let cap = animal.tierSpec(for: pen.tier)?.capacity ?? 3
                let canBuy = pen.animals.count < cap && state.player.coins >= animal.animalCost
                let nextTier = animal.tierSpec(for: pen.tier + 1)

                HStack(spacing: 8) {
                    Button {
                        CozyHaptics.success()
                        onBuyAnimal(pen.id)
                    } label: {
                        Text(
                            pen.animals.count >= cap
                                ? (language == .vi ? "Chuồng đầy" : "Pen Full")
                                : (language == .vi ? "Mua +1 • \(animal.animalCost) Xu" : "Adopt +1 • \(animal.animalCost)")
                        )
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(canBuy ? CozyTheme.leafGreen : CozyTheme.espressoOutline.opacity(0.12))
                        .foregroundStyle(canBuy ? .white : CozyTheme.espressoOutline.opacity(0.45))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(CozyPressButtonStyle())
                    .disabled(!canBuy)

                    if let nextTier {
                        let canUpgrade = state.player.level >= nextTier.requiredLevel && state.player.coins >= nextTier.upgradeCostCoins
                        Button {
                            CozyHaptics.success()
                            onUpgradePen(pen.id)
                        } label: {
                            Text(
                                state.player.level < nextTier.requiredLevel
                                    ? "Lv \(nextTier.requiredLevel)"
                                    : (language == .vi ? "Nâng bậc \(nextTier.tier) • \(nextTier.upgradeCostCoins)" : "Tier \(nextTier.tier) • \(nextTier.upgradeCostCoins)")
                            )
                            .font(.caption.bold())
                            .padding(.horizontal, 12)
                            .frame(minHeight: 38)
                            .background(canUpgrade ? CozyTheme.honeyAmber : CozyTheme.espressoOutline.opacity(0.12))
                            .foregroundStyle(canUpgrade ? CozyTheme.espressoOutline : CozyTheme.espressoOutline.opacity(0.45))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(CozyPressButtonStyle())
                        .disabled(!canUpgrade)
                    }
                }
            } else {
                let canBuild = state.player.coins >= animal.penBuildCost
                Button {
                    CozyHaptics.lightTap()
                    onStartPlacePen(animal.id)
                } label: {
                    HStack {
                        Image(systemName: "hammer.fill")
                        Text(
                            language == .vi
                                ? "Xây \(animal.penName.vi) • \(animal.penBuildCost) Xu"
                                : "Build \(animal.penName.en) • \(animal.penBuildCost) Coins"
                        )
                    }
                    .font(.caption.bold())
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background(canBuild ? CozyTheme.honeyAmber : CozyTheme.espressoOutline.opacity(0.12))
                    .foregroundStyle(canBuild ? CozyTheme.espressoOutline : CozyTheme.espressoOutline.opacity(0.45))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(CozyPressButtonStyle())
                .disabled(!canBuild)
            }
        }
        .padding(14)
        .background(CozyTheme.warmCard)
        .clipShape(RoundedRectangle(cornerRadius: CozyTheme.cornerRadiusCard))
        .overlay(
            RoundedRectangle(cornerRadius: CozyTheme.cornerRadiusCard)
                .stroke(CozyTheme.espressoOutline.opacity(0.18), lineWidth: 1.5)
        )
    }
}

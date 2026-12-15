import HappyFarmCore
import HappyFarmSpriteKit
import SwiftUI

public struct PenInspectorCard: View {
    public let pen: AnimalPenState
    public let state: FarmState
    public let catalog: GameCatalog
    public let now: Date
    public let onFeedAll: () -> Void
    public let onCollectAll: () -> Void
    public let onBuyAnimal: () -> Void
    public let onUpgradePen: () -> Void
    public let onDismiss: () -> Void

    public init(
        pen: AnimalPenState,
        state: FarmState,
        catalog: GameCatalog,
        now: Date,
        onFeedAll: @escaping () -> Void,
        onCollectAll: @escaping () -> Void,
        onBuyAnimal: @escaping () -> Void,
        onUpgradePen: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.pen = pen
        self.state = state
        self.catalog = catalog
        self.now = now
        self.onFeedAll = onFeedAll
        self.onCollectAll = onCollectAll
        self.onBuyAnimal = onBuyAnimal
        self.onUpgradePen = onUpgradePen
        self.onDismiss = onDismiss
    }

    private var language: AppLanguage { state.player.language }
    private var animalDef: AnimalDefinition? { catalog.animal(id: pen.animalId) }

    public var body: some View {
        if let def = animalDef {
            let capacity = def.tierSpec(for: pen.tier)?.capacity ?? 3
            let hungryCount = pen.animals.filter { $0.status == .hungry }.count
            let readyCount = pen.animals.filter { $0.status == .readyToCollect }.count
            let feedOwned = state.storage.quantity(of: def.feedItemId)
            let feedName = catalog.item(id: def.feedItemId)?.name.text(for: language) ?? def.feedItemId

            let shortestRemaining: TimeInterval? = pen.animals.compactMap { instance in
                guard case .producing = instance.status,
                      let snap = AnimalEngine.snapshot(for: instance, pen: pen, catalog: catalog, perks: state.player.unlockedPerks, at: now)
                else { return nil }
                return snap.remainingSeconds
            }.min()

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    FarmArtImage(name: FarmArtCatalog.animalSpriteName(animalId: def.id), size: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(def.penName.text(for: language)) • \(pen.animals.count)/\(capacity)")
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline)
                        Text(
                            language == .vi
                                ? "Bậc \(pen.tier) • \(feedName): ×\(feedOwned)"
                                : "Tier \(pen.tier) • \(feedName): ×\(feedOwned)"
                        )
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline.opacity(0.7))
                    }
                    Spacer()
                    if let rem = shortestRemaining {
                        Text(DurationFormatter.countdown(seconds: rem))
                            .font(.caption.monospacedDigit().bold())
                            .foregroundStyle(CozyTheme.leafGreen)
                    }
                    Button(action: onDismiss) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(CozyTheme.espressoOutline.opacity(0.5))
                    }
                }

                HStack(spacing: 8) {
                    if readyCount > 0 {
                        Button(action: onCollectAll) {
                            Label(
                                language == .vi ? "Thu ×\(readyCount)" : "Collect ×\(readyCount)",
                                systemImage: "sparkles"
                            )
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity, minHeight: 38)
                            .background(CozyTheme.honeyAmber)
                            .foregroundStyle(CozyTheme.espressoOutline)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(CozyPressButtonStyle())
                    }

                    if hungryCount > 0 {
                        Button(action: onFeedAll) {
                            Label(
                                language == .vi ? "Cho ăn (\(hungryCount))" : "Feed (\(hungryCount))",
                                systemImage: "leaf.fill"
                            )
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity, minHeight: 38)
                            .background(feedOwned > 0 ? CozyTheme.leafGreen : CozyTheme.espressoOutline.opacity(0.14))
                            .foregroundStyle(feedOwned > 0 ? .white : CozyTheme.espressoOutline.opacity(0.45))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(CozyPressButtonStyle())
                    }

                    if pen.animals.count < capacity {
                        let canBuy = state.player.coins >= def.animalCost
                        Button(action: onBuyAnimal) {
                            Text("+\(def.name.text(for: language)) (\(def.animalCost))")
                                .font(.caption.bold())
                                .padding(.horizontal, 10)
                                .frame(minHeight: 38)
                                .background(canBuy ? CozyTheme.skyBlue : CozyTheme.espressoOutline.opacity(0.14))
                                .foregroundStyle(canBuy ? .white : CozyTheme.espressoOutline.opacity(0.45))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(CozyPressButtonStyle())
                        .disabled(!canBuy)
                    } else if let nextTier = def.tierSpec(for: pen.tier + 1),
                              state.player.level >= nextTier.requiredLevel {
                        let canUpgrade = state.player.coins >= nextTier.upgradeCostCoins
                        Button(action: onUpgradePen) {
                            Text(language == .vi ? "Nâng cấp (\(nextTier.upgradeCostCoins))" : "Upgrade (\(nextTier.upgradeCostCoins))")
                                .font(.caption.bold())
                                .padding(.horizontal, 10)
                                .frame(minHeight: 38)
                                .background(canUpgrade ? CozyTheme.honeyAmber : CozyTheme.espressoOutline.opacity(0.14))
                                .foregroundStyle(canUpgrade ? CozyTheme.espressoOutline : CozyTheme.espressoOutline.opacity(0.45))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(CozyPressButtonStyle())
                        .disabled(!canUpgrade)
                    }
                }
            }
            .padding(14)
            .background(CozyTheme.vanillaCream.opacity(0.97))
            .clipShape(RoundedRectangle(cornerRadius: CozyTheme.cornerRadiusCard))
            .overlay(
                RoundedRectangle(cornerRadius: CozyTheme.cornerRadiusCard)
                    .stroke(CozyTheme.espressoOutline.opacity(0.25), lineWidth: 2)
            )
            .shadow(color: CozyTheme.espressoOutline.opacity(0.15), radius: 8, y: 4)
        }
    }
}

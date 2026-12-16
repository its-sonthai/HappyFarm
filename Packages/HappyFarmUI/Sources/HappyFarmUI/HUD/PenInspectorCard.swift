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
    public let onPetPen: () -> Void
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
        onPetPen: @escaping () -> Void = {},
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
        self.onPetPen = onPetPen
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
                            .font(.system(size: 12, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(CozyTheme.leafGreen)
                    }
                    Button(action: onDismiss) {
                        FarmArtImage(name: "ui_close", size: 24)
                    }
                    .buttonStyle(CozyPressButtonStyle())
                }

                // Individual animal status chips so player can inspect every animal's mood & state
                if !pen.animals.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(Array(pen.animals.enumerated()), id: \.element.id) { idx, inst in
                                let badgeText: String = {
                                    switch inst.status {
                                    case .hungry:
                                        return language == .vi ? "#\(idx + 1) Đói" : "#\(idx + 1) Hungry"
                                    case .producing:
                                        return language == .vi ? "#\(idx + 1) No" : "#\(idx + 1) Happy"
                                    case .readyToCollect:
                                        return language == .vi ? "#\(idx + 1) Sẵn sàng" : "#\(idx + 1) Ready!"
                                    }
                                }()
                                let pillHex: String = {
                                    switch inst.status {
                                    case .hungry: return "#F2DFB4"
                                    case .producing: return "#DDF4D4"
                                    case .readyToCollect: return "#FFE799"
                                    }
                                }()
                                Text(badgeText)
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundStyle(CozyTheme.espressoOutline)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color(hex: pillHex))
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }

                HStack(spacing: 8) {
                    if !pen.animals.isEmpty {
                        CozyGlossyActionButton(
                            title: language == .vi ? "Vuốt ve" : "Pet",
                            palette: .skyBlue
                        ) {
                            CozyHaptics.lightTap()
                            CozyAudioService.shared.play(.animalHappy)
                            onPetPen()
                        }
                    }

                    if readyCount > 0 {
                        CozyGlossyActionButton(
                            title: language == .vi ? "Thu ×\(readyCount)" : "Collect ×\(readyCount)",
                            palette: .honeyAmber
                        ) {
                            CozyHaptics.success()
                            onCollectAll()
                        }
                    }

                    if hungryCount > 0 {
                        CozyGlossyActionButton(
                            title: language == .vi ? "Cho ăn (\(hungryCount))" : "Feed (\(hungryCount))",
                            palette: .leafGreen,
                            enabled: feedOwned > 0
                        ) {
                            onFeedAll()
                        }
                    }

                    if pen.animals.count < capacity {
                        let canBuy = state.player.coins >= def.animalCost
                        CozyGlossyActionButton(
                            title: "+\(def.name.text(for: language)) (\(def.animalCost))",
                            palette: .skyBlue,
                            enabled: canBuy
                        ) {
                            onBuyAnimal()
                        }
                    } else if let nextTier = def.tierSpec(for: pen.tier + 1),
                              state.player.level >= nextTier.requiredLevel {
                        let canUpgrade = state.player.coins >= nextTier.upgradeCostCoins
                        CozyGlossyActionButton(
                            title: language == .vi ? "Nâng cấp (\(nextTier.upgradeCostCoins))" : "Upgrade (\(nextTier.upgradeCostCoins))",
                            palette: .honeyAmber,
                            enabled: canUpgrade
                        ) {
                            onUpgradePen()
                        }
                    }
                }
            }
            .padding(14)
            .background(Color(hex: "#FFF9E8").opacity(0.98))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color(hex: "#C99A5B"), lineWidth: 2.2)
            )
            .shadow(color: CozyTheme.espressoOutline.opacity(0.18), radius: 8, y: 4)
        }
    }
}

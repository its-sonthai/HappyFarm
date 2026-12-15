import HappyFarmCore
import SwiftUI

public struct SeedShopSheet: View {
    public let state: FarmState
    public let catalog: GameCatalog
    public let onBuySeed: (String, Int) -> Void
    public let onClose: () -> Void

    public init(
        state: FarmState,
        catalog: GameCatalog,
        onBuySeed: @escaping (String, Int) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.state = state
        self.catalog = catalog
        self.onBuySeed = onBuySeed
        self.onClose = onClose
    }

    private var language: AppLanguage { state.player.language }

    public var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(catalog.crops.sorted { $0.unlockLevel < $1.unlockLevel }) { crop in
                        seedCard(crop: crop)
                    }
                }
                .padding()
            }
            .background(CozyTheme.vanillaCream.ignoresSafeArea())
            .navigationTitle(language == .vi ? "Cửa Hàng Hạt Giống" : "Seed Shop")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language == .vi ? "Đóng" : "Close") {
                        onClose()
                    }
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
    private func seedCard(crop: CropDefinition) -> some View {
        let isUnlocked = state.player.level >= crop.unlockLevel
        let owned = state.storage.quantity(of: crop.seedItemId)
        let sellPrice = catalog.item(id: crop.harvestItemId)?.baseSellPrice ?? 0
        let canBuy1 = isUnlocked && state.player.coins >= crop.seedCost
        let canBuy5 = isUnlocked && state.player.coins >= crop.seedCost * 5

        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color(hex: crop.accentColorHex).opacity(isUnlocked ? 0.25 : 0.1))
                    .frame(width: 52, height: 52)
                Circle()
                    .fill(Color(hex: crop.accentColorHex).opacity(isUnlocked ? 1.0 : 0.35))
                    .frame(width: 28, height: 28)
                    .overlay(Circle().stroke(CozyTheme.espressoOutline, lineWidth: 2))
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(crop.name.text(for: language))
                        .font(.headline)
                        .foregroundStyle(CozyTheme.espressoOutline)
                    if owned > 0 {
                        Text("×\(owned)")
                            .font(.caption.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(CozyTheme.leafGreen.opacity(0.18))
                            .foregroundStyle(CozyTheme.leafGreen)
                            .clipShape(Capsule())
                    }
                }

                Text(
                    language == .vi
                        ? "Thời gian: \(DurationFormatter.shortLabel(seconds: crop.growDurationSeconds, language: .vi)) • Thu \(crop.harvestYield) • Bán \(sellPrice) Xu"
                        : "Grow: \(DurationFormatter.shortLabel(seconds: crop.growDurationSeconds, language: .en)) • Yield \(crop.harvestYield) • Sell \(sellPrice)"
                )
                .font(.caption)
                .foregroundStyle(CozyTheme.espressoOutline.opacity(0.72))
            }

            Spacer()

            if isUnlocked {
                VStack(spacing: 6) {
                    buyButton(title: "×1 • \(crop.seedCost)", enabled: canBuy1) {
                        CozyHaptics.lightTap()
                        onBuySeed(crop.id, 1)
                    }
                    buyButton(title: "×5 • \(crop.seedCost * 5)", enabled: canBuy5) {
                        CozyHaptics.lightTap()
                        onBuySeed(crop.id, 5)
                    }
                }
            } else {
                Label(
                    language == .vi ? "Cấp \(crop.unlockLevel)" : "Lv \(crop.unlockLevel)",
                    systemImage: "lock.fill"
                )
                .font(.caption.bold())
                .foregroundStyle(CozyTheme.espressoOutline.opacity(0.65))
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(CozyTheme.espressoOutline.opacity(0.08))
                .clipShape(Capsule())
            }
        }
        .padding(12)
        .background(CozyTheme.warmCard)
        .clipShape(RoundedRectangle(cornerRadius: CozyTheme.cornerRadiusCard))
        .overlay(
            RoundedRectangle(cornerRadius: CozyTheme.cornerRadiusCard)
                .stroke(CozyTheme.espressoOutline.opacity(0.18), lineWidth: 1.5)
        )
    }

    private func buyButton(title: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.bold())
                .frame(minWidth: 78, minHeight: 32)
                .foregroundStyle(enabled ? CozyTheme.espressoOutline : CozyTheme.espressoOutline.opacity(0.45))
                .background(enabled ? CozyTheme.honeyAmber : CozyTheme.espressoOutline.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(CozyPressButtonStyle())
        .disabled(!enabled)
    }
}

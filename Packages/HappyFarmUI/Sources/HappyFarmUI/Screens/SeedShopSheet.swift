import HappyFarmCore
import HappyFarmSpriteKit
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
            .background(Color(hex: "#FBF1D9").ignoresSafeArea())
            .navigationTitle(language == .vi ? "Cửa Hàng Hạt Giống" : "Seed Shop")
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
    private func seedCard(crop: CropDefinition) -> some View {
        let isUnlocked = state.player.level >= crop.unlockLevel
        let owned = state.storage.quantity(of: crop.seedItemId)
        let sellPrice = catalog.item(id: crop.harvestItemId)?.baseSellPrice ?? 0
        let canBuy1 = isUnlocked && state.player.coins >= crop.seedCost
        let canBuy5 = isUnlocked && state.player.coins >= crop.seedCost * 5

        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(hex: "#F4E2BC"))
                    .frame(width: 60, height: 60)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color(hex: "#C9A16B"), lineWidth: 1.8)
                    )
                FarmArtImage(name: FarmArtCatalog.cropSpriteName(cropId: crop.id), size: 48)
                    .opacity(isUnlocked ? 1.0 : 0.4)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(crop.name.text(for: language))
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline)
                    if owned > 0 {
                        Text("×\(owned)")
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
                        ? "Lớn: \(DurationFormatter.shortLabel(seconds: crop.growDurationSeconds, language: .vi)) • Thu \(crop.harvestYield) • Bán \(sellPrice) Xu"
                        : "Grow: \(DurationFormatter.shortLabel(seconds: crop.growDurationSeconds, language: .en)) • Yield \(crop.harvestYield) • Sell \(sellPrice)"
                )
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(CozyTheme.espressoOutline.opacity(0.75))
            }

            Spacer()

            if isUnlocked {
                VStack(spacing: 6) {
                    CozyGlossyActionButton(title: "×1 • \(crop.seedCost)", palette: .honeyAmber, enabled: canBuy1) {
                        onBuySeed(crop.id, 1)
                    }
                    CozyGlossyActionButton(title: "×5 • \(crop.seedCost * 5)", palette: .leafGreen, enabled: canBuy5) {
                        onBuySeed(crop.id, 5)
                    }
                }
            } else {
                HStack(spacing: 4) {
                    FarmArtImage(name: "ui_lock", size: 16)
                    Text(language == .vi ? "Cấp \(crop.unlockLevel)" : "Lv \(crop.unlockLevel)")
                }
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(CozyTheme.espressoOutline.opacity(0.65))
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color(hex: "#EADBC0"))
                .clipShape(Capsule())
            }
        }
        .padding(12)
        .background(Color(hex: "#FFFBF0"))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color(hex: "#D4B180"), lineWidth: 2)
        )
        .shadow(color: Color(hex: "#8C5E35").opacity(0.12), radius: 4, y: 3)
    }
}

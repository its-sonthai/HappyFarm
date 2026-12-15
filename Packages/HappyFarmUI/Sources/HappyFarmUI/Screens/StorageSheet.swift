import HappyFarmCore
import HappyFarmSpriteKit
import SwiftUI

public struct StorageSheet: View {
    public let state: FarmState
    public let catalog: GameCatalog
    public let onSellItem: (String, Int) -> Void
    public let onUpgradeStorage: (StorageBucket) -> Void
    public let onClose: () -> Void

    @State private var selectedBucket: StorageBucket = .silo

    public init(
        state: FarmState,
        catalog: GameCatalog,
        onSellItem: @escaping (String, Int) -> Void,
        onUpgradeStorage: @escaping (StorageBucket) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.state = state
        self.catalog = catalog
        self.onSellItem = onSellItem
        self.onUpgradeStorage = onUpgradeStorage
        self.onClose = onClose
    }

    private var language: AppLanguage { state.player.language }

    private var usedCapacity: Int {
        state.storage.usedCapacity(for: selectedBucket, catalog: catalog)
    }

    private var maxCapacity: Int {
        state.storage.capacity(for: selectedBucket)
    }

    private var ratio: Double {
        guard maxCapacity > 0 else { return 0 }
        return min(1.0, Double(usedCapacity) / Double(maxCapacity))
    }

    private var displayedItems: [(ItemDefinition, Int)] {
        catalog.items
            .filter { $0.storageBucket == selectedBucket }
            .compactMap { def in
                let qty = state.storage.quantity(of: def.id)
                return qty > 0 ? (def, qty) : nil
            }
    }

    private func artName(for item: ItemDefinition) -> String {
        FarmArtCatalog.itemSpriteName(for: item)
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("Bucket", selection: $selectedBucket) {
                    Text(language == .vi ? "Silo (Nông sản & Thức ăn)" : "Silo (Crops & Feed)")
                        .tag(StorageBucket.silo)
                    Text(language == .vi ? "Barn (Chăn nuôi & Chế biến)" : "Barn (Goods & Dairy)")
                        .tag(StorageBucket.barn)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        FarmArtImage(name: selectedBucket == .silo ? "ui_harvest_basket" : "ui_barn", size: 28)
                        Text(selectedBucket == .silo ? "Silo" : "Barn")
                            .font(.system(size: 15, weight: .heavy, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline)
                        Spacer()
                        Text("\(usedCapacity) / \(maxCapacity)")
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .foregroundStyle(ratio >= 1.0 ? CozyTheme.softCoral : CozyTheme.espressoOutline)
                    }

                    ProgressView(value: ratio)
                        .tint(ratio >= 1.0 ? CozyTheme.softCoral : (ratio >= 0.8 ? CozyTheme.honeyAmber : CozyTheme.leafGreen))

                    let currentLevel = selectedBucket == .silo ? state.storage.siloUpgradeLevel : state.storage.barnUpgradeLevel
                    if currentLevel < catalog.world.maxStorageUpgradeLevel {
                        let cost = catalog.world.storageUpgradeCost(currentUpgradeLevel: currentLevel)
                        let step = catalog.world.storageUpgradeStep
                        HStack {
                            Text(language == .vi ? "Mở rộng thêm +\(step) chỗ chứa" : "Expand capacity by +\(step)")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(CozyTheme.espressoOutline.opacity(0.75))
                            Spacer()
                            CozyGlossyActionButton(
                                title: "+\(step) • \(cost) \(language == .vi ? "Xu" : "Coins")",
                                palette: .honeyAmber,
                                enabled: state.player.coins >= cost
                            ) {
                                CozyHaptics.success()
                                onUpgradeStorage(selectedBucket)
                            }
                        }
                        .padding(.top, 4)
                    }
                }
                .padding()
                .background(Color(hex: "#FFFBF0"))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.8))
                .padding(.horizontal)

                if displayedItems.isEmpty {
                    Spacer()
                    VStack(spacing: 10) {
                        FarmArtImage(name: selectedBucket == .silo ? "ui_harvest_basket" : "ui_barn", size: 68)
                            .opacity(0.75)
                        Text(language == .vi ? "Kho hiện đang trống." : "This storage is currently empty.")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline.opacity(0.7))
                    }
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(displayedItems, id: \.0.id) { item, qty in
                                HStack(spacing: 10) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(Color(hex: "#F4E2BC"))
                                            .frame(width: 46, height: 46)
                                        FarmArtImage(name: artName(for: item), size: 36)
                                    }

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text("\(item.name.text(for: language))  ×\(qty)")
                                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                                            .foregroundStyle(CozyTheme.espressoOutline)
                                        Text(
                                            language == .vi
                                                ? "Giá: \(item.baseSellPrice) Xu / cái"
                                                : "Price: \(item.baseSellPrice) Coins"
                                        )
                                        .font(.system(size: 12, weight: .medium, design: .rounded))
                                        .foregroundStyle(CozyTheme.espressoOutline.opacity(0.7))
                                    }

                                    Spacer()

                                    CozyGlossyActionButton(title: language == .vi ? "Bán 1" : "Sell 1", palette: .honeyAmber) {
                                        onSellItem(item.id, 1)
                                    }

                                    CozyGlossyActionButton(title: "+\(item.baseSellPrice * qty)", palette: .leafGreen) {
                                        CozyHaptics.success()
                                        onSellItem(item.id, qty)
                                    }
                                }
                                .padding(12)
                                .background(Color(hex: "#FFFBF0"))
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .stroke(Color(hex: "#D4B180"), lineWidth: 1.8)
                                )
                            }
                        }
                        .padding(.horizontal)
                    }
                }
            }
            .padding(.top, 8)
            .background(Color(hex: "#FBF1D9").ignoresSafeArea())
            .navigationTitle(language == .vi ? "Kho Lưu Trữ (Silo & Barn)" : "Farm Storage")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language == .vi ? "Đóng" : "Close") { onClose() }
                        .foregroundStyle(CozyTheme.espressoOutline)
                }
            }
        }
    }
}

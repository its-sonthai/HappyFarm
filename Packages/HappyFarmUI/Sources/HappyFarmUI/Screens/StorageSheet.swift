import HappyFarmCore
import SwiftUI

public struct StorageSheet: View {
    public let state: FarmState
    public let catalog: GameCatalog
    public let onSellItem: (String, Int) -> Void
    public let onClose: () -> Void

    @State private var selectedBucket: StorageBucket = .silo

    public init(
        state: FarmState,
        catalog: GameCatalog,
        onSellItem: @escaping (String, Int) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.state = state
        self.catalog = catalog
        self.onSellItem = onSellItem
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
                        Text(selectedBucket == .silo ? "Silo" : "Barn")
                            .font(.subheadline.bold())
                            .foregroundStyle(CozyTheme.espressoOutline)
                        Spacer()
                        Text("\(usedCapacity) / \(maxCapacity)")
                            .font(.subheadline.bold())
                            .foregroundStyle(ratio >= 1.0 ? CozyTheme.softCoral : CozyTheme.espressoOutline)
                    }

                    ProgressView(value: ratio)
                        .tint(ratio >= 1.0 ? CozyTheme.softCoral : (ratio >= 0.8 ? CozyTheme.honeyAmber : CozyTheme.leafGreen))
                }
                .padding()
                .background(CozyTheme.warmCard)
                .clipShape(RoundedRectangle(cornerRadius: CozyTheme.cornerRadiusCard))
                .padding(.horizontal)

                if displayedItems.isEmpty {
                    Spacer()
                    VStack(spacing: 8) {
                        Image(systemName: selectedBucket == .silo ? "leaf.circle" : "shippingbox")
                            .font(.system(size: 44))
                            .foregroundStyle(CozyTheme.sageGrass)
                        Text(
                            language == .vi
                                ? "Kho hiện đang trống."
                                : "This storage is currently empty."
                        )
                        .font(.subheadline)
                        .foregroundStyle(CozyTheme.espressoOutline.opacity(0.7))
                    }
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(displayedItems, id: \.0.id) { item, qty in
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text("\(item.name.text(for: language))  ×\(qty)")
                                            .font(.headline)
                                            .foregroundStyle(CozyTheme.espressoOutline)
                                        Text(
                                            language == .vi
                                                ? "Giá bán: \(item.baseSellPrice) Xu / cái"
                                                : "Sell price: \(item.baseSellPrice) Coins each"
                                        )
                                        .font(.caption)
                                        .foregroundStyle(CozyTheme.espressoOutline.opacity(0.7))
                                    }

                                    Spacer()

                                    Button {
                                        CozyHaptics.lightTap()
                                        onSellItem(item.id, 1)
                                    } label: {
                                        Text(language == .vi ? "Bán 1" : "Sell 1")
                                            .font(.caption.bold())
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(CozyTheme.honeyAmber.opacity(0.85))
                                            .foregroundStyle(CozyTheme.espressoOutline)
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                    }
                                    .buttonStyle(CozyPressButtonStyle())

                                    Button {
                                        CozyHaptics.success()
                                        onSellItem(item.id, qty)
                                    } label: {
                                        Text(language == .vi ? "Bán hết (+\(item.baseSellPrice * qty))" : "All (+\(item.baseSellPrice * qty))")
                                            .font(.caption.bold())
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(CozyTheme.leafGreen)
                                            .foregroundStyle(.white)
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                    }
                                    .buttonStyle(CozyPressButtonStyle())
                                }
                                .padding(12)
                                .background(CozyTheme.warmCard)
                                .clipShape(RoundedRectangle(cornerRadius: CozyTheme.cornerRadiusCard))
                                .overlay(
                                    RoundedRectangle(cornerRadius: CozyTheme.cornerRadiusCard)
                                        .stroke(CozyTheme.espressoOutline.opacity(0.16), lineWidth: 1.5)
                                )
                            }
                        }
                        .padding(.horizontal)
                    }
                }
            }
            .padding(.top, 8)
            .background(CozyTheme.vanillaCream.ignoresSafeArea())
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

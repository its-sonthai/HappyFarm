import HappyFarmCore
import SwiftUI

public struct QuickSiloSheet: View {
    public let state: FarmState
    public let catalog: GameCatalog
    public let onSellItem: (String, Int) -> Void
    public let onClose: () -> Void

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

    private var siloUsed: Int {
        state.storage.usedCapacity(for: .silo, catalog: catalog)
    }

    private var siloRatio: Double {
        guard state.storage.siloCapacity > 0 else { return 0 }
        return min(1.0, Double(siloUsed) / Double(state.storage.siloCapacity))
    }

    private var siloItems: [(ItemDefinition, Int)] {
        catalog.items
            .filter { $0.storageBucket == .silo }
            .compactMap { def in
                let qty = state.storage.quantity(of: def.id)
                return qty > 0 ? (def, qty) : nil
            }
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(language == .vi ? "Sức chứa Kho Silo" : "Silo Capacity")
                            .font(.subheadline.bold())
                            .foregroundStyle(CozyTheme.espressoOutline)
                        Spacer()
                        Text("\(siloUsed) / \(state.storage.siloCapacity)")
                            .font(.subheadline.bold())
                            .foregroundStyle(siloRatio >= 1.0 ? CozyTheme.softCoral : CozyTheme.espressoOutline)
                    }

                    ProgressView(value: siloRatio)
                        .tint(siloRatio >= 1.0 ? CozyTheme.softCoral : (siloRatio >= 0.8 ? CozyTheme.honeyAmber : CozyTheme.leafGreen))
                }
                .padding()
                .background(CozyTheme.warmCard)
                .clipShape(RoundedRectangle(cornerRadius: CozyTheme.cornerRadiusCard))
                .padding(.horizontal)

                if siloItems.isEmpty {
                    Spacer()
                    VStack(spacing: 8) {
                        Image(systemName: "leaf.circle")
                            .font(.system(size: 44))
                            .foregroundStyle(CozyTheme.sageGrass)
                        Text(language == .vi ? "Chưa có nông sản trong kho.\nHãy thu hoạch trên ruộng!" : "No harvested crops yet.\nHarvest crops from your fields!")
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(CozyTheme.espressoOutline.opacity(0.7))
                    }
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(siloItems, id: \.0.id) { item, qty in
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
            .navigationTitle(language == .vi ? "Kho Nông Sản (Silo)" : "Crop Silo")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language == .vi ? "Đóng" : "Close") {
                        onClose()
                    }
                    .foregroundStyle(CozyTheme.espressoOutline)
                }
            }
        }
    }
}

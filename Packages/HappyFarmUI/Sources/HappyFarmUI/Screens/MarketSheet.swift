import HappyFarmCore
import HappyFarmSpriteKit
import SwiftUI

public struct MarketSheet: View {
    public let state: FarmState
    public let catalog: GameCatalog
    public let now: Date
    public let onDeliverOrder: (UUID) -> Void
    public let onTrashOrder: (UUID) -> Void
    public let onSellDirectly: (String, Int) -> Void
    public let onClose: () -> Void

    @State private var selectedTab: Int = 0

    public init(
        state: FarmState,
        catalog: GameCatalog,
        now: Date,
        onDeliverOrder: @escaping (UUID) -> Void,
        onTrashOrder: @escaping (UUID) -> Void,
        onSellDirectly: @escaping (String, Int) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.state = state
        self.catalog = catalog
        self.now = now
        self.onDeliverOrder = onDeliverOrder
        self.onTrashOrder = onTrashOrder
        self.onSellDirectly = onSellDirectly
        self.onClose = onClose
    }

    private var language: AppLanguage { state.player.language }

    private var sellableOwnedItems: [(ItemDefinition, Int)] {
        catalog.items
            .filter { $0.sellable }
            .compactMap { def in
                let qty = state.storage.quantity(of: def.id)
                return qty > 0 ? (def, qty) : nil
            }
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("Market Tab", selection: $selectedTab) {
                    Text(language == .vi ? "Bảng Đơn Hàng (+20% Xu)" : "Order Board (+20%)").tag(0)
                    Text(language == .vi ? "Sạp Bán Trực Tiếp" : "Direct Stall").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if selectedTab == 0 {
                    orderBoardTab
                } else {
                    directStallTab
                }
            }
            .padding(.top, 8)
            .background(Color(hex: "#FBF1D9").ignoresSafeArea())
            .navigationTitle(language == .vi ? "Chợ Làng & Giao Hàng" : "Village Market")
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

    private var orderBoardTab: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(state.orders.orders) { order in
                    orderCard(order: order)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 16)
        }
    }

    @ViewBuilder
    private func orderCard(order: VillageOrder) -> some View {
        if let cooldownUntil = order.cooldownUntil, cooldownUntil > now {
            let remaining = cooldownUntil.timeIntervalSince(now)
            HStack(spacing: 10) {
                FarmArtImage(name: "landmark_order_truck", size: 42)
                    .opacity(0.6)
                VStack(alignment: .leading, spacing: 2) {
                    Text(language == .vi ? "Đơn hàng mới đang tới..." : "New order arriving soon...")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline.opacity(0.75))
                    Text(DurationFormatter.countdown(seconds: remaining))
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(CozyTheme.honeyAmber)
                }
                Spacer()
            }
            .padding(14)
            .background(Color(hex: "#FFFBF0").opacity(0.8))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.5))
        } else {
            let canDeliver = !order.requirements.isEmpty && order.requirements.allSatisfy {
                state.storage.quantity(of: $0.itemId) >= $0.quantity
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    FarmArtImage(name: order.isVIP ? "fx_sparkle" : "char_girl", size: 28)
                    Text(order.isVIP ? "VIP • \(order.villagerName)" : order.villagerName)
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline)
                    Spacer()

                    HStack(spacing: 8) {
                        HStack(spacing: 3) {
                            FarmArtImage(name: "ui_coin", size: 18)
                            Text("+\(order.rewardCoins)")
                                .font(.system(size: 13, weight: .heavy, design: .rounded))
                                .foregroundStyle(CozyTheme.espressoOutline)
                        }
                        Text("+\(order.rewardXP) XP")
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(CozyTheme.leafGreen.opacity(0.18))
                            .foregroundStyle(CozyTheme.leafGreen)
                            .clipShape(Capsule())
                    }
                }

                // Required items row
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(order.requirements, id: \.itemId) { req in
                            let have = state.storage.quantity(of: req.itemId)
                            let ok = have >= req.quantity
                            let itemDef = catalog.item(id: req.itemId)
                            HStack(spacing: 5) {
                                if let itemDef {
                                    FarmArtImage(name: FarmArtCatalog.itemSpriteName(for: itemDef), size: 22)
                                }
                                Text("\(itemDef?.name.text(for: language) ?? req.itemId) \(have)/\(req.quantity)")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(ok ? CozyTheme.leafGreen.opacity(0.16) : CozyTheme.softCoral.opacity(0.16))
                            .foregroundStyle(ok ? CozyTheme.leafGreen : CozyTheme.softCoral)
                            .clipShape(Capsule())
                        }
                    }
                }

                HStack(spacing: 8) {
                    CozyGlossyActionButton(
                        title: language == .vi ? "Giao hàng" : "Deliver",
                        palette: .leafGreen,
                        enabled: canDeliver
                    ) {
                        CozyHaptics.success()
                        onDeliverOrder(order.id)
                    }

                    Spacer()

                    CozyGlossyActionButton(
                        title: language == .vi ? "Đổi đơn" : "Skip",
                        palette: .softCoral
                    ) {
                        onTrashOrder(order.id)
                    }
                }
            }
            .padding(14)
            .background(Color(hex: "#FFFBF0"))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(order.isVIP ? CozyTheme.honeyAmber : Color(hex: "#D4B180"), lineWidth: order.isVIP ? 2.5 : 1.8)
            )
            .shadow(color: Color(hex: "#8C5E35").opacity(0.12), radius: 4, y: 3)
        }
    }

    private var directStallTab: some View {
        Group {
            if sellableOwnedItems.isEmpty {
                Spacer()
                VStack(spacing: 10) {
                    FarmArtImage(name: "landmark_market_stall", size: 96)
                    Text(language == .vi ? "Chưa có nông sản hay thành phẩm để bán." : "No farm goods available to sell yet.")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline.opacity(0.7))
                }
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(sellableOwnedItems, id: \.0.id) { item, qty in
                            HStack(spacing: 10) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(Color(hex: "#F4E2BC"))
                                        .frame(width: 46, height: 46)
                                    FarmArtImage(name: FarmArtCatalog.itemSpriteName(for: item), size: 36)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(item.name.text(for: language)) ×\(qty)")
                                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                                        .foregroundStyle(CozyTheme.espressoOutline)
                                    Text("\(item.baseSellPrice) \(language == .vi ? "Xu / cái" : "Coins each")")
                                        .font(.system(size: 12, weight: .medium, design: .rounded))
                                        .foregroundStyle(CozyTheme.espressoOutline.opacity(0.7))
                                }
                                Spacer()
                                CozyGlossyActionButton(title: language == .vi ? "Bán 1" : "Sell 1", palette: .honeyAmber) {
                                    onSellDirectly(item.id, 1)
                                }
                                CozyGlossyActionButton(title: "+\(item.baseSellPrice * qty)", palette: .leafGreen) {
                                    CozyHaptics.success()
                                    onSellDirectly(item.id, qty)
                                }
                            }
                            .padding(12)
                            .background(Color(hex: "#FFFBF0"))
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.8))
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
    }
}

import HappyFarmCore
import HappyFarmSpriteKit
import SwiftUI

public struct ExpansionAndDecorSheet: View {
    public let state: FarmState
    public let catalog: GameCatalog
    public let onUnlockZone: (String) -> Void
    public let onBuyExtraPlot: () -> Void
    public let onBuyDecoration: (String) -> Void
    public let onStartPlaceDecoration: (String) -> Void
    public let onClose: () -> Void

    @State private var selectedTab: Int = 0

    public init(
        state: FarmState,
        catalog: GameCatalog,
        onUnlockZone: @escaping (String) -> Void,
        onBuyExtraPlot: @escaping () -> Void = {},
        onBuyDecoration: @escaping (String) -> Void,
        onStartPlaceDecoration: @escaping (String) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.state = state
        self.catalog = catalog
        self.onUnlockZone = onUnlockZone
        self.onBuyExtraPlot = onBuyExtraPlot
        self.onBuyDecoration = onBuyDecoration
        self.onStartPlaceDecoration = onStartPlaceDecoration
        self.onClose = onClose
    }

    private var language: AppLanguage { state.player.language }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("Expansion Tab", selection: $selectedTab) {
                    Text(language == .vi ? "Mở Rộng Đất (6 Khu)" : "Expand Land").tag(0)
                    Text(language == .vi ? "Trang Trí Làng" : "Decorations").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if selectedTab == 0 {
                    landZonesTab
                } else {
                    decorationsTab
                }
            }
            .padding(.top, 8)
            .background(Color(hex: "#FBF1D9").ignoresSafeArea())
            .navigationTitle(language == .vi ? "Mở Rộng & Trang Trí" : "Village Expansion")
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

    private var landZonesTab: some View {
        let totalPlots = state.world.plots.count + state.world.availablePlotsToPlace
        let canBuyMorePlots = totalPlots < ExpansionEngine.maxTotalFarmPlots && state.player.coins >= ExpansionEngine.extraPlotPermitCost

        return ScrollView {
            LazyVStack(spacing: 12) {
                // Quick Farm Plot Expansion Card (shows clearly how to get more farmable plots!)
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(CozyTheme.selectedCardFill)
                            .frame(width: 56, height: 56)
                        FarmArtImage(name: "ui_tool_hoe", size: 42)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(language == .vi ? "Thêm Ô Đất Trồng (Dùng Cuốc để xới)" : "More Farm Plots (Till with Hoe)")
                            .font(.system(size: 14.5, weight: .black, design: .rounded))
                            .foregroundStyle(CozyTheme.primaryText)
                        Text(
                            language == .vi
                                ? "Đang có: \(state.world.plots.count) ô đã xới • Còn \(state.world.availablePlotsToPlace) lượt xới (tối đa \(ExpansionEngine.maxTotalFarmPlots))"
                                : "Tilled: \(state.world.plots.count) • Hoe Quota: \(state.world.availablePlotsToPlace) (max \(ExpansionEngine.maxTotalFarmPlots))"
                        )
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(CozyTheme.secondaryText)
                    }

                    Spacer()

                    CozyGlossyActionButton(
                        title: "+1 (\(ExpansionEngine.extraPlotPermitCost) \(language == .vi ? "Xu" : "Coins"))",
                        palette: .leafGreen,
                        enabled: canBuyMorePlots
                    ) {
                        CozyHaptics.success()
                        onBuyExtraPlot()
                    }
                }
                .padding(12)
                .background(CozyTheme.settingsCard)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(CozyTheme.accentGreen, lineWidth: 1.8))

                ForEach(catalog.world.landZones.sorted { $0.unlockLevel < $1.unlockLevel }) { zone in
                    let isUnlocked = state.world.unlockedZoneIds.contains(zone.id)
                    let levelMet = state.player.level >= zone.unlockLevel
                    let canAfford = state.player.coins >= zone.costCoins

                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color(hex: "#F4E2BC"))
                                .frame(width: 56, height: 56)
                            FarmArtImage(name: isUnlocked ? "prop_oak_tree" : "prop_locked_sign", size: 46)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            Text(zone.name.text(for: language))
                                .font(.system(size: 15, weight: .heavy, design: .rounded))
                                .foregroundStyle(CozyTheme.primaryText)
                            Text(
                                language == .vi
                                    ? "Diện tích: \(zone.rect.width)×\(zone.rect.height) ô • Tặng +\(ExpansionEngine.bonusPlotsPerLandZone) ô đất trồng • Cấp \(zone.unlockLevel)"
                                    : "Area: \(zone.rect.width)×\(zone.rect.height) tiles • +\(ExpansionEngine.bonusPlotsPerLandZone) farm plots • Lv \(zone.unlockLevel)"
                            )
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(CozyTheme.secondaryText)
                        }

                        Spacer()

                        if isUnlocked {
                            Text(language == .vi ? "Đã mở" : "Unlocked")
                                .font(.system(size: 12, weight: .heavy, design: .rounded))
                                .foregroundStyle(CozyTheme.leafGreen)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(CozyTheme.leafGreen.opacity(0.16))
                                .clipShape(Capsule())
                        } else if !levelMet {
                            HStack(spacing: 4) {
                                FarmArtImage(name: "ui_lock", size: 15)
                                Text("Lv \(zone.unlockLevel)")
                            }
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline.opacity(0.6))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(Color(hex: "#EADBC0"))
                            .clipShape(Capsule())
                        } else {
                            CozyGlossyActionButton(
                                title: "\(zone.costCoins) \(language == .vi ? "Xu" : "Coins")",
                                palette: .honeyAmber,
                                enabled: canAfford
                            ) {
                                CozyHaptics.success()
                                onUnlockZone(zone.id)
                            }
                        }
                    }
                    .padding(12)
                    .background(Color(hex: "#FFFBF0"))
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.8))
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 16)
        }
    }

    private var decorationsTab: some View {
        let totalCharm = WorldLayoutQueries.totalCharmScore(in: state, catalog: catalog)
        let bonusPercent = Int((OrderBoardEngine.charmCoinBonusRatio(in: state, catalog: catalog) * 100).rounded())

        return ScrollView {
            VStack(spacing: 12) {
                HStack(spacing: 10) {
                    FarmArtImage(name: "fx_sparkle", size: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(language == .vi ? "Điểm Ấm Cúng Làng: \(totalCharm)" : "Village Cozy Charm: \(totalCharm)")
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline)
                        Text(language == .vi ? "Thưởng thêm +\(bonusPercent)% Xu khi giao Đơn Hàng (tối đa +10%)" : "Grants +\(bonusPercent)% bonus Coins on Village Orders (max +10%)")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(CozyTheme.leafGreen)
                    }
                    Spacer()
                }
                .padding(12)
                .background(Color(hex: "#FFF4CC"))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(CozyTheme.honeyAmber, lineWidth: 2))

                ForEach(catalog.world.decorations.sorted { $0.unlockLevel < $1.unlockLevel }) { deco in
                    let isUnlocked = state.player.level >= deco.unlockLevel
                    let ownedInBag = state.storage.storedDecorations[deco.id, default: 0]
                    let canAfford = deco.costGems > 0
                        ? state.player.gems >= deco.costGems
                        : state.player.coins >= deco.costCoins

                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color(hex: "#F4E2BC"))
                                .frame(width: 56, height: 56)
                            FarmArtImage(name: FarmArtCatalog.decorationSpriteName(decorationId: deco.id), size: 44)
                                .opacity(isUnlocked ? 1.0 : 0.4)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            Text(deco.name.text(for: language))
                                .font(.system(size: 14, weight: .heavy, design: .rounded))
                                .foregroundStyle(CozyTheme.espressoOutline)
                            Text("+\(deco.charmScore) Charm • \(deco.footprint.width)×\(deco.footprint.height)")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(CozyTheme.espressoOutline.opacity(0.7))
                            if ownedInBag > 0 {
                                Text(language == .vi ? "Trong túi: ×\(ownedInBag)" : "In bag: ×\(ownedInBag)")
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundStyle(CozyTheme.leafGreen)
                            }
                        }

                        Spacer()

                        if !isUnlocked {
                            HStack(spacing: 4) {
                                FarmArtImage(name: "ui_lock", size: 15)
                                Text("Lv \(deco.unlockLevel)")
                            }
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline.opacity(0.6))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(Color(hex: "#EADBC0"))
                            .clipShape(Capsule())
                        } else {
                            VStack(spacing: 6) {
                                if ownedInBag > 0 {
                                    CozyGlossyActionButton(title: language == .vi ? "Đặt lên đất" : "Place", palette: .leafGreen) {
                                        onStartPlaceDecoration(deco.id)
                                    }
                                }
                                CozyGlossyActionButton(
                                    title: deco.costGems > 0
                                        ? "\(deco.costGems) Gems"
                                        : "\(deco.costCoins) \(language == .vi ? "Xu" : "Coins")",
                                    palette: deco.costGems > 0 ? .gemViolet : .honeyAmber,
                                    enabled: canAfford
                                ) {
                                    onBuyDecoration(deco.id)
                                }
                            }
                        }
                    }
                    .padding(12)
                    .background(Color(hex: "#FFFBF0"))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.8))
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 16)
        }
    }
}

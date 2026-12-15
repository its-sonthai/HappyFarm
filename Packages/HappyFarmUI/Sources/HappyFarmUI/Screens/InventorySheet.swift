import HappyFarmCore
import HappyFarmSpriteKit
import SwiftUI

public struct InventorySheet: View {
    public let state: FarmState
    public let catalog: GameCatalog
    public let onSelectPlantSeed: (String) -> Void
    public let onOpenSeedShop: () -> Void
    public let onStartPlaceDecoration: (String) -> Void
    public let onRemovePlacedDecoration: (UUID) -> Void
    public let onOpenExpansionShop: () -> Void
    public let onClose: () -> Void

    @State private var selectedTab: Int = 0

    public init(
        state: FarmState,
        catalog: GameCatalog,
        onSelectPlantSeed: @escaping (String) -> Void,
        onOpenSeedShop: @escaping () -> Void,
        onStartPlaceDecoration: @escaping (String) -> Void,
        onRemovePlacedDecoration: @escaping (UUID) -> Void,
        onOpenExpansionShop: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.state = state
        self.catalog = catalog
        self.onSelectPlantSeed = onSelectPlantSeed
        self.onOpenSeedShop = onOpenSeedShop
        self.onStartPlaceDecoration = onStartPlaceDecoration
        self.onRemovePlacedDecoration = onRemovePlacedDecoration
        self.onOpenExpansionShop = onOpenExpansionShop
        self.onClose = onClose
    }

    private var language: AppLanguage { state.player.language }

    private var ownedSeeds: [(CropDefinition, Int)] {
        catalog.crops.compactMap { crop in
            let qty = state.storage.quantity(of: crop.seedItemId)
            return qty > 0 ? (crop, qty) : nil
        }
    }

    private var ownedFeeds: [(ItemDefinition, Int)] {
        catalog.items
            .filter { $0.category == .feed }
            .compactMap { item in
                let qty = state.storage.quantity(of: item.id)
                return qty > 0 ? (item, qty) : nil
            }
    }

    private var storedDecorations: [(DecorationDefinition, Int)] {
        catalog.world.decorations.compactMap { deco in
            let qty = state.storage.storedDecorations[deco.id, default: 0]
            return qty > 0 ? (deco, qty) : nil
        }
    }

    private var placedDecorations: [(PlacedDecorationState, DecorationDefinition)] {
        state.world.decorations.values
            .sorted { $0.decorationId < $1.decorationId }
            .compactMap { placed in
                guard let def = catalog.decoration(id: placed.decorationId) else { return nil }
                return (placed, def)
            }
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("Inventory Tab", selection: $selectedTab) {
                    Text(language == .vi ? "Hạt giống" : "Seeds").tag(0)
                    Text(language == .vi ? "Thức ăn" : "Feed").tag(1)
                    Text(language == .vi ? "Trang trí" : "Decor").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if selectedTab == 0 {
                    seedsTab
                } else if selectedTab == 1 {
                    feedsTab
                } else {
                    decorationsTab
                }
            }
            .padding(.top, 8)
            .background(Color(hex: "#FBF1D9").ignoresSafeArea())
            .navigationTitle(language == .vi ? "Túi Đồ Nông Trại" : "Farm Inventory")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language == .vi ? "Đóng" : "Close") { onClose() }
                        .foregroundStyle(CozyTheme.espressoOutline)
                }
            }
        }
    }

    private var seedsTab: some View {
        ScrollView {
            VStack(spacing: 10) {
                if ownedSeeds.isEmpty {
                    emptyCard(
                        artName: "ui_seed_pouch",
                        message: language == .vi ? "Túi hạt giống đang trống." : "Your seed pouch is empty.",
                        ctaTitle: language == .vi ? "Mua Hạt Giống" : "Visit Seed Shop",
                        ctaAction: onOpenSeedShop
                    )
                } else {
                    ForEach(ownedSeeds, id: \.0.id) { crop, qty in
                        HStack(spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color(hex: "#F4E2BC"))
                                    .frame(width: 48, height: 48)
                                FarmArtImage(name: FarmArtCatalog.cropSpriteName(cropId: crop.id), size: 38)
                            }
                            VStack(alignment: .leading, spacing: 3) {
                                Text("\(crop.name.text(for: language))  ×\(qty)")
                                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                                    .foregroundStyle(CozyTheme.espressoOutline)
                                Text(
                                    language == .vi
                                        ? "Lớn trong \(DurationFormatter.shortLabel(seconds: crop.growDurationSeconds, language: language)) • Thu ×\(crop.harvestYield)"
                                        : "Grows in \(DurationFormatter.shortLabel(seconds: crop.growDurationSeconds, language: language)) • Yields ×\(crop.harvestYield)"
                                )
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(CozyTheme.espressoOutline.opacity(0.7))
                            }
                            Spacer()
                            CozyGlossyActionButton(title: language == .vi ? "Gieo hạt" : "Plant", palette: .leafGreen) {
                                onSelectPlantSeed(crop.id)
                            }
                        }
                        .padding(12)
                        .background(Color(hex: "#FFFBF0"))
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.8))
                    }

                    CozyGlossyActionButton(
                        title: language == .vi ? "Mua thêm hạt giống" : "Buy More Seeds",
                        palette: .skyBlue
                    ) {
                        onOpenSeedShop()
                    }
                    .padding(.top, 6)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 16)
        }
    }

    private var feedsTab: some View {
        ScrollView {
            VStack(spacing: 10) {
                if ownedFeeds.isEmpty {
                    emptyCard(
                        artName: "building_feed_mill",
                        message: language == .vi
                            ? "Chưa có thức ăn chăn nuôi. Hãy chế biến tại Cối Xay Thức Ăn!"
                            : "No animal feed in bag yet. Craft feed at the Feed Mill!",
                        ctaTitle: nil,
                        ctaAction: nil
                    )
                } else {
                    ForEach(ownedFeeds, id: \.0.id) { item, qty in
                        HStack(spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color(hex: "#F4E2BC"))
                                    .frame(width: 48, height: 48)
                                FarmArtImage(name: FarmArtCatalog.itemSpriteName(for: item), size: 36)
                            }
                            VStack(alignment: .leading, spacing: 3) {
                                Text("\(item.name.text(for: language))  ×\(qty)")
                                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                                    .foregroundStyle(CozyTheme.espressoOutline)
                                Text(language == .vi ? "Dùng để cho vật nuôi ăn trong chuồng" : "Used to feed hungry animals in their pen")
                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.7))
                            }
                            Spacer()
                        }
                        .padding(12)
                        .background(Color(hex: "#FFFBF0"))
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.8))
                    }
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 16)
        }
    }

    private var decorationsTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if storedDecorations.isEmpty && placedDecorations.isEmpty {
                    emptyCard(
                        artName: "prop_wildflowers",
                        message: language == .vi
                            ? "Chưa có đồ trang trí nào. Mua đồ trang trí để tăng điểm Ấm Cúng!"
                            : "No decorations owned yet. Buy decorations to boost Cozy Charm!",
                        ctaTitle: language == .vi ? "Mở Cửa Hàng Trang Trí" : "Browse Decorations",
                        ctaAction: onOpenExpansionShop
                    )
                } else {
                    if !storedDecorations.isEmpty {
                        Text(language == .vi ? "Sẵn sàng đặt lên trang trại" : "Ready in Bag")
                            .font(.system(size: 13, weight: .heavy, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline.opacity(0.8))

                        ForEach(storedDecorations, id: \.0.id) { deco, qty in
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(Color(hex: "#F4E2BC"))
                                        .frame(width: 48, height: 48)
                                    FarmArtImage(name: FarmArtCatalog.decorationSpriteName(decorationId: deco.id), size: 38)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(deco.name.text(for: language))  ×\(qty)")
                                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                                        .foregroundStyle(CozyTheme.espressoOutline)
                                    Text("+\(deco.charmScore) Charm • \(deco.footprint.width)×\(deco.footprint.height)")
                                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                                        .foregroundStyle(CozyTheme.leafGreen)
                                }
                                Spacer()
                                CozyGlossyActionButton(title: language == .vi ? "Đặt" : "Place", palette: .leafGreen) {
                                    onStartPlaceDecoration(deco.id)
                                }
                            }
                            .padding(12)
                            .background(Color(hex: "#FFFBF0"))
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.8))
                        }
                    }

                    if !placedDecorations.isEmpty {
                        Text(language == .vi ? "Đang trang trí trên trang trại" : "Placed on Your Farm")
                            .font(.system(size: 13, weight: .heavy, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline.opacity(0.8))
                            .padding(.top, 4)

                        ForEach(placedDecorations, id: \.0.id) { placed, deco in
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(Color(hex: "#F4E2BC"))
                                        .frame(width: 46, height: 46)
                                    FarmArtImage(name: FarmArtCatalog.decorationSpriteName(decorationId: deco.id), size: 36)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(deco.name.text(for: language))
                                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                                        .foregroundStyle(CozyTheme.espressoOutline)
                                    Text("(\(placed.origin.x), \(placed.origin.y)) • +\(deco.charmScore) Charm")
                                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                                        .foregroundStyle(CozyTheme.espressoOutline.opacity(0.7))
                                }
                                Spacer()
                                CozyGlossyActionButton(title: language == .vi ? "Cất túi" : "Store", palette: .honeyAmber) {
                                    onRemovePlacedDecoration(placed.id)
                                }
                            }
                            .padding(12)
                            .background(Color(hex: "#FFFBF0"))
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.8))
                        }
                    }
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 16)
        }
    }

    @ViewBuilder
    private func emptyCard(
        artName: String,
        message: String,
        ctaTitle: String?,
        ctaAction: (() -> Void)?
    ) -> some View {
        VStack(spacing: 12) {
            FarmArtImage(name: artName, size: 72)
                .opacity(0.85)
            Text(message)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(CozyTheme.espressoOutline.opacity(0.75))
                .multilineTextAlignment(.center)
            if let ctaTitle, let ctaAction {
                CozyGlossyActionButton(title: ctaTitle, palette: .honeyAmber) {
                    ctaAction()
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(Color(hex: "#FFFBF0"))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.8))
    }
}

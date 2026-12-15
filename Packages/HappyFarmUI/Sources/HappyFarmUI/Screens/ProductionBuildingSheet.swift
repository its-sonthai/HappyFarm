import HappyFarmCore
import HappyFarmSpriteKit
import SwiftUI

public struct ProductionBuildingSheet: View {
    public let building: ProductionBuildingState
    public let state: FarmState
    public let catalog: GameCatalog
    public let now: Date
    public let onEnqueue: (String) -> Void
    public let onCollect: () -> Void
    public let onSpeedUp: () -> Void
    public let onUnlockSlot: () -> Void
    public let onUpgrade: () -> Void
    public let onClose: () -> Void

    public init(
        building: ProductionBuildingState,
        state: FarmState,
        catalog: GameCatalog,
        now: Date,
        onEnqueue: @escaping (String) -> Void,
        onCollect: @escaping () -> Void,
        onSpeedUp: @escaping () -> Void,
        onUnlockSlot: @escaping () -> Void,
        onUpgrade: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.building = building
        self.state = state
        self.catalog = catalog
        self.now = now
        self.onEnqueue = onEnqueue
        self.onCollect = onCollect
        self.onSpeedUp = onSpeedUp
        self.onUnlockSlot = onUnlockSlot
        self.onUpgrade = onUpgrade
        self.onClose = onClose
    }

    private var language: AppLanguage { state.player.language }
    private var buildingDef: ProductionBuildingDefinition? { catalog.building(id: building.buildingId) }
    private var maxSlots: Int {
        ProductionEngine.effectiveMaxQueueSlots(for: building, perks: state.player.unlockedPerks)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    outputTraySection
                    queueSection
                    upgradeSection
                    recipesSection
                }
                .padding()
            }
            .background(Color(hex: "#FBF1D9").ignoresSafeArea())
            .navigationTitle(buildingDef?.name.text(for: language) ?? building.buildingId)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language == .vi ? "Đóng" : "Close") { onClose() }
                        .foregroundStyle(CozyTheme.espressoOutline)
                }
            }
        }
    }

    @ViewBuilder
    private var outputTraySection: some View {
        if !building.completedOutputs.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    FarmArtImage(name: "ui_harvest_basket", size: 22)
                    Text(language == .vi ? "Thành phẩm sẵn sàng (\(building.completedOutputs.count))" : "Ready to Collect (\(building.completedOutputs.count))")
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline)
                    Spacer()
                    CozyGlossyActionButton(title: language == .vi ? "Nhặt 1 món" : "Collect Next", palette: .honeyAmber) {
                        CozyHaptics.success()
                        onCollect()
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(building.completedOutputs.enumerated()), id: \.offset) { _, stack in
                            let itemDef = catalog.item(id: stack.itemId)
                            let name = itemDef?.name.text(for: language) ?? stack.itemId
                            HStack(spacing: 5) {
                                if let itemDef {
                                    FarmArtImage(name: FarmArtCatalog.itemSpriteName(for: itemDef), size: 20)
                                }
                                Text("\(name) ×\(stack.quantity)")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundStyle(CozyTheme.espressoOutline)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(CozyTheme.leafGreen.opacity(0.16))
                            .clipShape(Capsule())
                        }
                    }
                }
            }
            .padding(12)
            .background(Color(hex: "#FFFBF0"))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(CozyTheme.honeyAmber, lineWidth: 2.2))
        }
    }

    @ViewBuilder
    private var queueSection: some View {
        let activeSnapshot = ProductionEngine.activeJobSnapshot(for: building, catalog: catalog, at: now)

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                FarmArtImage(name: FarmArtCatalog.buildingSpriteName(buildingId: building.buildingId), size: 30)
                Text(
                    language == .vi
                        ? "Hàng đợi (\(building.queue.count)/\(maxSlots))"
                        : "Queue (\(building.queue.count)/\(maxSlots))"
                )
                .font(.system(size: 14, weight: .heavy, design: .rounded))
                .foregroundStyle(CozyTheme.espressoOutline)
                Spacer()

                if let def = buildingDef, building.unlockedQueueSlots < def.maxQueueSlots {
                    let costIdx = building.unlockedQueueSlots - def.defaultQueueSlots
                    if costIdx >= 0, costIdx < def.slotGemCosts.count {
                        let gemCost = def.slotGemCosts[costIdx]
                        Button {
                            CozyHaptics.lightTap()
                            onUnlockSlot()
                        } label: {
                            HStack(spacing: 4) {
                                Text("+ Slot")
                                FarmArtImage(name: "ui_gem", size: 14)
                                Text("\(gemCost)")
                            }
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(state.player.gems >= gemCost ? CozyTheme.gemViolet : Color(hex: "#D4C5AA"))
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(CozyPressButtonStyle())
                        .disabled(state.player.gems < gemCost)
                    }
                }
            }

            if let snapshot = activeSnapshot,
               let recipe = catalog.recipe(id: snapshot.recipeId),
               let outItem = catalog.item(id: recipe.output.itemId) {
                let gemCost = EconomyLedger.speedUpGemCost(
                    remainingSeconds: snapshot.remainingSeconds,
                    freeThresholdSeconds: catalog.world.freeSpeedUpThresholdSeconds
                )

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        FarmArtImage(name: FarmArtCatalog.itemSpriteName(for: outItem), size: 22)
                        Text("\(outItem.name.text(for: language)) ×\(recipe.output.quantity)")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline)
                        Spacer()
                        if snapshot.isPausedForFullTray {
                            Text(language == .vi ? "Khay đầy — Hãy nhặt hàng!" : "Tray full — Collect output!")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(CozyTheme.softCoral)
                        } else {
                            Text(DurationFormatter.countdown(seconds: snapshot.remainingSeconds))
                                .font(.system(size: 13, weight: .heavy, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(CozyTheme.leafGreen)
                        }
                    }

                    ProgressView(value: snapshot.progress)
                        .tint(CozyTheme.honeyAmber)

                    if !snapshot.isPausedForFullTray {
                        HStack {
                            Spacer()
                            Button {
                                CozyHaptics.lightTap()
                                onSpeedUp()
                            } label: {
                                HStack(spacing: 4) {
                                    FarmArtImage(name: gemCost == 0 ? "ui_speedup" : "ui_gem", size: 15)
                                    Text(
                                        gemCost == 0
                                            ? (language == .vi ? "Xong ngay (Miễn phí!)" : "Finish (Free!)")
                                            : (language == .vi ? "Tăng tốc (\(gemCost))" : "Speed Up (\(gemCost))")
                                    )
                                }
                                .font(.system(size: 11, weight: .heavy, design: .rounded))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(gemCost == 0 ? CozyTheme.leafGreen : CozyTheme.gemViolet)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(CozyPressButtonStyle())
                        }
                    }
                }

                if building.queue.count > 1 {
                    Text(
                        language == .vi
                            ? "Đang chờ tiếp theo: \(building.queue.count - 1) món"
                            : "Waiting next in queue: \(building.queue.count - 1)"
                    )
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.65))
                }
            } else {
                Text(language == .vi ? "Chọn công thức bên dưới để bắt đầu chế biến." : "Pick a recipe below to start crafting.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.65))
            }
        }
        .padding(12)
        .background(Color(hex: "#FFFBF0"))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 2))
    }

    @ViewBuilder
    private var upgradeSection: some View {
        if let def = buildingDef, let nextTier = def.tierSpec(for: building.upgradeLevel + 1) {
            let canUpgrade = state.player.level >= nextTier.requiredLevel && state.player.coins >= nextTier.upgradeCostCoins
            let speedReduction = Int(((1.0 - nextTier.speedMultiplier) * 100).rounded())

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(language == .vi ? "Nâng cấp Bậc \(nextTier.level) (-\(speedReduction)% thời gian)" : "Upgrade to Lv \(nextTier.level) (-\(speedReduction)% craft time)")
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline)
                    Text(language == .vi ? "Yêu cầu Cấp \(nextTier.requiredLevel) • \(nextTier.upgradeCostCoins) Xu" : "Requires Lv \(nextTier.requiredLevel) • \(nextTier.upgradeCostCoins) Coins")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline.opacity(0.65))
                }
                Spacer()
                CozyGlossyActionButton(title: language == .vi ? "Nâng cấp" : "Upgrade", palette: .honeyAmber, enabled: canUpgrade) {
                    CozyHaptics.success()
                    onUpgrade()
                }
            }
            .padding(12)
            .background(Color(hex: "#FFFBF0"))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.8))
        }
    }

    private var recipesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(language == .vi ? "Công thức chế biến" : "Recipes")
                .font(.system(size: 15, weight: .heavy, design: .rounded))
                .foregroundStyle(CozyTheme.espressoOutline)

            ForEach(catalog.recipes(forBuilding: building.buildingId).sorted { $0.unlockLevel < $1.unlockLevel }) { recipe in
                recipeRow(recipe: recipe)
            }
        }
    }

    @ViewBuilder
    private func recipeRow(recipe: RecipeDefinition) -> some View {
        let isUnlocked = state.player.level >= recipe.unlockLevel
        let outItem = catalog.item(id: recipe.output.itemId)
        let duration = ProductionEngine.effectiveCraftDuration(for: recipe, building: building, catalog: catalog)
        let hasAllInputs = recipe.inputs.allSatisfy { state.storage.quantity(of: $0.itemId) >= $0.quantity }
        let hasQueueRoom = building.queue.count < maxSlots
        let canCraft = isUnlocked && hasAllInputs && hasQueueRoom

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                if let outItem {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(hex: "#F4E2BC"))
                            .frame(width: 46, height: 46)
                        FarmArtImage(name: FarmArtCatalog.itemSpriteName(for: outItem), size: 36)
                            .opacity(isUnlocked ? 1.0 : 0.4)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("\(outItem?.name.text(for: language) ?? recipe.output.itemId) ×\(recipe.output.quantity)")
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline)
                    Text(
                        language == .vi
                            ? "\(DurationFormatter.shortLabel(seconds: duration, language: .vi)) • Bán \(outItem?.baseSellPrice ?? 0) Xu • +\(recipe.craftXP) XP"
                            : "\(DurationFormatter.shortLabel(seconds: duration, language: .en)) • Sell \(outItem?.baseSellPrice ?? 0) • +\(recipe.craftXP) XP"
                    )
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.7))
                }
                Spacer()

                if isUnlocked {
                    CozyGlossyActionButton(title: language == .vi ? "Chế biến" : "Craft", palette: .leafGreen, enabled: canCraft) {
                        onEnqueue(recipe.id)
                    }
                } else {
                    HStack(spacing: 4) {
                        FarmArtImage(name: "ui_lock", size: 15)
                        Text("Lv \(recipe.unlockLevel)")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.6))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(hex: "#EADBC0"))
                    .clipShape(Capsule())
                }
            }

            HStack(spacing: 6) {
                ForEach(recipe.inputs, id: \.itemId) { input in
                    let have = state.storage.quantity(of: input.itemId)
                    let ok = have >= input.quantity
                    let itemDef = catalog.item(id: input.itemId)
                    let name = itemDef?.name.text(for: language) ?? input.itemId
                    HStack(spacing: 4) {
                        if let itemDef {
                            FarmArtImage(name: FarmArtCatalog.itemSpriteName(for: itemDef), size: 15)
                        }
                        Text("\(name) \(have)/\(input.quantity)")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(ok ? CozyTheme.leafGreen.opacity(0.16) : CozyTheme.softCoral.opacity(0.16))
                    .foregroundStyle(ok ? CozyTheme.leafGreen : CozyTheme.softCoral)
                    .clipShape(Capsule())
                }
            }
        }
        .padding(12)
        .background(Color(hex: "#FFFBF0"))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.8))
    }
}

import HappyFarmCore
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
            .background(CozyTheme.vanillaCream.ignoresSafeArea())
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
                    Text(language == .vi ? "Thành phẩm sẵn sàng (\(building.completedOutputs.count))" : "Ready to Collect (\(building.completedOutputs.count))")
                        .font(.subheadline.bold())
                        .foregroundStyle(CozyTheme.espressoOutline)
                    Spacer()
                    Button {
                        CozyHaptics.success()
                        onCollect()
                    } label: {
                        Label(language == .vi ? "Nhặt 1 món" : "Collect Next", systemImage: "tray.and.arrow.down.fill")
                            .font(.caption.bold())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(CozyTheme.honeyAmber)
                            .foregroundStyle(CozyTheme.espressoOutline)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(CozyPressButtonStyle())
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(building.completedOutputs.enumerated()), id: \.offset) { _, stack in
                            let name = catalog.item(id: stack.itemId)?.name.text(for: language) ?? stack.itemId
                            Text("\(name) ×\(stack.quantity)")
                                .font(.caption.bold())
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(CozyTheme.leafGreen.opacity(0.18))
                                .foregroundStyle(CozyTheme.espressoOutline)
                                .clipShape(Capsule())
                        }
                    }
                }
            }
            .padding(12)
            .background(CozyTheme.warmCard)
            .clipShape(RoundedRectangle(cornerRadius: CozyTheme.cornerRadiusCard))
            .overlay(
                RoundedRectangle(cornerRadius: CozyTheme.cornerRadiusCard)
                    .stroke(CozyTheme.honeyAmber, lineWidth: 2)
            )
        }
    }

    @ViewBuilder
    private var queueSection: some View {
        let activeSnapshot = ProductionEngine.activeJobSnapshot(for: building, catalog: catalog, at: now)

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(
                    language == .vi
                        ? "Hàng đợi sản xuất (\(building.queue.count)/\(maxSlots))"
                        : "Production Queue (\(building.queue.count)/\(maxSlots))"
                )
                .font(.subheadline.bold())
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
                            Text("+ Slot (\(gemCost) 💎)")
                                .font(.caption2.bold())
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(CozyTheme.gemViolet)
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
                    HStack {
                        Text("\(outItem.name.text(for: language)) ×\(recipe.output.quantity)")
                            .font(.caption.bold())
                            .foregroundStyle(CozyTheme.espressoOutline)
                        Spacer()
                        if snapshot.isPausedForFullTray {
                            Text(language == .vi ? "Khay đầy — Hãy nhặt hàng!" : "Tray full — Collect output!")
                                .font(.caption2.bold())
                                .foregroundStyle(CozyTheme.softCoral)
                        } else {
                            Text(DurationFormatter.countdown(seconds: snapshot.remainingSeconds))
                                .font(.caption.monospacedDigit().bold())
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
                                Text(
                                    gemCost == 0
                                        ? (language == .vi ? "Xong ngay (Miễn phí!)" : "Finish (Free!)")
                                        : (language == .vi ? "Tăng tốc (\(gemCost) 💎)" : "Speed Up (\(gemCost) 💎)")
                                )
                                .font(.caption2.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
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
                    .font(.caption2)
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.65))
                }
            } else {
                Text(language == .vi ? "Chọn công thức bên dưới để bắt đầu chế biến." : "Pick a recipe below to start crafting.")
                    .font(.caption)
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.65))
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

    @ViewBuilder
    private var upgradeSection: some View {
        if let def = buildingDef, let nextTier = def.tierSpec(for: building.upgradeLevel + 1) {
            let canUpgrade = state.player.level >= nextTier.requiredLevel && state.player.coins >= nextTier.upgradeCostCoins
            let speedReduction = Int(((1.0 - nextTier.speedMultiplier) * 100).rounded())

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(language == .vi ? "Nâng cấp Bậc \(nextTier.level) (-\(speedReduction)% thời gian)" : "Upgrade to Lv \(nextTier.level) (-\(speedReduction)% craft time)")
                        .font(.caption.bold())
                        .foregroundStyle(CozyTheme.espressoOutline)
                    Text(language == .vi ? "Yêu cầu Cấp \(nextTier.requiredLevel) • \(nextTier.upgradeCostCoins) Xu" : "Requires Lv \(nextTier.requiredLevel) • \(nextTier.upgradeCostCoins) Coins")
                        .font(.caption2)
                        .foregroundStyle(CozyTheme.espressoOutline.opacity(0.65))
                }
                Spacer()
                Button {
                    CozyHaptics.success()
                    onUpgrade()
                } label: {
                    Text(language == .vi ? "Nâng cấp" : "Upgrade")
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(canUpgrade ? CozyTheme.honeyAmber : CozyTheme.espressoOutline.opacity(0.12))
                        .foregroundStyle(canUpgrade ? CozyTheme.espressoOutline : CozyTheme.espressoOutline.opacity(0.45))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(CozyPressButtonStyle())
                .disabled(!canUpgrade)
            }
            .padding(12)
            .background(CozyTheme.warmCard)
            .clipShape(RoundedRectangle(cornerRadius: CozyTheme.cornerRadiusCard))
        }
    }

    private var recipesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(language == .vi ? "Công thức chế biến" : "Recipes")
                .font(.subheadline.bold())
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
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(outItem?.name.text(for: language) ?? recipe.output.itemId) ×\(recipe.output.quantity)")
                        .font(.subheadline.bold())
                        .foregroundStyle(CozyTheme.espressoOutline)
                    Text(
                        language == .vi
                            ? "\(DurationFormatter.shortLabel(seconds: duration, language: .vi)) • Bán \(outItem?.baseSellPrice ?? 0) Xu • +\(recipe.craftXP) XP"
                            : "\(DurationFormatter.shortLabel(seconds: duration, language: .en)) • Sell \(outItem?.baseSellPrice ?? 0) • +\(recipe.craftXP) XP"
                    )
                    .font(.caption2)
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.7))
                }
                Spacer()

                if isUnlocked {
                    Button {
                        CozyHaptics.lightTap()
                        onEnqueue(recipe.id)
                    } label: {
                        Text(language == .vi ? "Chế biến" : "Craft")
                            .font(.caption.bold())
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(canCraft ? CozyTheme.leafGreen : CozyTheme.espressoOutline.opacity(0.12))
                            .foregroundStyle(canCraft ? .white : CozyTheme.espressoOutline.opacity(0.45))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(CozyPressButtonStyle())
                    .disabled(!canCraft)
                } else {
                    Label("Lv \(recipe.unlockLevel)", systemImage: "lock.fill")
                        .font(.caption.bold())
                        .foregroundStyle(CozyTheme.espressoOutline.opacity(0.55))
                }
            }

            // Ingredient requirements chips
            HStack(spacing: 6) {
                ForEach(recipe.inputs, id: \.itemId) { input in
                    let have = state.storage.quantity(of: input.itemId)
                    let ok = have >= input.quantity
                    let name = catalog.item(id: input.itemId)?.name.text(for: language) ?? input.itemId
                    Text("\(name) \(have)/\(input.quantity)")
                        .font(.caption2.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(ok ? CozyTheme.leafGreen.opacity(0.16) : CozyTheme.softCoral.opacity(0.16))
                        .foregroundStyle(ok ? CozyTheme.leafGreen : CozyTheme.softCoral)
                        .clipShape(Capsule())
                }
            }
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

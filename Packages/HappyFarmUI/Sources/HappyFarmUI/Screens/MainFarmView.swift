import HappyFarmCore
import HappyFarmSpriteKit
import SwiftUI

public struct MainFarmView: View {
    public let state: FarmState
    public let catalog: GameCatalog
    public let scene: FarmScene
    public let now: Date
    public let activeTool: FarmInteractionTool
    public let selectedPlotId: UUID?
    public let toastMessage: String?
    public let toastIsError: Bool

    public let onSelectTool: (FarmInteractionTool) -> Void
    public let onDispatch: (FarmCommand) -> Void
    public let onDismissInspector: () -> Void
    public let onRecenterCamera: () -> Void

    @State private var showSeedShop = false
    @State private var showSilo = false

    public init(
        state: FarmState,
        catalog: GameCatalog,
        scene: FarmScene,
        now: Date,
        activeTool: FarmInteractionTool,
        selectedPlotId: UUID?,
        toastMessage: String?,
        toastIsError: Bool,
        onSelectTool: @escaping (FarmInteractionTool) -> Void,
        onDispatch: @escaping (FarmCommand) -> Void,
        onDismissInspector: @escaping () -> Void,
        onRecenterCamera: @escaping () -> Void
    ) {
        self.state = state
        self.catalog = catalog
        self.scene = scene
        self.now = now
        self.activeTool = activeTool
        self.selectedPlotId = selectedPlotId
        self.toastMessage = toastMessage
        self.toastIsError = toastIsError
        self.onSelectTool = onSelectTool
        self.onDispatch = onDispatch
        self.onDismissInspector = onDismissInspector
        self.onRecenterCamera = onRecenterCamera
    }

    private var language: AppLanguage { state.player.language }

    private var plotsNeedingWater: Int {
        state.world.plots.values.reduce(into: 0) { count, plot in
            if case .planted = plot.stage { count += 1 }
        }
    }

    private var plotsReadyToHarvest: Int {
        state.world.plots.values.reduce(into: 0) { count, plot in
            if case .readyToHarvest = plot.stage { count += 1 }
        }
    }

    private var siloUsed: Int {
        state.storage.usedCapacity(for: .silo, catalog: catalog)
    }

    private var xpFraction: Double {
        guard let lv = catalog.level(state.player.level), lv.xpRequiredForNext > 0 else { return 1.0 }
        return min(1.0, Double(state.player.xp) / Double(lv.xpRequiredForNext))
    }

    public var body: some View {
        ZStack {
            FarmCanvasView(scene: scene, activeTool: activeTool)
                .ignoresSafeArea()

            VStack(spacing: 10) {
                topHUD

                if let toastMessage {
                    CozyToastBanner(message: toastMessage, isError: toastIsError)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                Spacer()

                if let selectedPlotId, let plot = state.world.plots[selectedPlotId] {
                    PlotInspectorCard(
                        plot: plot,
                        state: state,
                        catalog: catalog,
                        now: now,
                        onPlant: { cropId in
                            onDispatch(.plantCrop(plotId: plot.id, cropId: cropId))
                        },
                        onWater: {
                            onDispatch(.waterPlot(plotId: plot.id))
                        },
                        onHarvest: {
                            onDispatch(.harvestPlot(plotId: plot.id))
                        },
                        onSpeedUp: {
                            onDispatch(.speedUpPlot(plotId: plot.id))
                        },
                        onOpenSeedShop: {
                            showSeedShop = true
                        },
                        onDismiss: onDismissInspector
                    )
                    .padding(.horizontal)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                bottomDock
            }
            .padding(.vertical, 8)
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: selectedPlotId)
            .animation(.easeInOut(duration: 0.25), value: toastMessage)
        }
        .sheet(isPresented: $showSeedShop) {
            SeedShopSheet(
                state: state,
                catalog: catalog,
                onBuySeed: { cropId, qty in
                    onDispatch(.buySeed(cropId: cropId, quantity: qty))
                },
                onClose: { showSeedShop = false }
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showSilo) {
            QuickSiloSheet(
                state: state,
                catalog: catalog,
                onSellItem: { itemId, qty in
                    onDispatch(.sellItemDirectly(itemId: itemId, quantity: qty))
                },
                onClose: { showSilo = false }
            )
            .presentationDetents([.medium, .large])
        }
    }

    private var topHUD: some View {
        HStack(spacing: 8) {
            // Level & XP Progress Pill
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(CozyTheme.honeyAmber)
                        .frame(width: 32, height: 32)
                        .overlay(Circle().stroke(CozyTheme.espressoOutline, lineWidth: 2))
                    Text("\(state.player.level)")
                        .font(.caption.bold())
                        .foregroundStyle(CozyTheme.espressoOutline)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(state.player.farmName)
                        .font(.caption2.bold())
                        .foregroundStyle(CozyTheme.espressoOutline)
                        .lineLimit(1)
                    ProgressView(value: xpFraction)
                        .tint(CozyTheme.leafGreen)
                        .frame(width: 68)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(CozyTheme.vanillaCream.opacity(0.95))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(CozyTheme.espressoOutline.opacity(0.25), lineWidth: 1.5))

            Spacer()

            currencyPill(icon: "dollarsign.circle.fill", value: "\(state.player.coins)", tint: CozyTheme.honeyAmber)
            currencyPill(icon: "diamond.fill", value: "\(state.player.gems)", tint: CozyTheme.gemViolet)

            Button {
                CozyHaptics.lightTap()
                onDispatch(.setLanguage(language == .vi ? .en : .vi))
            } label: {
                Text(language == .vi ? "VI" : "EN")
                    .font(.caption.bold())
                    .frame(width: 36, height: 36)
                    .background(CozyTheme.vanillaCream.opacity(0.95))
                    .foregroundStyle(CozyTheme.espressoOutline)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(CozyTheme.espressoOutline.opacity(0.25), lineWidth: 1.5))
            }
            .buttonStyle(CozyPressButtonStyle())
        }
        .padding(.horizontal, 12)
    }

    private var bottomDock: some View {
        VStack(spacing: 8) {
            // Sweep Tool & Quick Seed Ribbon
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    toolChip(
                        title: language == .vi ? "Chọn" : "Hand",
                        systemImage: "hand.tap.fill",
                        tint: CozyTheme.espressoOutline,
                        badge: 0,
                        isSelected: activeTool == .inspect
                    ) {
                        onSelectTool(.inspect)
                    }

                    toolChip(
                        title: language == .vi ? "Tưới" : "Water",
                        systemImage: "drop.fill",
                        tint: CozyTheme.skyBlue,
                        badge: plotsNeedingWater,
                        isSelected: activeTool == .water
                    ) {
                        onSelectTool(.water)
                    }

                    toolChip(
                        title: language == .vi ? "Thu hoạch" : "Harvest",
                        systemImage: "scissors",
                        tint: CozyTheme.honeyAmber,
                        badge: plotsReadyToHarvest,
                        isSelected: activeTool == .harvest
                    ) {
                        onSelectTool(.harvest)
                    }

                    if state.world.availablePlotsToPlace > 0 {
                        toolChip(
                            title: language == .vi ? "Đặt ô đất" : "New Plot",
                            systemImage: "plus.square.dashed",
                            tint: CozyTheme.leafGreen,
                            badge: state.world.availablePlotsToPlace,
                            isSelected: activeTool == .placeNewPlot
                        ) {
                            onSelectTool(.placeNewPlot)
                        }
                    }

                    Divider()
                        .frame(height: 24)

                    ForEach(catalog.crops.filter { state.player.level >= $0.unlockLevel }) { crop in
                        let qty = state.storage.quantity(of: crop.seedItemId)
                        let isSelected = activeTool == .plant(cropId: crop.id)
                        Button {
                            CozyHaptics.lightTap()
                            if qty > 0 {
                                onSelectTool(.plant(cropId: crop.id))
                            } else {
                                showSeedShop = true
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(Color(hex: crop.accentColorHex))
                                    .frame(width: 14, height: 14)
                                    .overlay(Circle().stroke(CozyTheme.espressoOutline, lineWidth: 1.2))
                                Text(crop.name.text(for: language))
                                    .font(.caption.bold())
                                    .foregroundStyle(CozyTheme.espressoOutline)
                                Text("×\(qty)")
                                    .font(.caption2.bold())
                                    .foregroundStyle(qty > 0 ? CozyTheme.leafGreen : CozyTheme.softCoral)
                            }
                            .padding(.horizontal, 12)
                            .frame(minHeight: CozyTheme.minTouchTarget)
                            .background(isSelected ? CozyTheme.honeyAmber : CozyTheme.vanillaCream.opacity(0.95))
                            .clipShape(Capsule())
                            .overlay(
                                Capsule().stroke(
                                    isSelected ? CozyTheme.espressoOutline : CozyTheme.espressoOutline.opacity(0.25),
                                    lineWidth: isSelected ? 2.2 : 1.5
                                )
                            )
                        }
                        .buttonStyle(CozyPressButtonStyle())
                    }
                }
                .padding(.horizontal, 12)
            }

            // Primary Action Bar (100% Real Actions)
            HStack(spacing: 10) {
                primaryDockButton(
                    title: language == .vi ? "Hạt Giống" : "Seed Shop",
                    systemImage: "bag.fill",
                    tint: CozyTheme.leafGreen
                ) {
                    showSeedShop = true
                }

                primaryDockButton(
                    title: "Silo \(siloUsed)/\(state.storage.siloCapacity)",
                    systemImage: "shippingbox.fill",
                    tint: CozyTheme.honeyAmber
                ) {
                    showSilo = true
                }

                Button {
                    CozyHaptics.lightTap()
                    onRecenterCamera()
                } label: {
                    Image(systemName: "scope")
                        .font(.headline)
                        .frame(width: 48, height: 48)
                        .background(CozyTheme.vanillaCream.opacity(0.95))
                        .foregroundStyle(CozyTheme.espressoOutline)
                        .clipShape(RoundedRectangle(cornerRadius: CozyTheme.cornerRadiusButton))
                        .overlay(
                            RoundedRectangle(cornerRadius: CozyTheme.cornerRadiusButton)
                                .stroke(CozyTheme.espressoOutline.opacity(0.25), lineWidth: 1.5)
                        )
                }
                .buttonStyle(CozyPressButtonStyle())
            }
            .padding(.horizontal, 12)
        }
    }

    private func currencyPill(icon: String, value: String, tint: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .foregroundStyle(tint)
            Text(value)
                .font(.caption.bold().monospacedDigit())
                .foregroundStyle(CozyTheme.espressoOutline)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(CozyTheme.vanillaCream.opacity(0.95))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(CozyTheme.espressoOutline.opacity(0.25), lineWidth: 1.5))
    }

    private func toolChip(
        title: String,
        systemImage: String,
        tint: Color,
        badge: Int,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            CozyHaptics.lightTap()
            action()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .foregroundStyle(isSelected ? CozyTheme.espressoOutline : tint)
                Text(title)
                    .font(.caption.bold())
                    .foregroundStyle(CozyTheme.espressoOutline)
                if badge > 0 {
                    Text("\(badge)")
                        .font(.caption2.bold())
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(CozyTheme.softCoral)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 12)
            .frame(minHeight: CozyTheme.minTouchTarget)
            .background(isSelected ? CozyTheme.honeyAmber : CozyTheme.vanillaCream.opacity(0.95))
            .clipShape(Capsule())
            .overlay(
                Capsule().stroke(
                    isSelected ? CozyTheme.espressoOutline : CozyTheme.espressoOutline.opacity(0.25),
                    lineWidth: isSelected ? 2.2 : 1.5
                )
            )
        }
        .buttonStyle(CozyPressButtonStyle())
    }

    private func primaryDockButton(
        title: String,
        systemImage: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            CozyHaptics.lightTap()
            action()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .foregroundStyle(tint)
                Text(title)
                    .font(.subheadline.bold())
                    .foregroundStyle(CozyTheme.espressoOutline)
            }
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(CozyTheme.vanillaCream.opacity(0.96))
            .clipShape(RoundedRectangle(cornerRadius: CozyTheme.cornerRadiusButton))
            .overlay(
                RoundedRectangle(cornerRadius: CozyTheme.cornerRadiusButton)
                    .stroke(CozyTheme.espressoOutline.opacity(0.25), lineWidth: 1.8)
            )
            .shadow(color: CozyTheme.espressoOutline.opacity(0.14), radius: 4, y: 2)
        }
        .buttonStyle(CozyPressButtonStyle())
    }
}

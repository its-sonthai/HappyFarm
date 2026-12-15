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
    public let selectedPenId: UUID?
    public let selectedBuildingId: UUID?
    public let toastMessage: String?
    public let toastIsError: Bool

    public let onSelectTool: (FarmInteractionTool) -> Void
    public let onDispatch: (FarmCommand) -> Void
    public let onOpenBuilding: (UUID) -> Void
    public let onDismissSelection: () -> Void
    public let onRecenterCamera: () -> Void

    @State private var showSeedShop = false
    @State private var showAnimalShop = false
    @State private var showFactoryDirectory = false
    @State private var showStorage = false

    public init(
        state: FarmState,
        catalog: GameCatalog,
        scene: FarmScene,
        now: Date,
        activeTool: FarmInteractionTool,
        selectedPlotId: UUID?,
        selectedPenId: UUID?,
        selectedBuildingId: UUID?,
        toastMessage: String?,
        toastIsError: Bool,
        onSelectTool: @escaping (FarmInteractionTool) -> Void,
        onDispatch: @escaping (FarmCommand) -> Void,
        onOpenBuilding: @escaping (UUID) -> Void,
        onDismissSelection: @escaping () -> Void,
        onRecenterCamera: @escaping () -> Void
    ) {
        self.state = state
        self.catalog = catalog
        self.scene = scene
        self.now = now
        self.activeTool = activeTool
        self.selectedPlotId = selectedPlotId
        self.selectedPenId = selectedPenId
        self.selectedBuildingId = selectedBuildingId
        self.toastMessage = toastMessage
        self.toastIsError = toastIsError
        self.onSelectTool = onSelectTool
        self.onDispatch = onDispatch
        self.onOpenBuilding = onOpenBuilding
        self.onDismissSelection = onDismissSelection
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

    private var xpFraction: Double {
        guard let lv = catalog.level(state.player.level), lv.xpRequiredForNext > 0 else { return 1.0 }
        return min(1.0, Double(state.player.xp) / Double(lv.xpRequiredForNext))
    }

    private var buildingSheetBinding: Binding<Bool> {
        Binding(
            get: { selectedBuildingId != nil && state.world.buildings[selectedBuildingId!] != nil },
            set: { isPresented in
                if !isPresented { onDismissSelection() }
            }
        )
    }

    public var body: some View {
        ZStack {
            FarmCanvasView(scene: scene, activeTool: activeTool)
                .ignoresSafeArea()

            VStack(spacing: 10) {
                topHUD

                if activeTool.isPlacementTool {
                    placementBanner
                        .transition(.move(edge: .top).combined(with: .opacity))
                } else if let toastMessage {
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
                        onDismiss: onDismissSelection
                    )
                    .padding(.horizontal)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if let selectedPenId, let pen = state.world.pens[selectedPenId] {
                    PenInspectorCard(
                        pen: pen,
                        state: state,
                        catalog: catalog,
                        now: now,
                        onFeedAll: {
                            onDispatch(.feedAllHungryAnimals(penId: pen.id))
                        },
                        onCollectAll: {
                            onDispatch(.collectAllAnimalProducts(penId: pen.id))
                        },
                        onBuyAnimal: {
                            onDispatch(.buyAnimal(penId: pen.id))
                        },
                        onUpgradePen: {
                            onDispatch(.upgradeAnimalPen(penId: pen.id))
                        },
                        onDismiss: onDismissSelection
                    )
                    .padding(.horizontal)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                bottomDock
            }
            .padding(.vertical, 8)
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: selectedPlotId)
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: selectedPenId)
            .animation(.easeInOut(duration: 0.22), value: toastMessage)
            .animation(.easeInOut(duration: 0.22), value: activeTool)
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
        .sheet(isPresented: $showAnimalShop) {
            AnimalShopSheet(
                state: state,
                catalog: catalog,
                onStartPlacePen: { animalId in
                    showAnimalShop = false
                    onSelectTool(.placeAnimalPen(animalId: animalId))
                },
                onBuyAnimal: { penId in
                    onDispatch(.buyAnimal(penId: penId))
                },
                onUpgradePen: { penId in
                    onDispatch(.upgradeAnimalPen(penId: penId))
                },
                onClose: { showAnimalShop = false }
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showFactoryDirectory) {
            FactoryDirectorySheet(
                state: state,
                catalog: catalog,
                onStartPlaceBuilding: { buildingId in
                    showFactoryDirectory = false
                    onSelectTool(.placeProductionBuilding(buildingId: buildingId))
                },
                onOpenBuilding: { instanceId in
                    showFactoryDirectory = false
                    onOpenBuilding(instanceId)
                },
                onClose: { showFactoryDirectory = false }
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showStorage) {
            StorageSheet(
                state: state,
                catalog: catalog,
                onSellItem: { itemId, qty in
                    onDispatch(.sellItemDirectly(itemId: itemId, quantity: qty))
                },
                onClose: { showStorage = false }
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: buildingSheetBinding) {
            if let buildingId = selectedBuildingId, let building = state.world.buildings[buildingId] {
                ProductionBuildingSheet(
                    building: building,
                    state: state,
                    catalog: catalog,
                    now: now,
                    onEnqueue: { recipeId in
                        onDispatch(.enqueueRecipe(buildingInstanceId: building.id, recipeId: recipeId))
                    },
                    onCollect: {
                        onDispatch(.collectProductionOutput(buildingInstanceId: building.id))
                    },
                    onSpeedUp: {
                        onDispatch(.speedUpProduction(buildingInstanceId: building.id))
                    },
                    onUnlockSlot: {
                        onDispatch(.unlockProductionQueueSlot(buildingInstanceId: building.id))
                    },
                    onUpgrade: {
                        onDispatch(.upgradeProductionBuilding(buildingInstanceId: building.id))
                    },
                    onClose: onDismissSelection
                )
                .presentationDetents([.medium, .large])
            }
        }
    }

    private var placementBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "hammer.fill")
                .foregroundStyle(CozyTheme.honeyAmber)
            Text(placementHintText)
                .font(.caption.bold())
                .foregroundStyle(CozyTheme.espressoOutline)
            Button {
                CozyHaptics.lightTap()
                onSelectTool(.inspect)
            } label: {
                Text(language == .vi ? "Hủy" : "Cancel")
                    .font(.caption.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(CozyTheme.softCoral)
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
            }
            .buttonStyle(CozyPressButtonStyle())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(CozyTheme.vanillaCream.opacity(0.97))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(CozyTheme.honeyAmber, lineWidth: 2))
    }

    private var placementHintText: String {
        switch activeTool {
        case .placeNewPlot:
            return language == .vi ? "Chạm ô sáng để đặt Ô Đất mới" : "Tap a highlighted tile to place Plot"
        case .placeAnimalPen(let animalId):
            let name = catalog.animal(id: animalId)?.penName.text(for: language) ?? animalId
            return language == .vi ? "Chạm ô sáng để xây \(name)" : "Tap highlighted tile to build \(name)"
        case .placeProductionBuilding(let buildingId):
            let name = catalog.building(id: buildingId)?.name.text(for: language) ?? buildingId
            return language == .vi ? "Chạm ô sáng để xây \(name)" : "Tap highlighted tile to build \(name)"
        default:
            return ""
        }
    }

    private var topHUD: some View {
        HStack(spacing: 8) {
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
                        .frame(width: 64)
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
                        title: language == .vi ? "Thu" : "Harvest",
                        systemImage: "scissors",
                        tint: CozyTheme.honeyAmber,
                        badge: plotsReadyToHarvest,
                        isSelected: activeTool == .harvest
                    ) {
                        onSelectTool(.harvest)
                    }

                    if state.world.availablePlotsToPlace > 0 {
                        toolChip(
                            title: language == .vi ? "Đặt đất" : "New Plot",
                            systemImage: "plus.square.dashed",
                            tint: CozyTheme.leafGreen,
                            badge: state.world.availablePlotsToPlace,
                            isSelected: activeTool == .placeNewPlot
                        ) {
                            onSelectTool(.placeNewPlot)
                        }
                    }

                    Divider().frame(height: 24)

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

            HStack(spacing: 8) {
                compactDockButton(
                    title: language == .vi ? "Hạt" : "Seeds",
                    systemImage: "leaf.fill",
                    tint: CozyTheme.leafGreen
                ) {
                    showSeedShop = true
                }

                compactDockButton(
                    title: language == .vi ? "Thú" : "Animals",
                    systemImage: "pawprint.fill",
                    tint: CozyTheme.softCoral
                ) {
                    showAnimalShop = true
                }

                compactDockButton(
                    title: language == .vi ? "Nhà máy" : "Craft",
                    systemImage: "building.2.fill",
                    tint: CozyTheme.honeyAmber
                ) {
                    showFactoryDirectory = true
                }

                compactDockButton(
                    title: language == .vi ? "Kho" : "Storage",
                    systemImage: "shippingbox.fill",
                    tint: CozyTheme.skyBlue
                ) {
                    showStorage = true
                }

                Button {
                    CozyHaptics.lightTap()
                    onRecenterCamera()
                } label: {
                    Image(systemName: "scope")
                        .font(.headline)
                        .frame(width: 46, height: 50)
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

    private func compactDockButton(
        title: String,
        systemImage: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            CozyHaptics.lightTap()
            action()
        } label: {
            VStack(spacing: 3) {
                Image(systemName: systemImage)
                    .font(.subheadline)
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption2.bold())
                    .foregroundStyle(CozyTheme.espressoOutline)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 50)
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

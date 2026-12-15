import HappyFarmCore
import HappyFarmSpriteKit
import SwiftUI

public struct PlotInspectorCard: View {
    public let plot: FarmPlotState
    public let state: FarmState
    public let catalog: GameCatalog
    public let now: Date
    public let onPlant: (String) -> Void
    public let onWater: () -> Void
    public let onHarvest: () -> Void
    public let onSpeedUp: () -> Void
    public let onOpenSeedShop: () -> Void
    public let onDismiss: () -> Void

    public init(
        plot: FarmPlotState,
        state: FarmState,
        catalog: GameCatalog,
        now: Date,
        onPlant: @escaping (String) -> Void,
        onWater: @escaping () -> Void,
        onHarvest: @escaping () -> Void,
        onSpeedUp: @escaping () -> Void,
        onOpenSeedShop: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.plot = plot
        self.state = state
        self.catalog = catalog
        self.now = now
        self.onPlant = onPlant
        self.onWater = onWater
        self.onHarvest = onHarvest
        self.onSpeedUp = onSpeedUp
        self.onOpenSeedShop = onOpenSeedShop
        self.onDismiss = onDismiss
    }

    private var language: AppLanguage { state.player.language }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                if let cropId = plot.stage.cropId {
                    FarmArtImage(name: FarmArtCatalog.cropSpriteName(cropId: cropId), size: 28)
                } else {
                    FarmArtImage(name: "plot_soil_dry", size: 28)
                }
                Text(headerTitle)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline)
                Spacer()
                Button(action: onDismiss) {
                    FarmArtImage(name: "ui_close", size: 24)
                }
                .buttonStyle(CozyPressButtonStyle())
            }

            switch plot.stage {
            case .emptySoil:
                emptySoilBody

            case .planted(let cropId, _):
                HStack {
                    Text(
                        language == .vi
                            ? "\(cropName(cropId)) đã gieo. Tưới nước để cây bắt đầu lớn!"
                            : "\(cropName(cropId)) planted. Water it to start growing!"
                    )
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.8))
                    Spacer()
                    Button {
                        CozyHaptics.lightTap()
                        onWater()
                    } label: {
                        HStack(spacing: 6) {
                            FarmArtImage(name: "ui_water_can", size: 18)
                            Text(language == .vi ? "Tưới nước" : "Water")
                                .font(.system(size: 12, weight: .heavy, design: .rounded))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(CozyTheme.skyBlue)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(CozyTheme.espressoOutline.opacity(0.6), lineWidth: 1.5))
                    }
                    .buttonStyle(CozyPressButtonStyle())
                }

            case .growing(let cropId, _, _):
                if let snapshot = FarmingEngine.growthSnapshot(for: plot, catalog: catalog, at: now) {
                    let gemCost = EconomyLedger.speedUpGemCost(
                        remainingSeconds: snapshot.remainingSeconds,
                        freeThresholdSeconds: catalog.world.freeSpeedUpThresholdSeconds
                    )
                    VStack(spacing: 8) {
                        HStack {
                            Text(cropName(cropId))
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(CozyTheme.espressoOutline)
                            Spacer()
                            Text(DurationFormatter.countdown(seconds: snapshot.remainingSeconds))
                                .font(.system(size: 13, weight: .heavy, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(CozyTheme.leafGreen)
                        }
                        ProgressView(value: snapshot.progress)
                            .tint(CozyTheme.leafGreen)

                        HStack {
                            Spacer()
                            Button {
                                CozyHaptics.lightTap()
                                onSpeedUp()
                            } label: {
                                HStack(spacing: 5) {
                                    FarmArtImage(name: gemCost == 0 ? "ui_speedup" : "ui_gem", size: 16)
                                    Text(
                                        gemCost == 0
                                            ? (language == .vi ? "Xong ngay (Miễn phí!)" : "Finish Now (Free!)")
                                            : (language == .vi ? "Tăng tốc (\(gemCost))" : "Speed Up (\(gemCost))")
                                    )
                                }
                                .font(.system(size: 12, weight: .heavy, design: .rounded))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(gemCost == 0 ? CozyTheme.leafGreen : CozyTheme.gemViolet)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(CozyTheme.espressoOutline.opacity(0.6), lineWidth: 1.5))
                            }
                            .buttonStyle(CozyPressButtonStyle())
                        }
                    }
                }

            case .readyToHarvest(let cropId):
                HStack {
                    Text(
                        language == .vi
                            ? "\(cropName(cropId)) đã chín vàng!"
                            : "\(cropName(cropId)) is ready to harvest!"
                    )
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(CozyTheme.leafGreen)
                    Spacer()
                    Button {
                        CozyHaptics.success()
                        onHarvest()
                    } label: {
                        HStack(spacing: 6) {
                            FarmArtImage(name: "ui_harvest_basket", size: 18)
                            Text(language == .vi ? "Thu hoạch" : "Harvest")
                                .font(.system(size: 12, weight: .heavy, design: .rounded))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(CozyTheme.honeyAmber)
                        .foregroundStyle(CozyTheme.espressoOutline)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(CozyTheme.espressoOutline.opacity(0.6), lineWidth: 1.5))
                    }
                    .buttonStyle(CozyPressButtonStyle())
                }
            }
        }
        .padding(14)
        .background(Color(hex: "#FFF9E8").opacity(0.98))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color(hex: "#C99A5B"), lineWidth: 2.2)
        )
        .shadow(color: CozyTheme.espressoOutline.opacity(0.18), radius: 8, y: 4)
    }

    @ViewBuilder
    private var emptySoilBody: some View {
        let ownedCrops = catalog.crops.filter {
            state.player.level >= $0.unlockLevel && state.storage.quantity(of: $0.seedItemId) > 0
        }
        if ownedCrops.isEmpty {
            HStack {
                Text(language == .vi ? "Hết hạt giống trong túi!" : "Out of seeds in your bag!")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.75))
                Spacer()
                CozyGlossyActionButton(title: language == .vi ? "Mua hạt giống" : "Open Seed Shop", palette: .honeyAmber) {
                    onOpenSeedShop()
                }
            }
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ownedCrops) { crop in
                        let qty = state.storage.quantity(of: crop.seedItemId)
                        Button {
                            CozyHaptics.lightTap()
                            onPlant(crop.id)
                        } label: {
                            HStack(spacing: 6) {
                                FarmArtImage(name: FarmArtCatalog.cropSpriteName(cropId: crop.id), size: 24)
                                Text("\(crop.name.text(for: language)) (×\(qty))")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundStyle(CozyTheme.espressoOutline)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color(hex: "#FFFBF0"))
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Color(hex: "#C9A16B"), lineWidth: 1.8))
                        }
                        .buttonStyle(CozyPressButtonStyle())
                    }
                }
            }
        }
    }

    private var headerTitle: String {
        switch plot.stage {
        case .emptySoil:
            return language == .vi ? "Ô Đất Trống — Chọn hạt để gieo" : "Empty Soil — Pick a Seed"
        case .planted:
            return language == .vi ? "Chờ Tưới Nước" : "Needs Water"
        case .growing:
            return language == .vi ? "Đang Phát Triển" : "Growing"
        case .readyToHarvest:
            return language == .vi ? "Sẵn Sàng Thu Hoạch" : "Ready to Harvest"
        }
    }

    private func cropName(_ cropId: String) -> String {
        catalog.crop(id: cropId)?.name.text(for: language) ?? cropId
    }
}

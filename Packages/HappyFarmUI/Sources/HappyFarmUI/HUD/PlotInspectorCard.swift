import HappyFarmCore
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
            HStack {
                Text(headerTitle)
                    .font(.subheadline.bold())
                    .foregroundStyle(CozyTheme.espressoOutline)
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(CozyTheme.espressoOutline.opacity(0.5))
                }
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
                    .font(.caption)
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.8))
                    Spacer()
                    Button(action: onWater) {
                        Label(language == .vi ? "Tưới nước" : "Water", systemImage: "drop.fill")
                            .font(.caption.bold())
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(CozyTheme.skyBlue)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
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
                                .font(.caption.bold())
                                .foregroundStyle(CozyTheme.espressoOutline)
                            Spacer()
                            Text(DurationFormatter.countdown(seconds: snapshot.remainingSeconds))
                                .font(.caption.monospacedDigit().bold())
                                .foregroundStyle(CozyTheme.leafGreen)
                        }
                        ProgressView(value: snapshot.progress)
                            .tint(CozyTheme.leafGreen)

                        HStack {
                            Spacer()
                            Button(action: onSpeedUp) {
                                HStack(spacing: 4) {
                                    Image(systemName: gemCost == 0 ? "bolt.fill" : "diamond.fill")
                                    Text(
                                        gemCost == 0
                                            ? (language == .vi ? "Thu hoạch ngay (Miễn phí!)" : "Finish Now (Free!)")
                                            : (language == .vi ? "Tăng tốc (\(gemCost) 💎)" : "Speed Up (\(gemCost) 💎)")
                                    )
                                }
                                .font(.caption.bold())
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(gemCost == 0 ? CozyTheme.leafGreen : CozyTheme.gemViolet)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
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
                    .font(.caption.bold())
                    .foregroundStyle(CozyTheme.leafGreen)
                    Spacer()
                    Button(action: onHarvest) {
                        Label(language == .vi ? "Thu hoạch" : "Harvest", systemImage: "scissors")
                            .font(.caption.bold())
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(CozyTheme.honeyAmber)
                            .foregroundStyle(CozyTheme.espressoOutline)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(CozyPressButtonStyle())
                }
            }
        }
        .padding(14)
        .background(CozyTheme.vanillaCream.opacity(0.97))
        .clipShape(RoundedRectangle(cornerRadius: CozyTheme.cornerRadiusCard))
        .overlay(
            RoundedRectangle(cornerRadius: CozyTheme.cornerRadiusCard)
                .stroke(CozyTheme.espressoOutline.opacity(0.25), lineWidth: 2)
        )
        .shadow(color: CozyTheme.espressoOutline.opacity(0.15), radius: 8, y: 4)
    }

    @ViewBuilder
    private var emptySoilBody: some View {
        let ownedCrops = catalog.crops.filter {
            state.player.level >= $0.unlockLevel && state.storage.quantity(of: $0.seedItemId) > 0
        }
        if ownedCrops.isEmpty {
            HStack {
                Text(language == .vi ? "Hết hạt giống trong túi!" : "Out of seeds in your bag!")
                    .font(.caption)
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.75))
                Spacer()
                Button(action: onOpenSeedShop) {
                    Text(language == .vi ? "Mua hạt giống" : "Open Seed Shop")
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(CozyTheme.honeyAmber)
                        .foregroundStyle(CozyTheme.espressoOutline)
                        .clipShape(Capsule())
                }
                .buttonStyle(CozyPressButtonStyle())
            }
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ownedCrops) { crop in
                        let qty = state.storage.quantity(of: crop.seedItemId)
                        Button {
                            onPlant(crop.id)
                        } label: {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(Color(hex: crop.accentColorHex))
                                    .frame(width: 14, height: 14)
                                    .overlay(Circle().stroke(CozyTheme.espressoOutline, lineWidth: 1))
                                Text("\(crop.name.text(for: language)) (×\(qty))")
                                    .font(.caption.bold())
                                    .foregroundStyle(CozyTheme.espressoOutline)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(CozyTheme.warmCard)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(CozyTheme.espressoOutline.opacity(0.25), lineWidth: 1.5))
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

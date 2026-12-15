import HappyFarmCore
import SwiftUI

public struct FactoryDirectorySheet: View {
    public let state: FarmState
    public let catalog: GameCatalog
    public let onStartPlaceBuilding: (String) -> Void
    public let onOpenBuilding: (UUID) -> Void
    public let onClose: () -> Void

    public init(
        state: FarmState,
        catalog: GameCatalog,
        onStartPlaceBuilding: @escaping (String) -> Void,
        onOpenBuilding: @escaping (UUID) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.state = state
        self.catalog = catalog
        self.onStartPlaceBuilding = onStartPlaceBuilding
        self.onOpenBuilding = onOpenBuilding
        self.onClose = onClose
    }

    private var language: AppLanguage { state.player.language }

    public var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(catalog.buildings.sorted { $0.unlockLevel < $1.unlockLevel }) { building in
                        buildingCard(building: building)
                    }
                }
                .padding()
            }
            .background(CozyTheme.vanillaCream.ignoresSafeArea())
            .navigationTitle(language == .vi ? "Nhà Máy Chế Biến" : "Production Buildings")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language == .vi ? "Đóng" : "Close") { onClose() }
                        .foregroundStyle(CozyTheme.espressoOutline)
                }
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 6) {
                        Image(systemName: "dollarsign.circle.fill")
                            .foregroundStyle(CozyTheme.honeyAmber)
                        Text("\(state.player.coins)")
                            .font(.headline.bold())
                            .foregroundStyle(CozyTheme.espressoOutline)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func buildingCard(building: ProductionBuildingDefinition) -> some View {
        let isUnlocked = state.player.level >= building.unlockLevel
        let builtInstance = state.world.buildings.values.first { $0.buildingId == building.id }
        let recipeCount = catalog.recipes(forBuilding: building.id).count

        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color(hex: building.accentColorHex).opacity(isUnlocked ? 0.85 : 0.25))
                    .frame(width: 52, height: 52)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(CozyTheme.espressoOutline.opacity(0.4), lineWidth: 1.8)
                    )
                Image(systemName: "building.2.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(building.name.text(for: language))
                    .font(.headline)
                    .foregroundStyle(CozyTheme.espressoOutline)
                Text(
                    language == .vi
                        ? "\(recipeCount) công thức chế biến"
                        : "\(recipeCount) crafting recipes"
                )
                .font(.caption)
                .foregroundStyle(CozyTheme.espressoOutline.opacity(0.7))

                if let instance = builtInstance {
                    Text(
                        language == .vi
                            ? "Bậc \(instance.upgradeLevel) • Đang chạy: \(instance.queue.count) • Sẵn sàng: \(instance.completedOutputs.count)"
                            : "Lv \(instance.upgradeLevel) • Queued: \(instance.queue.count) • Ready: \(instance.completedOutputs.count)"
                    )
                    .font(.caption2.bold())
                    .foregroundStyle(CozyTheme.leafGreen)
                }
            }

            Spacer()

            if !isUnlocked {
                Label("Lv \(building.unlockLevel)", systemImage: "lock.fill")
                    .font(.caption.bold())
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.6))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(CozyTheme.espressoOutline.opacity(0.08))
                    .clipShape(Capsule())
            } else if let instance = builtInstance {
                Button {
                    CozyHaptics.lightTap()
                    onOpenBuilding(instance.id)
                } label: {
                    Text(language == .vi ? "Mở xưởng" : "Open")
                        .font(.caption.bold())
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(CozyTheme.leafGreen)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(CozyPressButtonStyle())
            } else {
                let canBuild = state.player.coins >= building.buildCost
                Button {
                    CozyHaptics.lightTap()
                    onStartPlaceBuilding(building.id)
                } label: {
                    Text(language == .vi ? "Xây • \(building.buildCost)" : "Build • \(building.buildCost)")
                        .font(.caption.bold())
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(canBuild ? CozyTheme.honeyAmber : CozyTheme.espressoOutline.opacity(0.12))
                        .foregroundStyle(canBuild ? CozyTheme.espressoOutline : CozyTheme.espressoOutline.opacity(0.45))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(CozyPressButtonStyle())
                .disabled(!canBuild)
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
}

import HappyFarmCore
import HappyFarmSpriteKit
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
            .background(Color(hex: "#FBF1D9").ignoresSafeArea())
            .navigationTitle(language == .vi ? "Nhà Máy Chế Biến" : "Production Buildings")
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

    @ViewBuilder
    private func buildingCard(building: ProductionBuildingDefinition) -> some View {
        let isUnlocked = state.player.level >= building.unlockLevel
        let builtInstance = state.world.buildings.values.first { $0.buildingId == building.id }
        let recipeCount = catalog.recipes(forBuilding: building.id).count

        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(hex: "#F4E2BC"))
                    .frame(width: 64, height: 64)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color(hex: "#C9A16B"), lineWidth: 1.8)
                    )
                FarmArtImage(name: FarmArtCatalog.buildingSpriteName(buildingId: building.id), size: 54)
                    .opacity(isUnlocked ? 1.0 : 0.4)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(building.name.text(for: language))
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline)
                Text(
                    language == .vi
                        ? "\(recipeCount) công thức chế biến"
                        : "\(recipeCount) crafting recipes"
                )
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(CozyTheme.espressoOutline.opacity(0.72))

                if let instance = builtInstance {
                    Text(
                        language == .vi
                            ? "Bậc \(instance.upgradeLevel) • Đang chạy: \(instance.queue.count) • Sẵn sàng: \(instance.completedOutputs.count)"
                            : "Lv \(instance.upgradeLevel) • Queued: \(instance.queue.count) • Ready: \(instance.completedOutputs.count)"
                    )
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(CozyTheme.leafGreen)
                }
            }

            Spacer()

            if !isUnlocked {
                HStack(spacing: 4) {
                    FarmArtImage(name: "ui_lock", size: 15)
                    Text("Lv \(building.unlockLevel)")
                }
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(CozyTheme.espressoOutline.opacity(0.6))
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color(hex: "#EADBC0"))
                .clipShape(Capsule())
            } else if let instance = builtInstance {
                CozyGlossyActionButton(title: language == .vi ? "Mở xưởng" : "Open", palette: .leafGreen) {
                    onOpenBuilding(instance.id)
                }
            } else {
                let canBuild = state.player.coins >= building.buildCost
                CozyGlossyActionButton(
                    title: language == .vi ? "Xây • \(building.buildCost)" : "Build • \(building.buildCost)",
                    palette: .honeyAmber,
                    enabled: canBuild
                ) {
                    onStartPlaceBuilding(building.id)
                }
            }
        }
        .padding(12)
        .background(Color(hex: "#FFFBF0"))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color(hex: "#D4B180"), lineWidth: 2)
        )
        .shadow(color: Color(hex: "#8C5E35").opacity(0.12), radius: 4, y: 3)
    }
}

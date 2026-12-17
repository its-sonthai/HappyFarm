import HappyFarmCore
import HappyFarmSpriteKit
import SwiftUI

public struct BuildModeBar: View {
    public let state: FarmState
    public let catalog: GameCatalog
    public let selectedDecorationIdToPlace: String?
    public let selectedPlacedDecorationId: UUID?
    public let selectedPlacedBuildingId: UUID?
    public let selectedPlacedPenId: UUID?
    public let previewOrigin: GridCoord?
    public let previewRotation: Int
    public let isPreviewValid: Bool

    public let onSelectCatalogDecoration: (String) -> Void
    public let onBuyDecoration: (String) -> Void
    public let onRotate: () -> Void
    public let onConfirm: () -> Void
    public let onRemoveSelected: () -> Void
    public let onDemolishSelectedStructure: () -> Void
    public let onCancel: () -> Void

    @State private var showDemolishConfirm = false

    public init(
        state: FarmState,
        catalog: GameCatalog,
        selectedDecorationIdToPlace: String?,
        selectedPlacedDecorationId: UUID?,
        selectedPlacedBuildingId: UUID? = nil,
        selectedPlacedPenId: UUID? = nil,
        previewOrigin: GridCoord?,
        previewRotation: Int,
        isPreviewValid: Bool,
        onSelectCatalogDecoration: @escaping (String) -> Void,
        onBuyDecoration: @escaping (String) -> Void,
        onRotate: @escaping () -> Void,
        onConfirm: @escaping () -> Void,
        onRemoveSelected: @escaping () -> Void,
        onDemolishSelectedStructure: @escaping () -> Void = {},
        onCancel: @escaping () -> Void
    ) {
        self.state = state
        self.catalog = catalog
        self.selectedDecorationIdToPlace = selectedDecorationIdToPlace
        self.selectedPlacedDecorationId = selectedPlacedDecorationId
        self.selectedPlacedBuildingId = selectedPlacedBuildingId
        self.selectedPlacedPenId = selectedPlacedPenId
        self.previewOrigin = previewOrigin
        self.previewRotation = previewRotation
        self.isPreviewValid = isPreviewValid
        self.onSelectCatalogDecoration = onSelectCatalogDecoration
        self.onBuyDecoration = onBuyDecoration
        self.onRotate = onRotate
        self.onConfirm = onConfirm
        self.onRemoveSelected = onRemoveSelected
        self.onDemolishSelectedStructure = onDemolishSelectedStructure
        self.onCancel = onCancel
    }

    private var language: AppLanguage { state.player.language }
    private var isStructureSelected: Bool { selectedPlacedBuildingId != nil || selectedPlacedPenId != nil }
    private var canRotate: Bool {
        !isStructureSelected && (selectedDecorationIdToPlace != nil || selectedPlacedDecorationId != nil)
    }

    private var rotationBadgeLabel: String {
        let rot = ((previewRotation % 4) + 4) % 4
        let isFence = selectedDecorationIdToPlace == "deco_wood_fence"
            || (selectedPlacedDecorationId.flatMap { state.world.decorations[$0]?.decorationId } == "deco_wood_fence")
        if isFence {
            switch rot {
            case 0: return language == .vi ? "Xoay (Chéo ╲)" : "Rotate (╲)"
            case 1: return language == .vi ? "Xoay (Chéo ╱)" : "Rotate (╱)"
            case 2: return language == .vi ? "Xoay (Ngang ─)" : "Rotate (Horiz ─)"
            default: return language == .vi ? "Xoay (Góc ┼)" : "Rotate (Corner ┼)"
            }
        }
        return language == .vi ? "Xoay (\(rot * 90)°)" : "Rotate (\(rot * 90)°)"
    }

    public var body: some View {
        VStack(spacing: 8) {
            // Top action controls for current selection or preview
            HStack(spacing: 8) {
                FarmArtImage(name: "ui_hammer", size: 22)
                Text(statusTitle)
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(CozyTheme.primaryText)
                    .lineLimit(1)

                Spacer()

                if canRotate {
                    CozyGlossyActionButton(
                        title: rotationBadgeLabel,
                        palette: .skyBlue
                    ) {
                        onRotate()
                    }
                }

                if selectedPlacedDecorationId != nil {
                    CozyGlossyActionButton(
                        title: language == .vi ? "Cất kho" : "Remove",
                        palette: .honeyAmber
                    ) {
                        onRemoveSelected()
                    }
                }

                if isStructureSelected {
                    CozyGlossyActionButton(
                        title: language == .vi ? "Phá hủy (+50% Xu)" : "Demolish (+50%)",
                        palette: .softCoral
                    ) {
                        showDemolishConfirm = true
                    }
                }

                if previewOrigin != nil {
                    CozyGlossyActionButton(
                        title: language == .vi ? "Xác nhận" : "Confirm",
                        palette: .leafGreen,
                        enabled: isPreviewValid
                    ) {
                        onConfirm()
                    }
                }

                CozyGlossyActionButton(
                    title: language == .vi ? "Xong" : "Done",
                    palette: .softCoral
                ) {
                    onCancel()
                }
            }

            // Horizontal palette of buildable fences, paths, lamps, benches, trees & decorations
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(catalog.world.decorations) { deco in
                        let owned = state.storage.storedDecorations[deco.id, default: 0]
                        let unlocked = state.player.level >= deco.unlockLevel
                        let isSelected = selectedDecorationIdToPlace == deco.id
                        let spriteName = FarmArtCatalog.decorationSpriteName(
                            decorationId: deco.id,
                            rotation: isSelected ? previewRotation : 0
                        )
                        Button {
                            if owned > 0 {
                                onSelectCatalogDecoration(deco.id)
                            } else if unlocked {
                                onBuyDecoration(deco.id)
                                onSelectCatalogDecoration(deco.id)
                            }
                        } label: {
                            VStack(spacing: 3) {
                                ZStack(alignment: .topTrailing) {
                                    FarmArtImage(name: spriteName, size: 36)
                                        .opacity(unlocked || owned > 0 ? 1.0 : 0.4)
                                    if owned > 0 {
                                        Text("×\(owned)")
                                            .font(.system(size: 9, weight: .black, design: .rounded))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 1)
                                            .background(Color(hex: "#52AA3B"))
                                            .clipShape(Capsule())
                                    }
                                }
                                Text(deco.name.text(for: language))
                                    .font(.system(size: 9, weight: .bold, design: .rounded))
                                    .foregroundStyle(CozyTheme.primaryText)
                                    .lineLimit(1)
                                    .frame(width: 68)
                                if owned == 0 {
                                    Text(unlocked ? "\(deco.costCoins > 0 ? "\(deco.costCoins) Xu" : "\(deco.costGems) Gem")" : "Lv \(deco.unlockLevel)")
                                        .font(.system(size: 9, weight: .heavy, design: .rounded))
                                        .foregroundStyle(unlocked ? Color(hex: "#B56A1B") : Color(hex: "#9E6A52"))
                                }
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 5)
                            .background(isSelected ? CozyTheme.selectedCardFill : Color(hex: "#FBF1D9"))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(isSelected ? CozyTheme.accentGreen : Color(hex: "#D4B180"), lineWidth: isSelected ? 2.2 : 1.2)
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(!unlocked && owned == 0)
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(hex: "#FFFBF0").opacity(0.96))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(hex: "#5A3825"), lineWidth: 2))
        .shadow(color: Color.black.opacity(0.18), radius: 8, y: 4)
        .alert(
            language == .vi ? "Phá hủy công trình này?" : "Demolish this structure?",
            isPresented: $showDemolishConfirm
        ) {
            Button(language == .vi ? "Hủy" : "Cancel", role: .cancel) {}
            Button(language == .vi ? "Phá hủy (+50% Xu)" : "Demolish (+50%)", role: .destructive) {
                onDemolishSelectedStructure()
            }
        } message: {
            Text(
                language == .vi
                    ? "Công trình sẽ bị gỡ khỏi nông trại và bạn được hoàn lại 50% chi phí xây dựng bằng Xu."
                    : "The structure will be removed from the farm and 50% of its build cost will be refunded in Coins."
            )
        }
    }

    private var statusTitle: String {
        if let _ = previewOrigin {
            if isPreviewValid {
                return language == .vi ? "Vị trí hợp lệ • Nhấn Xác nhận" : "Valid spot • Tap Confirm"
            }
            return language == .vi ? "Ô bị chiếm • Chọn ô khác" : "Blocked tile • Pick another"
        }
        if isStructureSelected {
            return language == .vi ? "Đã chọn công trình • Chạm ô trống để Di chuyển hoặc Phá hủy" : "Structure selected • Tap open tile to Move or Demolish"
        }
        if selectedPlacedDecorationId != nil {
            return language == .vi ? "Chạm ô mới để di chuyển, hoặc Xoay / Cất kho" : "Tap new tile to move, or Rotate / Remove"
        }
        if selectedDecorationIdToPlace != nil {
            return language == .vi ? "Chạm ô trống để đặt • Bấm Xoay đổi hướng (có rào ngang)" : "Tap open tile to place • Tap Rotate for horizontal/diagonal"
        }
        return language == .vi ? "Chế độ Xây • Chọn rào/đồ hoặc chạm Xưởng/Chuồng để Di chuyển/Phá hủy" : "Build Mode • Pick item or tap Building/Pen to Move/Demolish"
    }
}

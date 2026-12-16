import HappyFarmCore
import HappyFarmSpriteKit
import SwiftUI

public struct BuildModeBar: View {
    public let state: FarmState
    public let catalog: GameCatalog
    public let selectedDecorationIdToPlace: String?
    public let selectedPlacedDecorationId: UUID?
    public let previewOrigin: GridCoord?
    public let previewRotation: Int
    public let isPreviewValid: Bool

    public let onSelectCatalogDecoration: (String) -> Void
    public let onBuyDecoration: (String) -> Void
    public let onRotate: () -> Void
    public let onConfirm: () -> Void
    public let onRemoveSelected: () -> Void
    public let onCancel: () -> Void

    public init(
        state: FarmState,
        catalog: GameCatalog,
        selectedDecorationIdToPlace: String?,
        selectedPlacedDecorationId: UUID?,
        previewOrigin: GridCoord?,
        previewRotation: Int,
        isPreviewValid: Bool,
        onSelectCatalogDecoration: @escaping (String) -> Void,
        onBuyDecoration: @escaping (String) -> Void,
        onRotate: @escaping () -> Void,
        onConfirm: @escaping () -> Void,
        onRemoveSelected: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.state = state
        self.catalog = catalog
        self.selectedDecorationIdToPlace = selectedDecorationIdToPlace
        self.selectedPlacedDecorationId = selectedPlacedDecorationId
        self.previewOrigin = previewOrigin
        self.previewRotation = previewRotation
        self.isPreviewValid = isPreviewValid
        self.onSelectCatalogDecoration = onSelectCatalogDecoration
        self.onBuyDecoration = onBuyDecoration
        self.onRotate = onRotate
        self.onConfirm = onConfirm
        self.onRemoveSelected = onRemoveSelected
        self.onCancel = onCancel
    }

    private var language: AppLanguage { state.player.language }

    public var body: some View {
        VStack(spacing: 8) {
            // Top action controls for current selection or preview
            HStack(spacing: 8) {
                FarmArtImage(name: "ui_hammer", size: 22)
                Text(statusTitle)
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline)
                    .lineLimit(1)

                Spacer()

                if previewOrigin != nil || selectedPlacedDecorationId != nil {
                    CozyGlossyActionButton(
                        title: language == .vi ? "Xoay" : "Rotate",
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
                                    FarmArtImage(name: FarmArtCatalog.decorationSpriteName(decorationId: deco.id), size: 36)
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
                                    .foregroundStyle(CozyTheme.espressoOutline)
                                    .lineLimit(1)
                                    .frame(width: 66)
                                if owned == 0 {
                                    Text(unlocked ? "\(deco.costCoins > 0 ? "\(deco.costCoins) Xu" : "\(deco.costGems) Gem")" : "Lv \(deco.unlockLevel)")
                                        .font(.system(size: 9, weight: .heavy, design: .rounded))
                                        .foregroundStyle(unlocked ? Color(hex: "#B56A1B") : Color(hex: "#9E6A52"))
                                }
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 5)
                            .background(isSelected ? Color(hex: "#FFF0B8") : Color(hex: "#FBF1D9"))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(isSelected ? Color(hex: "#52AA3B") : Color(hex: "#D4B180"), lineWidth: isSelected ? 2.2 : 1.2)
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
    }

    private var statusTitle: String {
        if let _ = previewOrigin {
            if isPreviewValid {
                return language == .vi ? "Vị trí hợp lệ • Nhấn Xác nhận" : "Valid spot • Tap Confirm"
            }
            return language == .vi ? "Ô bị chiếm • Chọn ô khác" : "Blocked tile • Pick another"
        }
        if selectedPlacedDecorationId != nil {
            return language == .vi ? "Chạm ô mới để di chuyển hoặc Xoay / Cất" : "Tap new tile to move, or Rotate / Remove"
        }
        if selectedDecorationIdToPlace != nil {
            return language == .vi ? "Chạm ô trống để xem trước & đặt" : "Tap an open tile to preview & place"
        }
        return language == .vi ? "Chế độ Xây dựng • Chọn đồ hoặc chạm vật đã đặt" : "Build Mode • Pick item or tap placed decor"
    }
}

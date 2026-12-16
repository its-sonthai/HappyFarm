import HappyFarmCore
import HappyFarmSpriteKit
import SwiftUI

public struct PetCompanionSheet: View {
    public let state: FarmState
    public let catalog: GameCatalog
    public let onAdoptPet: (String) -> Void
    public let onSelectCompanion: (String) -> Void
    public let onDeselectCompanion: () -> Void
    public let onPetCompanion: (String) -> Void
    public let onCallCompanion: () -> Void
    public let onClose: () -> Void

    public init(
        state: FarmState,
        catalog: GameCatalog,
        onAdoptPet: @escaping (String) -> Void,
        onSelectCompanion: @escaping (String) -> Void,
        onDeselectCompanion: @escaping () -> Void,
        onPetCompanion: @escaping (String) -> Void,
        onCallCompanion: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.state = state
        self.catalog = catalog
        self.onAdoptPet = onAdoptPet
        self.onSelectCompanion = onSelectCompanion
        self.onDeselectCompanion = onDeselectCompanion
        self.onPetCompanion = onPetCompanion
        self.onCallCompanion = onCallCompanion
        self.onClose = onClose
    }

    private var language: AppLanguage { state.player.language }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    activeCompanionHeader

                    ForEach(catalog.pets) { pet in
                        petCard(for: pet)
                    }
                }
                .padding()
            }
            .background(Color(hex: "#FBF1D9").ignoresSafeArea())
            .navigationTitle(language == .vi ? "Thú Cưng Đồng Hành" : "Pet Companions")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language == .vi ? "Đóng" : "Close") { onClose() }
                        .foregroundStyle(CozyTheme.espressoOutline)
                }
            }
        }
    }

    private var activeCompanionHeader: some View {
        let activePet = state.pets.activePetId.flatMap { catalog.pet(id: $0) }
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                if let activePet {
                    FarmArtImage(name: activePet.spriteBaseName, size: 56)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(language == .vi ? "Đang đi cùng bạn" : "Following You Now")
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundStyle(Color(hex: "#589A28"))
                        Text(activePet.name.text(for: language))
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline)
                        HStack(spacing: 4) {
                            FarmArtImage(name: "fx_heart", size: 14)
                            Text(
                                language == .vi
                                    ? "Thân mật: \(state.pets.affection(for: activePet.id))"
                                    : "Affection: \(state.pets.affection(for: activePet.id))"
                            )
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline.opacity(0.75))
                        }
                    }
                } else {
                    FarmArtImage(name: "pet_corgi", size: 48)
                        .opacity(0.45)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(language == .vi ? "Chưa chọn thú cưng đồng hành" : "No Active Companion")
                            .font(.system(size: 15, weight: .heavy, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline)
                        Text(language == .vi ? "Chọn 1 thú cưng bên dưới để cùng đi dạo nông trại!" : "Select a pet below to follow you around the farm!")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline.opacity(0.7))
                    }
                }
                Spacer()
            }

            if let activePet {
                HStack(spacing: 8) {
                    CozyGlossyActionButton(
                        title: language == .vi ? "Vuốt ve" : "Pet",
                        palette: .honeyAmber
                    ) {
                        onPetCompanion(activePet.id)
                    }
                    CozyGlossyActionButton(
                        title: language == .vi ? "Gọi lại gần" : "Call Here",
                        palette: .skyBlue
                    ) {
                        onCallCompanion()
                        onClose()
                    }
                    Spacer()
                    Button(language == .vi ? "Tạm nghỉ" : "Rest") {
                        onDeselectCompanion()
                    }
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.8))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(hex: "#F1E3C2"))
                    .clipShape(Capsule())
                }
            }
        }
        .padding(14)
        .background(Color(hex: "#FFFBF0"))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.8))
    }

    private func petCard(for pet: PetDefinition) -> some View {
        let isOwned = state.pets.ownedPetIds.contains(pet.id)
        let isActive = state.pets.activePetId == pet.id
        let isUnlocked = state.player.level >= pet.unlockLevel
        let canAfford = state.player.coins >= pet.costCoins && state.player.gems >= pet.costGems

        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(hex: pet.accentColorHex).opacity(0.22))
                    .frame(width: 66, height: 66)
                FarmArtImage(name: pet.spriteBaseName, size: 56)
                    .opacity(isOwned || isUnlocked ? 1.0 : 0.45)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(pet.name.text(for: language))
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline)
                    if isActive {
                        Text(language == .vi ? "Đang chọn" : "Active")
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color(hex: "#62B84A"))
                            .clipShape(Capsule())
                    }
                }
                Text(pet.description.text(for: language))
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.72))
                    .lineLimit(2)

                if isOwned {
                    HStack(spacing: 4) {
                        FarmArtImage(name: "fx_heart", size: 13)
                        Text("\(state.pets.affection(for: pet.id))")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoOutline.opacity(0.8))
                    }
                } else {
                    HStack(spacing: 8) {
                        if !isUnlocked {
                            Text(language == .vi ? "Mở ở Cấp \(pet.unlockLevel)" : "Unlocks Lv \(pet.unlockLevel)")
                                .font(.system(size: 11, weight: .heavy, design: .rounded))
                                .foregroundStyle(Color(hex: "#B55D3A"))
                        }
                        if pet.costCoins > 0 {
                            HStack(spacing: 3) {
                                FarmArtImage(name: "ui_coin", size: 15)
                                Text("\(pet.costCoins)")
                                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                                    .foregroundStyle(CozyTheme.espressoOutline)
                            }
                        }
                    }
                }
            }

            Spacer(minLength: 4)

            if isOwned {
                if isActive {
                    CozyGlossyActionButton(
                        title: language == .vi ? "Bỏ chọn" : "Deselect",
                        palette: .softCoral
                    ) {
                        onDeselectCompanion()
                    }
                } else {
                    CozyGlossyActionButton(
                        title: language == .vi ? "Đi cùng" : "Follow",
                        palette: .leafGreen
                    ) {
                        onSelectCompanion(pet.id)
                    }
                }
            } else {
                CozyGlossyActionButton(
                    title: language == .vi ? "Nhận nuôi" : "Adopt",
                    palette: .honeyAmber,
                    enabled: isUnlocked && canAfford
                ) {
                    onAdoptPet(pet.id)
                }
            }
        }
        .padding(12)
        .background(Color(hex: "#FFFBF0"))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(isActive ? Color(hex: "#62B84A") : Color(hex: "#D4B180"), lineWidth: isActive ? 2.2 : 1.5)
        )
    }
}

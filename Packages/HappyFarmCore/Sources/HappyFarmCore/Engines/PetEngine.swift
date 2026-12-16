import Foundation

public enum PetEngine {
    public static func adoptPet(
        petId: String,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard let def = catalog.pet(id: petId) else {
            return .failure(.unsupportedAction)
        }
        guard !state.pets.ownedPetIds.contains(petId) else {
            state.pets.activePetId = petId
            return .success([.companionPetSelected(petId: petId)])
        }
        guard state.player.level >= def.unlockLevel else {
            return .failure(.itemLocked(requiredLevel: def.unlockLevel))
        }
        if def.costCoins > 0 {
            guard state.player.coins >= def.costCoins else {
                return .failure(.insufficientCoins(required: def.costCoins, available: state.player.coins))
            }
        }
        if def.costGems > 0 {
            guard state.player.gems >= def.costGems else {
                return .failure(.insufficientGems(required: def.costGems, available: state.player.gems))
            }
        }

        state.player.coins -= def.costCoins
        state.player.gems -= def.costGems
        state.pets.ownedPetIds.insert(petId)
        state.pets.affectionByPetId[petId] = max(1, state.pets.affection(for: petId))
        state.pets.activePetId = petId

        return .success([
            .petAdopted(petId: petId),
            .companionPetSelected(petId: petId)
        ])
    }

    public static func selectCompanion(
        petId: String,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard catalog.pet(id: petId) != nil else {
            return .failure(.unsupportedAction)
        }
        guard state.pets.ownedPetIds.contains(petId) else {
            return .failure(.unsupportedAction)
        }
        state.pets.activePetId = petId
        return .success([.companionPetSelected(petId: petId)])
    }

    public static func deselectCompanion(state: inout FarmState) -> Result<[GameEvent], GameError> {
        state.pets.activePetId = nil
        return .success([.companionPetDeselected])
    }

    public static func petCompanion(
        petId: String,
        now: Date,
        state: inout FarmState,
        catalog: GameCatalog
    ) -> Result<[GameEvent], GameError> {
        guard catalog.pet(id: petId) != nil, state.pets.ownedPetIds.contains(petId) else {
            return .failure(.unsupportedAction)
        }
        let nextAffection = state.pets.affection(for: petId) + 1
        state.pets.affectionByPetId[petId] = nextAffection
        state.pets.lastPettedAtByPetId[petId] = now
        return .success([.companionPetted(petId: petId, affection: nextAffection)])
    }
}

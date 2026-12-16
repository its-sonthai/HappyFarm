import Foundation

public struct PetDefinition: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let name: LocalizedText
    public let species: LocalizedText
    public let description: LocalizedText
    public let spriteBaseName: String
    public let costCoins: Int
    public let costGems: Int
    public let unlockLevel: Int
    public let followSpeed: Double
    public let accentColorHex: String

    public init(
        id: String,
        name: LocalizedText,
        species: LocalizedText,
        description: LocalizedText,
        spriteBaseName: String,
        costCoins: Int,
        costGems: Int,
        unlockLevel: Int,
        followSpeed: Double,
        accentColorHex: String
    ) {
        self.id = id
        self.name = name
        self.species = species
        self.description = description
        self.spriteBaseName = spriteBaseName
        self.costCoins = costCoins
        self.costGems = costGems
        self.unlockLevel = unlockLevel
        self.followSpeed = followSpeed
        self.accentColorHex = accentColorHex
    }
}

public struct PetCompanionState: Codable, Equatable, Hashable, Sendable {
    public var ownedPetIds: Set<String>
    public var activePetId: String?
    public var affectionByPetId: [String: Int]
    public var lastPettedAtByPetId: [String: Date]

    public init(
        ownedPetIds: Set<String> = ["pet_corgi"],
        activePetId: String? = "pet_corgi",
        affectionByPetId: [String: Int] = ["pet_corgi": 1],
        lastPettedAtByPetId: [String: Date] = [:]
    ) {
        self.ownedPetIds = ownedPetIds
        self.activePetId = activePetId
        self.affectionByPetId = affectionByPetId
        self.lastPettedAtByPetId = lastPettedAtByPetId
    }

    public func affection(for petId: String) -> Int {
        max(0, affectionByPetId[petId, default: 0])
    }
}

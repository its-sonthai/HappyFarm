import Foundation
import HappyFarmCore

public enum FarmInteractionTool: Equatable, Hashable, Sendable {
    case inspect
    case plant(cropId: String)
    case water
    case harvest
    case hoe
    case shovel
    case axe
    case pickaxe
    case placeNewPlot
    case placeAnimalPen(animalId: String)
    case placeProductionBuilding(buildingId: String)
    case placeDecoration(decorationId: String)
    case buildMode

    public var supportsSweepGesture: Bool {
        switch self {
        case .plant, .water, .harvest:
            return true
        default:
            return false
        }
    }

    public var isPlacementTool: Bool {
        switch self {
        case .hoe, .placeNewPlot, .placeAnimalPen, .placeProductionBuilding, .placeDecoration, .buildMode:
            return true
        default:
            return false
        }
    }
}

public enum VillageLandmark: Equatable, Hashable, Sendable {
    case farmhouse
    case orderBoard
    case storageBarn
    case marketStall
}

public enum SceneInteractionEvent: Equatable, Sendable {
    case tappedPlot(UUID)
    case sweptPlot(UUID, tool: FarmInteractionTool)
    case tappedPen(UUID)
    case tappedBuilding(UUID)
    case tappedTile(GridCoord)
    case tappedLandmark(VillageLandmark)
    case tappedCompanionPet(String)
    case tappedObstacle(UUID)
    case tappedDecoration(UUID)
    case tappedLockedZone(String)
}

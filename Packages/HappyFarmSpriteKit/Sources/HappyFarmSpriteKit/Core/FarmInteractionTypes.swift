import Foundation
import HappyFarmCore

public enum FarmInteractionTool: Equatable, Hashable, Sendable {
    case inspect
    case plant(cropId: String)
    case water
    case harvest
    case placeNewPlot

    public var supportsSweepGesture: Bool {
        switch self {
        case .plant, .water, .harvest:
            return true
        case .inspect, .placeNewPlot:
            return false
        }
    }
}

public enum VillageLandmark: Equatable, Hashable, Sendable {
    case farmhouse
    case orderBoard
}

public enum SceneInteractionEvent: Equatable, Sendable {
    case tappedPlot(UUID)
    case sweptPlot(UUID, tool: FarmInteractionTool)
    case tappedTile(GridCoord)
    case tappedLandmark(VillageLandmark)
}

import CoreGraphics
import Foundation
import HappyFarmCore

public enum IsometricLayer: Int, Sendable {
    case terrain = 0
    case groundOverlay = 100
    case farmPlot = 200
    case cropOrEntity = 300
    case floatingFX = 900
}

public struct IsometricProjection: Sendable, Equatable {
    public let tileWidth: CGFloat
    public let tileHeight: CGFloat

    public init(tileWidth: CGFloat = 96, tileHeight: CGFloat = 48) {
        self.tileWidth = tileWidth
        self.tileHeight = tileHeight
    }

    /// Converts integer grid coordinates (x, y) to 2:1 isometric world center coordinates.
    public func gridToWorld(_ coord: GridCoord) -> CGPoint {
        let halfW = tileWidth * 0.5
        let halfH = tileHeight * 0.5
        let wx = CGFloat(coord.x - coord.y) * halfW
        let wy = -CGFloat(coord.x + coord.y) * halfH
        return CGPoint(x: wx, y: wy)
    }

    /// Converts continuous isometric world coordinates back into the containing integer GridCoord.
    public func worldToGrid(_ point: CGPoint) -> GridCoord {
        let halfW = tileWidth * 0.5
        let halfH = tileHeight * 0.5
        let a = point.x / halfW
        let b = -point.y / halfH
        let gx = Int(((a + b) * 0.5).rounded())
        let gy = Int(((b - a) * 0.5).rounded())
        return GridCoord(x: gx, y: gy)
    }

    /// Computes painter's algorithm zPosition so front tiles render cleanly over back tiles.
    public func zPosition(for coord: GridCoord, layer: IsometricLayer, subOffset: CGFloat = 0) -> CGFloat {
        CGFloat(layer.rawValue) * 100.0 + CGFloat(coord.x + coord.y) * 2.0 + subOffset
    }

    /// Returns the 4 diamond vertices relative to a tile's center point.
    public func diamondPathPoints() -> [CGPoint] {
        let halfW = tileWidth * 0.5
        let halfH = tileHeight * 0.5
        return [
            CGPoint(x: 0, y: halfH),
            CGPoint(x: halfW, y: 0),
            CGPoint(x: 0, y: -halfH),
            CGPoint(x: -halfW, y: 0)
        ]
    }
}

import CoreGraphics
import HappyFarmCore
import XCTest
@testable import HappyFarmSpriteKit

final class IsometricProjectionTests: XCTestCase {
    func testGridToWorldAndBackRoundTripAcrossEntireMap() {
        let projection = IsometricProjection(tileWidth: 96, tileHeight: 48)
        for y in 0..<32 {
            for x in 0..<32 {
                let coord = GridCoord(x: x, y: y)
                let worldPoint = projection.gridToWorld(coord)
                let recovered = projection.worldToGrid(worldPoint)
                XCTAssertEqual(recovered, coord, "Failed round-trip at (\(x), \(y))")
            }
        }
    }

    func testDepthSortingRendersFrontTilesOverBackTiles() {
        let projection = IsometricProjection()
        let backTile = GridCoord(x: 10, y: 10)
        let frontTile = GridCoord(x: 11, y: 11)

        XCTAssertLessThan(
            projection.zPosition(for: backTile, layer: .farmPlot),
            projection.zPosition(for: frontTile, layer: .farmPlot)
        )
        XCTAssertLessThan(
            projection.zPosition(for: frontTile, layer: .terrain),
            projection.zPosition(for: backTile, layer: .farmPlot)
        )
    }
}

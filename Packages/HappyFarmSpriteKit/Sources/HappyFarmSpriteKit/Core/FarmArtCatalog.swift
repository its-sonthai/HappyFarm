import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit
import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

public enum CropVisualStage: Int, CaseIterable, Equatable, Hashable, Sendable {
    case preparedSoil = 0
    case seed = 1
    case germination = 2
    case seedling = 3
    case young = 4
    case growing = 5
    case mature = 6
    case readyForHarvest = 7

    /// Backward-compatible alias for `.preparedSoil`.
    public static let emptySoil: CropVisualStage = .preparedSoil

    public static func from(plotStage: PlotStage, progress: Double) -> CropVisualStage {
        switch plotStage {
        case .emptySoil:
            return .preparedSoil
        case .planted:
            return .seed
        case .growing:
            let clamped = min(1.0, max(0.0, progress))
            if clamped < 0.16 {
                return .germination
            } else if clamped < 0.34 {
                return .seedling
            } else if clamped < 0.54 {
                return .young
            } else if clamped < 0.76 {
                return .growing
            } else {
                return .mature
            }
        case .readyToHarvest:
            return .readyForHarvest
        }
    }
}

public enum AnimalAnimationState: String, CaseIterable, Equatable, Hashable, Sendable {
    case idle
    case walking
    case running
    case eating
    case drinking
    case sleeping
    case producing
    case interacting

    public var assetKey: String {
        switch self {
        case .idle: return "idle"
        case .walking: return "walk"
        case .running: return "run"
        case .eating: return "eat"
        case .drinking: return "drink"
        case .sleeping: return "sleep"
        case .producing: return "produce"
        case .interacting: return "interact"
        }
    }

    public var frameCount: Int {
        switch self {
        case .idle: return 4
        case .walking: return 6
        case .running: return 4
        case .eating: return 4
        case .drinking: return 4
        case .sleeping: return 3
        case .producing: return 4
        case .interacting: return 4
        }
    }

    public var timePerFrame: TimeInterval {
        switch self {
        case .idle: return 0.32
        case .walking: return 0.13
        case .running: return 0.09
        case .eating: return 0.22
        case .drinking: return 0.24
        case .sleeping: return 0.55
        case .producing: return 0.18
        case .interacting: return 0.16
        }
    }
}

public enum CharacterFacing8: String, CaseIterable, Equatable, Hashable, Sendable {
    case front
    case frontRight
    case right
    case backRight
    case back
    case backLeft
    case left
    case frontLeft

    public var assetKey: String {
        switch self {
        case .front: return "front"
        case .frontRight: return "front_right"
        case .right: return "right"
        case .backRight: return "back_right"
        case .back: return "back"
        case .backLeft: return "back_left"
        case .left: return "left"
        case .frontLeft: return "front_left"
        }
    }

    public var isRightSide: Bool {
        switch self {
        case .front, .frontRight, .right, .backRight:
            return true
        case .back, .backLeft, .left, .frontLeft:
            return false
        }
    }

    /// Maps a SpriteKit world velocity vector (+X right, +Y up/back, -Y down/front) to the nearest 8-way direction.
    public static func from(vector: CGVector, fallback: CharacterFacing8 = .front) -> CharacterFacing8 {
        let mag = hypot(vector.dx, vector.dy)
        guard mag > 0.001 else { return fallback }
        // atan2 angle in degrees: 0 = right (+X), +90 = back (+Y), -90 = front (-Y), ±180 = left (-X)
        let deg = atan2(vector.dy, vector.dx) * 180.0 / .pi
        switch deg {
        case -22.5..<22.5: return .right
        case 22.5..<67.5: return .backRight
        case 67.5..<112.5: return .back
        case 112.5..<157.5: return .backLeft
        case -67.5..<(-22.5): return .frontRight
        case -112.5..<(-67.5): return .front
        case -157.5..<(-112.5): return .frontLeft
        default: return .left
        }
    }
}

public enum PetAnimationState: String, CaseIterable, Equatable, Hashable, Sendable {
    case idle
    case walking
    case running
    case sitting
    case sleeping
    case playing
    case following

    public var assetKey: String {
        switch self {
        case .idle: return "idle"
        case .walking: return "walk"
        case .running: return "run"
        case .sitting: return "sit"
        case .sleeping: return "sleep"
        case .playing: return "play"
        case .following: return "follow"
        }
    }

    public var frameCount: Int {
        switch self {
        case .idle: return 4
        case .walking: return 4
        case .running: return 4
        case .sitting: return 3
        case .sleeping: return 3
        case .playing: return 4
        case .following: return 4
        }
    }

    public var timePerFrame: TimeInterval {
        switch self {
        case .idle: return 0.30
        case .walking: return 0.14
        case .running: return 0.09
        case .sitting: return 0.42
        case .sleeping: return 0.56
        case .playing: return 0.12
        case .following: return 0.12
        }
    }
}

public enum FarmerAnimationState: String, CaseIterable, Equatable, Hashable, Sendable {
    case idle
    case walking
    case running
    case planting
    case watering
    case harvesting
    case interacting

    public var assetKey: String {
        switch self {
        case .idle: return "idle"
        case .walking: return "walk"
        case .running: return "run"
        case .planting: return "plant"
        case .watering: return "water"
        case .harvesting: return "harvest"
        case .interacting: return "interact"
        }
    }

    public var frameCount: Int {
        switch self {
        case .idle: return 4
        case .walking: return 6
        case .running: return 6
        case .planting: return 4
        case .watering: return 4
        case .harvesting: return 4
        case .interacting: return 4
        }
    }

    public var timePerFrame: TimeInterval {
        switch self {
        case .idle: return 0.34
        case .walking: return 0.11
        case .running: return 0.075
        case .planting: return 0.14
        case .watering: return 0.15
        case .harvesting: return 0.12
        case .interacting: return 0.15
        }
    }
}

@MainActor
public enum FarmArtCatalog {
    private static var textureCache: [String: SKTexture] = [:]
    private static var swiftUIImageCache: [String: Image] = [:]
    private static var frameSequenceCache: [String: [SKTexture]] = [:]

    public static var cachedTextureCount: Int { textureCache.count }
    public static var cachedSwiftUIImageCount: Int { swiftUIImageCache.count }

    public static func clearCaches() {
        textureCache.removeAll()
        swiftUIImageCache.removeAll()
        frameSequenceCache.removeAll()
    }

    public static func resourceURL(named name: String) -> URL? {
        if let url = Bundle.module.url(forResource: name, withExtension: "png", subdirectory: "Sprites") {
            return url
        }
        return Bundle.module.url(forResource: name, withExtension: "png")
    }

    public static func texture(named name: String) -> SKTexture? {
        if let cached = textureCache[name] {
            return cached
        }
        guard let url = resourceURL(named: name) else { return nil }

        #if canImport(UIKit)
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        let tex = SKTexture(image: image)
        #elseif canImport(AppKit)
        guard let data = try? Data(contentsOf: url),
              let representation = NSBitmapImageRep(data: data) else { return nil }
        let image = NSImage(
            size: NSSize(
                width: representation.pixelsWide,
                height: representation.pixelsHigh
            )
        )
        image.addRepresentation(representation)
        let tex = SKTexture(image: image)
        #else
        return nil
        #endif

        tex.filteringMode = .linear
        textureCache[name] = tex
        return tex
    }

    public static func swiftUIImage(named name: String) -> Image? {
        if let cached = swiftUIImageCache[name] {
            return cached
        }
        guard let url = resourceURL(named: name) else { return nil }
        #if canImport(UIKit)
        guard let uiImage = UIImage(contentsOfFile: url.path) else { return nil }
        let image = Image(uiImage: uiImage)
        #elseif canImport(AppKit)
        guard let data = try? Data(contentsOf: url),
              let representation = NSBitmapImageRep(data: data) else { return nil }
        let nsImage = NSImage(
            size: NSSize(
                width: representation.pixelsWide,
                height: representation.pixelsHigh
            )
        )
        nsImage.addRepresentation(representation)
        let image = Image(nsImage: nsImage)
        #else
        return nil
        #endif

        swiftUIImageCache[name] = image
        return image
    }

    // MARK: - 7-Stage Botanical Crop Textures

    public static func cropStageSpriteName(cropId: String, stage: CropVisualStage) -> String? {
        guard stage != .preparedSoil else { return nil }
        return "crop_\(cropId)_s\(stage.rawValue)"
    }

    public static func cropStageTexture(cropId: String, stage: CropVisualStage) -> SKTexture? {
        guard let name = cropStageSpriteName(cropId: cropId, stage: stage) else { return nil }
        return texture(named: name) ?? texture(named: cropSpriteName(cropId: cropId))
    }

    // MARK: - Multi-Frame Animal & Farmer Texture Sequences

    public static func animalAnimationFrames(animalId: String, state: AnimalAnimationState) -> [SKTexture] {
        let cacheKey = "animal_\(animalId)_\(state.assetKey)"
        if let cached = frameSequenceCache[cacheKey] {
            return cached
        }
        var frames: [SKTexture] = []
        frames.reserveCapacity(state.frameCount)
        for idx in 0..<state.frameCount {
            if let tex = texture(named: "\(cacheKey)_f\(idx)") {
                frames.append(tex)
            }
        }
        if frames.isEmpty, let fallback = texture(named: animalSpriteName(animalId: animalId)) {
            frames = [fallback]
        }
        frameSequenceCache[cacheKey] = frames
        return frames
    }

    public static func farmerAnimationFrames(
        state: FarmerAnimationState,
        direction: CharacterFacing8 = .frontRight
    ) -> [SKTexture] {
        let dirSuffix: String
        switch state {
        case .idle, .walking, .running:
            dirSuffix = direction.assetKey
        case .planting, .watering, .harvesting, .interacting:
            dirSuffix = direction.isRightSide ? "right" : "left"
        }

        let cacheKey = "farmer_\(state.assetKey)_\(dirSuffix)"
        if let cached = frameSequenceCache[cacheKey] {
            return cached
        }
        var frames: [SKTexture] = []
        frames.reserveCapacity(state.frameCount)
        for idx in 0..<state.frameCount {
            if let tex = texture(named: "\(cacheKey)_f\(idx)") {
                frames.append(tex)
            }
        }
        if frames.isEmpty {
            let legacyKey = "farmer_\(state.assetKey)"
            for idx in 0..<state.frameCount {
                if let tex = texture(named: "\(legacyKey)_f\(idx)") {
                    frames.append(tex)
                }
            }
        }
        if frames.isEmpty, let fallback = texture(named: "char_boy") {
            frames = [fallback]
        }
        frameSequenceCache[cacheKey] = frames
        return frames
    }

    public static func petAnimationFrames(petId: String, state: PetAnimationState) -> [SKTexture] {
        let cacheKey = "\(petId)_\(state.assetKey)"
        if let cached = frameSequenceCache[cacheKey] {
            return cached
        }
        var frames: [SKTexture] = []
        frames.reserveCapacity(state.frameCount)
        for idx in 0..<state.frameCount {
            if let tex = texture(named: "\(cacheKey)_f\(idx)") {
                frames.append(tex)
            }
        }
        if frames.isEmpty, let fallback = texture(named: petId) {
            frames = [fallback]
        }
        frameSequenceCache[cacheKey] = frames
        return frames
    }

    public static func pondAnimationFrames() -> [SKTexture] {
        let cacheKey = "prop_pond_ripples"
        if let cached = frameSequenceCache[cacheKey] {
            return cached
        }
        let frames = (0..<3).compactMap { texture(named: "prop_pond_f\($0)") }
        let resolved = frames.isEmpty ? (texture(named: "prop_pond").map { [$0] } ?? []) : frames
        frameSequenceCache[cacheKey] = resolved
        return resolved
    }

    public static func butterflyAnimationFrames(variant: String) -> [SKTexture] {
        let cacheKey = "fx_butterfly_\(variant)"
        if let cached = frameSequenceCache[cacheKey] {
            return cached
        }
        // Ping-pong flap cycle: wide -> mid -> tucked -> mid
        let raw = (0..<3).compactMap { texture(named: "\(cacheKey)_f\($0)") }
        let cycle: [SKTexture] = raw.count == 3 ? [raw[0], raw[1], raw[2], raw[1]] : raw
        frameSequenceCache[cacheKey] = cycle
        return cycle
    }

    public static func songbirdAnimationFrames() -> [SKTexture] {
        let cacheKey = "fx_songbird"
        if let cached = frameSequenceCache[cacheKey] {
            return cached
        }
        let frames = (0..<4).compactMap { texture(named: "\(cacheKey)_f\($0)") }
        frameSequenceCache[cacheKey] = frames
        return frames
    }

    /// True if animal master frames naturally face right (+X).
    public static func animalNaturallyFacesRight(animalId: String) -> Bool {
        animalId == "chicken" || animalId == "sheep"
    }

    // MARK: - UI & Building Sprite Name Mapping

    public static func cropSpriteName(cropId: String) -> String {
        "crop_\(cropId)"
    }

    public static func cropGrowingSpriteName(cropId: String) -> String {
        "crop_\(cropId)_growing"
    }

    public static func animalSpriteName(animalId: String) -> String {
        "animal_\(animalId)"
    }

    public static func animalWalkSpriteName(animalId: String) -> String {
        "animal_\(animalId)_walk"
    }

    public static func animalEatSpriteName(animalId: String) -> String {
        "animal_\(animalId)_eat"
    }

    public static func penSpriteName(animalId: String) -> String {
        switch animalId {
        case "chicken": return "pen_chicken_coop"
        case "cow": return "pen_cow_pasture"
        case "duck": return "pen_duck_pond"
        case "sheep": return "pen_sheep_pen"
        case "goat": return "pen_goat_meadow"
        case "pig": return "pen_pig_sty"
        default: return "pen_chicken_coop"
        }
    }

    public static func buildingSpriteName(buildingId: String) -> String {
        "building_\(buildingId)"
    }

    public static func decorationSpriteName(decorationId: String, rotation: Int = 0) -> String {
        let normalizedRot = ((rotation % 4) + 4) % 4
        switch decorationId {
        case "deco_wood_fence":
            return "prop_fence_rot\(normalizedRot)"
        case "deco_garden_bench":
            return "prop_fence_flowers"
        case "deco_stone_path":
            return "path_cobble_tile"
        case "deco_daisy_patch", "deco_garden_lamp":
            return "prop_wildflowers"
        case "deco_flower_arch", "deco_lantern_post":
            return "prop_berry_bush"
        case "deco_cozy_well", "deco_village_gazebo":
            return "prop_wishing_well"
        case "deco_mini_windmill":
            return "building_feed_mill"
        case "deco_cozy_cafe":
            return "landmark_market_stall"
        case "deco_pond_bridge", "deco_festival_fountain":
            return "prop_pond"
        case "deco_hot_air_balloon":
            return "prop_apple_tree"
        case "deco_cozy_doghouse":
            return "pet_corgi"
        default:
            return "prop_wildflowers"
        }
    }

    public static func decorationUsesDirectionalTextures(decorationId: String) -> Bool {
        decorationId == "deco_wood_fence"
    }

    public static func itemSpriteName(for item: ItemDefinition) -> String {
        if resourceURL(named: item.id) != nil {
            return item.id
        }
        switch item.category {
        case .seed:
            let cropKey = item.id.replacingOccurrences(of: "seed_", with: "crop_")
            return resourceURL(named: cropKey) != nil ? cropKey : "ui_seed_pouch"
        case .crop:
            return "crop_wheat"
        case .feed:
            return "ui_seed_pouch"
        case .animalProduct:
            return "prod_egg"
        case .processedGood:
            if item.id.contains("juice") || item.id.contains("smoothie") {
                return "good_juice"
            }
            if item.id.contains("jam") || item.id.contains("relish") {
                return "good_jam"
            }
            if item.id.contains("cheese") {
                return "good_cheese"
            }
            if item.id.contains("butter") || item.id.contains("yogurt") {
                return "good_butter"
            }
            if item.id.contains("flour") {
                return "good_flour"
            }
            return "good_bread"
        }
    }
}

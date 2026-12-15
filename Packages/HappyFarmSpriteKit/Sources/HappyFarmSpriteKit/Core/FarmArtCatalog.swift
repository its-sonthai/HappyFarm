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

@MainActor
public enum FarmArtCatalog {
    private static var textureCache: [String: SKTexture] = [:]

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
        guard let image = NSImage(contentsOfFile: url.path) else { return nil }
        let tex = SKTexture(image: image)
        #else
        return nil
        #endif

        tex.filteringMode = .linear
        textureCache[name] = tex
        return tex
    }

    public static func swiftUIImage(named name: String) -> Image? {
        guard let url = resourceURL(named: name) else { return nil }
        #if canImport(UIKit)
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        return Image(uiImage: image)
        #elseif canImport(AppKit)
        guard let image = NSImage(contentsOfFile: url.path) else { return nil }
        return Image(nsImage: image)
        #else
        return nil
        #endif
    }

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

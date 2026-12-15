import CoreGraphics
import Foundation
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

    public static func animalSpriteName(animalId: String) -> String {
        "animal_\(animalId)"
    }

    public static func buildingSpriteName(buildingId: String) -> String {
        "building_\(buildingId)"
    }
}

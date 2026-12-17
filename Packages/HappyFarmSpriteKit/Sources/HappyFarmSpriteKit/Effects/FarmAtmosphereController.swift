import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit

public enum FarmTimeOfDay: String, CaseIterable, Equatable, Hashable, Sendable, Codable {
    case sunrise
    case morning
    case noon
    case afternoon
    case sunset
    case night

    /// Backward-compatible aliases for earlier callers/tests.
    public static let goldenHour: FarmTimeOfDay = .sunset
    public static let twilight: FarmTimeOfDay = .night

    public static func from(date: Date, calendar: Calendar = .current) -> FarmTimeOfDay {
        let hour = calendar.component(.hour, from: date)
        switch hour {
        case 5..<8:
            return .sunrise
        case 8..<11:
            return .morning
        case 11..<13:
            return .noon
        case 13..<17:
            return .afternoon
        case 17..<20:
            return .sunset
        default:
            return .night
        }
    }

    public var next: FarmTimeOfDay {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return .morning }
        return all[(idx + 1) % all.count]
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch (self, language) {
        case (.sunrise, .vi): return "Bình minh"
        case (.sunrise, .en): return "Sunrise"
        case (.morning, .vi): return "Buổi sáng"
        case (.morning, .en): return "Morning"
        case (.noon, .vi): return "Giữa trưa"
        case (.noon, .en): return "Noon"
        case (.afternoon, .vi): return "Buổi chiều"
        case (.afternoon, .en): return "Afternoon"
        case (.sunset, .vi): return "Hoàng hôn"
        case (.sunset, .en): return "Sunset"
        case (.night, .vi): return "Ban đêm"
        case (.night, .en): return "Night"
        }
    }

    public var iconSpriteName: String {
        switch self {
        case .sunrise, .morning, .noon, .afternoon:
            return "ui_time_sun"
        case .sunset, .night:
            return "ui_time_sunset"
        }
    }

    public var isEveningGlowActive: Bool {
        self == .sunset || self == .night
    }
}

public enum FarmWeather: String, CaseIterable, Equatable, Hashable, Sendable, Codable {
    case sunny
    case cloudy
    case rainy
    case heavyRain
    case storm
    case foggy
    case snowy

    /// Backward-compatible aliases for earlier callers/tests.
    public static let sunshower: FarmWeather = .rainy
    public static let blossomBreeze: FarmWeather = .cloudy

    public var next: FarmWeather {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return .sunny }
        return all[(idx + 1) % all.count]
    }

    public var hasRain: Bool {
        self == .rainy || self == .heavyRain || self == .storm
    }

    public var hasWind: Bool {
        self == .cloudy || self == .storm || self == .foggy || self == .snowy
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch (self, language) {
        case (.sunny, .vi): return "Nắng đẹp"
        case (.sunny, .en): return "Sunny"
        case (.cloudy, .vi): return "Nhiều mây"
        case (.cloudy, .en): return "Cloudy"
        case (.rainy, .vi): return "Mưa nhẹ"
        case (.rainy, .en): return "Rainy"
        case (.heavyRain, .vi): return "Mưa lớn"
        case (.heavyRain, .en): return "Heavy Rain"
        case (.storm, .vi): return "Bão sấm"
        case (.storm, .en): return "Storm"
        case (.foggy, .vi): return "Sương mù"
        case (.foggy, .en): return "Foggy"
        case (.snowy, .vi): return "Tuyết rơi"
        case (.snowy, .en): return "Snowy"
        }
    }

    public func localizedSummary(language: AppLanguage) -> String {
        switch (self, language) {
        case (.sunny, .vi): return "Nắng ấm, bầu trời trong xanh"
        case (.sunny, .en): return "Bright sunlight & clear skies"
        case (.cloudy, .vi): return "Ánh sáng dịu, mây trôi nhẹ"
        case (.cloudy, .en): return "Softer lighting & drifting clouds"
        case (.rainy, .vi): return "Hạt mưa nhẹ, mặt đất ẩm ướt"
        case (.rainy, .en): return "Gentle rain & glistening ground"
        case (.heavyRain, .vi): return "Mưa dày hạt, bầu trời tối hơn"
        case (.heavyRain, .en): return "Dense downpour & darker skies"
        case (.storm, .vi): return "Mây giông, gió mạnh & sấm chớp"
        case (.storm, .en): return "Dark storm clouds, wind & lightning"
        case (.foggy, .vi): return "Làn sương mỏng, tầm nhìn mờ ảo"
        case (.foggy, .en): return "Soft mist overlay & muted light"
        case (.snowy, .vi): return "Bông tuyết rơi nhẹ, không khí lạnh"
        case (.snowy, .en): return "Drifting snowflakes & frosty air"
        }
    }
}

public enum FarmWeatherIntensity: String, CaseIterable, Equatable, Hashable, Sendable, Codable {
    case low
    case medium
    case high

    public var particleMultiplier: CGFloat {
        switch self {
        case .low: return 0.55
        case .medium: return 1.0
        case .high: return 1.5
        }
    }

    public var audioMultiplier: Float {
        switch self {
        case .low: return 0.55
        case .medium: return 1.0
        case .high: return 1.35
        }
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch (self, language) {
        case (.low, .vi): return "Nhẹ"
        case (.low, .en): return "Low"
        case (.medium, .vi): return "Vừa"
        case (.medium, .en): return "Medium"
        case (.high, .vi): return "Mạnh"
        case (.high, .en): return "High"
        }
    }
}

private struct RGBA {
    let r: CGFloat
    let g: CGFloat
    let b: CGFloat
    let a: CGFloat
}

private struct AtmospherePalette {
    let tint: RGBA
    let sunbeamAlpha: CGFloat
    let sunbeamPosition: CGPoint
    let sunbeamRotation: CGFloat
    let lanternAlpha: CGFloat
    let fireflyAlpha: CGFloat
    let cloudAlpha: CGFloat
    let cloudDarkness: CGFloat
    let fogAlpha: CGFloat
    let wetGroundAlpha: CGFloat

    static func forState(time: FarmTimeOfDay, weather: FarmWeather, intensity: FarmWeatherIntensity) -> AtmospherePalette {
        // 1. Base Time-of-Day lighting, light direction & evening glow
        let baseTint: RGBA
        let baseSunAlpha: CGFloat
        let sunPos: CGPoint
        let sunRot: CGFloat
        let baseLantern: CGFloat
        let baseFirefly: CGFloat

        switch time {
        case .sunrise:
            baseTint = RGBA(r: 1.00, g: 0.78, b: 0.60, a: 0.14)
            baseSunAlpha = 0.40
            sunPos = CGPoint(x: 250, y: 260)
            sunRot = 0.22
            baseLantern = 0.20
            baseFirefly = 0.12
        case .morning:
            baseTint = RGBA(r: 1.00, g: 0.95, b: 0.81, a: 0.08)
            baseSunAlpha = 0.34
            sunPos = CGPoint(x: 150, y: 310)
            sunRot = 0.10
            baseLantern = 0.0
            baseFirefly = 0.0
        case .noon:
            baseTint = RGBA(r: 1.00, g: 0.99, b: 0.94, a: 0.03)
            baseSunAlpha = 0.38
            sunPos = CGPoint(x: 0, y: 340)
            sunRot = 0.0
            baseLantern = 0.0
            baseFirefly = 0.0
        case .afternoon:
            baseTint = RGBA(r: 1.00, g: 0.96, b: 0.87, a: 0.05)
            baseSunAlpha = 0.30
            sunPos = CGPoint(x: -180, y: 300)
            sunRot = -0.14
            baseLantern = 0.0
            baseFirefly = 0.0
        case .sunset:
            baseTint = RGBA(r: 0.96, g: 0.58, b: 0.31, a: 0.19)
            baseSunAlpha = 0.44
            sunPos = CGPoint(x: -280, y: 240)
            sunRot = -0.26
            baseLantern = 0.62
            baseFirefly = 0.58
        case .night:
            // Deep indigo-blue moonlit night that keeps farm sprites clearly readable
            baseTint = RGBA(r: 0.11, g: 0.16, b: 0.36, a: 0.38)
            baseSunAlpha = 0.04
            sunPos = CGPoint(x: -120, y: 320)
            sunRot = -0.08
            baseLantern = 0.96
            baseFirefly = 0.96
        }

        // 2. Weather lighting & atmospheric modulation
        let scale = min(1.3, max(0.65, intensity.particleMultiplier))
        let wTint: RGBA
        let sunDamp: CGFloat
        let cloudAlpha: CGFloat
        let cloudDarkness: CGFloat
        let fogAlpha: CGFloat
        let wetGroundAlpha: CGFloat
        let extraLantern: CGFloat

        switch weather {
        case .sunny:
            wTint = baseTint
            sunDamp = 1.0
            cloudAlpha = 0.0
            cloudDarkness = 0.0
            fogAlpha = 0.0
            wetGroundAlpha = 0.0
            extraLantern = 0.0
        case .cloudy:
            wTint = blend(baseTint, toward: RGBA(r: 0.68, g: 0.74, b: 0.80, a: max(baseTint.a, 0.15)), weight: 0.48)
            sunDamp = 0.38
            cloudAlpha = min(0.45, 0.28 * scale)
            cloudDarkness = 0.18
            fogAlpha = 0.0
            wetGroundAlpha = 0.0
            extraLantern = 0.05
        case .rainy:
            wTint = blend(baseTint, toward: RGBA(r: 0.46, g: 0.60, b: 0.75, a: max(baseTint.a, 0.20)), weight: 0.58)
            sunDamp = 0.22
            cloudAlpha = min(0.50, 0.32 * scale)
            cloudDarkness = 0.35
            fogAlpha = 0.05
            wetGroundAlpha = min(0.75, 0.52 * scale)
            extraLantern = 0.16
        case .heavyRain:
            wTint = blend(baseTint, toward: RGBA(r: 0.28, g: 0.40, b: 0.56, a: max(baseTint.a, 0.30)), weight: 0.68)
            sunDamp = 0.08
            cloudAlpha = min(0.68, 0.48 * scale)
            cloudDarkness = 0.58
            fogAlpha = 0.14
            wetGroundAlpha = min(0.92, 0.76 * scale)
            extraLantern = 0.35
        case .storm:
            wTint = blend(baseTint, toward: RGBA(r: 0.16, g: 0.21, b: 0.34, a: max(baseTint.a, 0.38)), weight: 0.76)
            sunDamp = 0.02
            cloudAlpha = min(0.80, 0.60 * scale)
            cloudDarkness = 0.80
            fogAlpha = 0.16
            wetGroundAlpha = min(0.95, 0.85 * scale)
            extraLantern = 0.52
        case .foggy:
            wTint = blend(baseTint, toward: RGBA(r: 0.84, g: 0.88, b: 0.90, a: max(baseTint.a, 0.26)), weight: 0.64)
            sunDamp = 0.16
            cloudAlpha = 0.22
            cloudDarkness = 0.08
            fogAlpha = min(0.62, 0.44 * scale)
            wetGroundAlpha = 0.12
            extraLantern = 0.24
        case .snowy:
            wTint = blend(baseTint, toward: RGBA(r: 0.80, g: 0.90, b: 0.99, a: max(baseTint.a, 0.20)), weight: 0.55)
            sunDamp = 0.30
            cloudAlpha = 0.24
            cloudDarkness = 0.05
            fogAlpha = 0.10
            wetGroundAlpha = 0.0
            extraLantern = 0.28
        }

        return AtmospherePalette(
            tint: wTint,
            sunbeamAlpha: baseSunAlpha * sunDamp,
            sunbeamPosition: sunPos,
            sunbeamRotation: sunRot,
            lanternAlpha: min(1.0, max(baseLantern, extraLantern)),
            fireflyAlpha: weather == .storm || weather == .heavyRain ? baseFirefly * 0.25 : baseFirefly,
            cloudAlpha: cloudAlpha,
            cloudDarkness: cloudDarkness,
            fogAlpha: fogAlpha,
            wetGroundAlpha: wetGroundAlpha
        )
    }

    private static func blend(_ a: RGBA, toward b: RGBA, weight w: CGFloat) -> RGBA {
        let clamped = min(1.0, max(0.0, w))
        return RGBA(
            r: a.r + (b.r - a.r) * clamped,
            g: a.g + (b.g - a.g) * clamped,
            b: a.b + (b.b - a.b) * clamped,
            a: a.a + (b.a - a.a) * clamped
        )
    }
}

/// Drives smooth day-to-night lighting transitions, directional sunbeams, warm building lantern glows,
/// 7 full weather states (Sunny, Cloudy, Rainy, Heavy Rain, Storm + Lightning, Foggy, Snowy),
/// automatic weather/day-night cycling, and zero per-frame allocations.
@MainActor
public final class FarmAtmosphereController {
    public private(set) var timeOfDay: FarmTimeOfDay
    public private(set) var weather: FarmWeather
    public private(set) var previousWeather: FarmWeather
    public private(set) var weatherIntensity: FarmWeatherIntensity = .medium

    /// When `true`, time-of-day syncs automatically from the game clock.
    public var autoDayNightEnabled: Bool = true
    /// Backward-compatible alias for `autoDayNightEnabled`.
    public var autoSyncClock: Bool {
        get { autoDayNightEnabled }
        set { autoDayNightEnabled = newValue }
    }
    /// When `true`, weather gently rotates on an automatic cycle; when `false`, manual weather stays locked.
    public var autoWeatherEnabled: Bool = false
    /// Toggles weather particles, clouds, fog, puddles & lightning while keeping time-of-day lighting smooth.
    public var weatherEffectsEnabled: Bool = true
    /// Fired whenever a storm lightning bolt strikes so audio can trigger a procedural thunder rumble.
    public var onThunderClap: (() -> Void)?
    /// Fired whenever automatic weather cycling changes the active weather so audio & UI stay in sync.
    public var onWeatherAutoChanged: ((FarmWeather) -> Void)?

    public let cameraOverlayNode = SKNode()
    private let screenTintNode: SKSpriteNode
    private let primarySunbeam: SKSpriteNode
    private let secondarySunbeam: SKSpriteNode
    private let cloudLayer = SKNode()
    private let puddleLayer = SKNode()
    private let fogLayer = SKNode()
    private let weatherLayer = SKNode()
    private let lightningFlashNode: SKSpriteNode

    private struct DriftingWeatherParticle {
        let node: SKSpriteNode
        var velocity: CGVector
        var spinSpeed: CGFloat
        var swayPhase: CGFloat
        let kind: ParticleKind
    }

    private enum ParticleKind {
        case petal
        case rain
        case snow
    }

    private struct DriftingBand {
        let node: SKSpriteNode
        let baseSpeed: CGFloat
        let baseY: CGFloat
    }

    private var petalParticles: [DriftingWeatherParticle] = []
    private var rainParticles: [DriftingWeatherParticle] = []
    private var snowParticles: [DriftingWeatherParticle] = []
    private var cloudBands: [DriftingBand] = []
    private var fogBands: [DriftingBand] = []
    private var puddleNodes: [SKShapeNode] = []
    private var lanternNodes: [SKSpriteNode] = []

    private var currentTint = RGBA(r: 1.0, g: 0.96, b: 0.87, a: 0.05)
    private var currentSunbeamAlpha: CGFloat = 0.30
    private var currentLanternAlpha: CGFloat = 0.0
    private var currentFireflyAlpha: CGFloat = 0.0
    private var currentCloudAlpha: CGFloat = 0.0
    private var currentFogAlpha: CGFloat = 0.0
    private var currentWetGroundAlpha: CGFloat = 0.0
    private var currentLightningAlpha: CGFloat = 0.0

    private var elapsed: TimeInterval = 0
    private var lightningCooldown: TimeInterval = 2.6
    private var autoWeatherElapsed: TimeInterval = 0
    public var autoWeatherIntervalSeconds: TimeInterval = 120.0

    public private(set) var isTransitionDemoActive: Bool = false
    private var transitionDemoElapsed: TimeInterval = 0
    private var transitionDemoIndex: Int = 0
    private let transitionDemoSequence: [FarmWeather] = [.sunny, .cloudy, .rainy, .heavyRain, .storm, .foggy, .snowy, .sunny]

    public var fireflyVisibility: CGFloat { currentFireflyAlpha }
    public var currentOverlayTintAlpha: CGFloat { currentTint.a }
    public var currentLanternGlowAlpha: CGFloat { currentLanternAlpha }
    public var currentFogVisibility: CGFloat { currentFogAlpha }
    public var currentCloudVisibility: CGFloat { currentCloudAlpha }
    public var currentWetGroundVisibility: CGFloat { currentWetGroundAlpha }
    public var currentLightningVisibility: CGFloat { currentLightningAlpha }

    public var activeRainParticleCount: Int {
        rainParticles.filter { !$0.node.isHidden && $0.node.alpha > 0.04 }.count
    }

    public var activeSnowParticleCount: Int {
        snowParticles.filter { !$0.node.isHidden && $0.node.alpha > 0.04 }.count
    }

    public init(initialDate: Date = Date(), weather: FarmWeather = .sunny) {
        self.timeOfDay = FarmTimeOfDay.from(date: initialDate)
        self.weather = weather
        self.previousWeather = weather

        cameraOverlayNode.zPosition = 90_000

        let coverSize = CGSize(width: 2_400, height: 2_400)
        self.screenTintNode = SKSpriteNode(color: SKColor(happyFarmHex: "#FFF7E2"), size: coverSize)
        self.screenTintNode.alpha = 0.05
        self.screenTintNode.blendMode = .alpha
        self.screenTintNode.zPosition = 1
        cameraOverlayNode.addChild(screenTintNode)

        self.primarySunbeam = CozyArtworkFactory.makeSprite(named: "fx_sunbeam_soft", targetWidth: 680)
        self.primarySunbeam.blendMode = .add
        self.primarySunbeam.position = CGPoint(x: -180, y: 300)
        self.primarySunbeam.alpha = 0.28
        self.primarySunbeam.zPosition = 2
        cameraOverlayNode.addChild(primarySunbeam)

        self.secondarySunbeam = CozyArtworkFactory.makeSprite(named: "fx_sunbeam_soft", targetWidth: 420)
        self.secondarySunbeam.blendMode = .add
        self.secondarySunbeam.position = CGPoint(x: -90, y: 230)
        self.secondarySunbeam.alpha = 0.16
        self.secondarySunbeam.zPosition = 3
        cameraOverlayNode.addChild(secondarySunbeam)

        puddleLayer.zPosition = 4
        cameraOverlayNode.addChild(puddleLayer)

        cloudLayer.zPosition = 5
        cameraOverlayNode.addChild(cloudLayer)

        fogLayer.zPosition = 6
        cameraOverlayNode.addChild(fogLayer)

        weatherLayer.zPosition = 7
        cameraOverlayNode.addChild(weatherLayer)

        self.lightningFlashNode = SKSpriteNode(color: .white, size: coverSize)
        self.lightningFlashNode.alpha = 0
        self.lightningFlashNode.blendMode = .add
        self.lightningFlashNode.zPosition = 8
        self.lightningFlashNode.isHidden = true
        cameraOverlayNode.addChild(lightningFlashNode)

        buildWeatherPools()
        applyImmediatePalette()
    }

    /// Backward-compatible full setter used by existing callers and tests.
    public func setAtmosphere(timeOfDay: FarmTimeOfDay, weather: FarmWeather, autoSync: Bool = false) {
        self.autoDayNightEnabled = autoSync
        self.timeOfDay = timeOfDay
        if weather != self.weather {
            self.previousWeather = self.weather
            self.weather = weather
        }
        self.isTransitionDemoActive = false
        if weather == .storm {
            lightningCooldown = 0.8
        }
    }

    /// Full environment configuration setter separating automatic day/night, automatic weather,
    /// intensity, and weather FX visibility.
    public func configureEnvironment(
        timeOfDay: FarmTimeOfDay,
        weather: FarmWeather,
        intensity: FarmWeatherIntensity,
        autoDayNight: Bool,
        autoWeather: Bool,
        weatherEffectsEnabled: Bool
    ) {
        self.autoDayNightEnabled = autoDayNight
        self.autoWeatherEnabled = autoWeather
        self.weatherEffectsEnabled = weatherEffectsEnabled
        self.weatherIntensity = intensity
        self.timeOfDay = timeOfDay
        if weather != self.weather {
            self.previousWeather = self.weather
            self.weather = weather
        }
        self.isTransitionDemoActive = false
        if weather == .storm {
            lightningCooldown = 0.9
        }
    }

    public func restorePreviousWeather() -> FarmWeather {
        let target = previousWeather
        previousWeather = weather
        weather = target
        autoWeatherEnabled = false
        isTransitionDemoActive = false
        return weather
    }

    public func startWeatherTransitionDemo() {
        isTransitionDemoActive = true
        autoWeatherEnabled = false
        transitionDemoElapsed = 0
        transitionDemoIndex = 0
        weather = transitionDemoSequence[0]
    }

    @discardableResult
    public func advanceAutomaticWeatherCycle() -> FarmWeather {
        let cycle: [FarmWeather] = [.sunny, .cloudy, .rainy, .heavyRain, .storm, .foggy, .snowy]
        let idx = cycle.firstIndex(of: weather) ?? 0
        let next = cycle[(idx + 1) % cycle.count]
        previousWeather = weather
        weather = next
        autoWeatherElapsed = 0
        onWeatherAutoChanged?(next)
        return next
    }

    public func resetToDefaultAtmosphere(now: Date) {
        isTransitionDemoActive = false
        autoDayNightEnabled = true
        autoWeatherEnabled = false
        weatherEffectsEnabled = true
        weatherIntensity = .medium
        previousWeather = weather
        weather = .sunny
        timeOfDay = FarmTimeOfDay.from(date: now)
        autoWeatherElapsed = 0
    }

    public func syncClockIfEnabled(now: Date) {
        guard autoDayNightEnabled else { return }
        let computed = FarmTimeOfDay.from(date: now)
        if computed != timeOfDay {
            timeOfDay = computed
        }
    }

    public func registerLanternGlows(_ nodes: [SKSpriteNode]) {
        lanternNodes = nodes
        for node in lanternNodes {
            node.alpha = currentLanternAlpha
        }
    }

    public func update(deltaTime dt: TimeInterval) {
        guard dt > 0 else { return }
        elapsed += dt

        // 1. Optional Tester weather-transition showcase or automatic weather cycle
        if isTransitionDemoActive {
            transitionDemoElapsed += dt
            if transitionDemoElapsed >= 1.8 {
                transitionDemoElapsed = 0
                transitionDemoIndex += 1
                if transitionDemoIndex < transitionDemoSequence.count {
                    previousWeather = weather
                    weather = transitionDemoSequence[transitionDemoIndex]
                    onWeatherAutoChanged?(weather)
                } else {
                    isTransitionDemoActive = false
                }
            }
        } else if autoWeatherEnabled {
            autoWeatherElapsed += dt
            if autoWeatherElapsed >= autoWeatherIntervalSeconds {
                _ = advanceAutomaticWeatherCycle()
            }
        }

        // 2. Smooth RGBA + directional lighting interpolation (avoids sudden brightness jumps)
        let target = AtmospherePalette.forState(time: timeOfDay, weather: weather, intensity: weatherIntensity)
        let lerpRate = min(1.0, CGFloat(dt) * 2.4)

        currentTint = RGBA(
            r: currentTint.r + (target.tint.r - currentTint.r) * lerpRate,
            g: currentTint.g + (target.tint.g - currentTint.g) * lerpRate,
            b: currentTint.b + (target.tint.b - currentTint.b) * lerpRate,
            a: currentTint.a + (target.tint.a - currentTint.a) * lerpRate
        )
        currentSunbeamAlpha += (target.sunbeamAlpha - currentSunbeamAlpha) * lerpRate
        currentLanternAlpha += (target.lanternAlpha - currentLanternAlpha) * lerpRate
        currentFireflyAlpha += (target.fireflyAlpha - currentFireflyAlpha) * lerpRate

        let targetCloud = weatherEffectsEnabled ? target.cloudAlpha : 0.0
        let targetFog = weatherEffectsEnabled ? target.fogAlpha : 0.0
        let targetWet = weatherEffectsEnabled ? target.wetGroundAlpha : 0.0

        currentCloudAlpha += (targetCloud - currentCloudAlpha) * lerpRate
        currentFogAlpha += (targetFog - currentFogAlpha) * lerpRate
        currentWetGroundAlpha += (targetWet - currentWetGroundAlpha) * lerpRate

        screenTintNode.color = SKColor(red: currentTint.r, green: currentTint.g, blue: currentTint.b, alpha: 1.0)
        screenTintNode.alpha = currentTint.a

        // Smooth sunbeam shift across sky for Sunrise -> Morning -> Noon -> Afternoon -> Sunset -> Night
        primarySunbeam.position = CGPoint(
            x: primarySunbeam.position.x + (target.sunbeamPosition.x - primarySunbeam.position.x) * lerpRate,
            y: primarySunbeam.position.y + (target.sunbeamPosition.y - primarySunbeam.position.y) * lerpRate
        )
        primarySunbeam.zRotation += (target.sunbeamRotation - primarySunbeam.zRotation) * lerpRate
        secondarySunbeam.position = CGPoint(x: primarySunbeam.position.x * 0.55, y: primarySunbeam.position.y - 65)
        secondarySunbeam.zRotation = primarySunbeam.zRotation * 0.85

        let sunBreath = 1.0 + CGFloat(sin(elapsed * 0.45)) * 0.05
        primarySunbeam.alpha = currentSunbeamAlpha
        primarySunbeam.setScale(sunBreath)
        secondarySunbeam.alpha = currentSunbeamAlpha * 0.62

        // Warm flickering lanterns on Farmhouse, Barn & Market at Sunset, Night, Rain & Storm
        let flicker = 0.92 + CGFloat(sin(elapsed * 3.1)) * 0.08
        for node in lanternNodes {
            node.alpha = currentLanternAlpha * flicker
        }

        // 3. Drifting Cloud Shadows, Fog Veil & Wet Ground Puddles
        updateCloudBands(deltaTime: dt, targetAlpha: currentCloudAlpha, darkness: target.cloudDarkness)
        updateFogBands(deltaTime: dt, targetAlpha: currentFogAlpha)
        updatePuddles(targetAlpha: currentWetGroundAlpha)

        // 4. Pooled Blossom Petals (warm sunny sunset / breezy cloudy meadow)
        let petalTargetAlpha: CGFloat = {
            guard weatherEffectsEnabled else { return 0.0 }
            if weather == .cloudy && timeOfDay != .night { return 0.52 }
            if timeOfDay == .sunset && weather == .sunny { return 0.48 }
            return 0.0
        }()
        updateParticles(&petalParticles, deltaTime: dt, activeCount: petalParticles.count, targetAlpha: petalTargetAlpha, speedScale: 1.0, windPush: 0)

        // 5. Pooled Rain Streaks (Rainy, Heavy Rain, Storm scaled by intensity across Landscape viewport)
        let rainSpec: (count: Int, alpha: CGFloat, speed: CGFloat, wind: CGFloat) = {
            guard weatherEffectsEnabled else { return (0, 0, 1, 0) }
            let mult = weatherIntensity.particleMultiplier
            switch weather {
            case .rainy:
                return (min(rainParticles.count, Int(round(44 * mult))), 0.78, 1.05, -24)
            case .heavyRain:
                return (min(rainParticles.count, Int(round(72 * mult))), 0.90, 1.38, -72)
            case .storm:
                return (min(rainParticles.count, Int(round(96 * mult))), 0.96, 1.72, -165)
            default:
                return (0, 0, 1, 0)
            }
        }()
        updateParticles(
            &rainParticles,
            deltaTime: dt,
            activeCount: rainSpec.count,
            targetAlpha: rainSpec.alpha,
            speedScale: rainSpec.speed,
            windPush: rainSpec.wind
        )

        // 6. Pooled Crisp Crystalline Snowflakes (Snowy scaled by intensity across Landscape viewport)
        let snowCount = (weatherEffectsEnabled && weather == .snowy)
            ? min(snowParticles.count, Int(round(56 * weatherIntensity.particleMultiplier)))
            : 0
        let snowAlpha: CGFloat = (weatherEffectsEnabled && weather == .snowy) ? 0.95 : 0.0
        updateParticles(
            &snowParticles,
            deltaTime: dt,
            activeCount: snowCount,
            targetAlpha: snowAlpha,
            speedScale: 0.85 + 0.25 * weatherIntensity.particleMultiplier,
            windPush: -20
        )

        // 7. Storm Lightning Flash & Thunder Trigger
        updateLightning(deltaTime: dt)
    }

    private func applyImmediatePalette() {
        let target = AtmospherePalette.forState(time: timeOfDay, weather: weather, intensity: weatherIntensity)
        currentTint = target.tint
        currentSunbeamAlpha = target.sunbeamAlpha
        currentLanternAlpha = target.lanternAlpha
        currentFireflyAlpha = target.fireflyAlpha
        currentCloudAlpha = weatherEffectsEnabled ? target.cloudAlpha : 0
        currentFogAlpha = weatherEffectsEnabled ? target.fogAlpha : 0
        currentWetGroundAlpha = weatherEffectsEnabled ? target.wetGroundAlpha : 0

        screenTintNode.color = SKColor(red: currentTint.r, green: currentTint.g, blue: currentTint.b, alpha: 1.0)
        screenTintNode.alpha = currentTint.a
        primarySunbeam.position = target.sunbeamPosition
        primarySunbeam.zRotation = target.sunbeamRotation
        primarySunbeam.alpha = currentSunbeamAlpha
        secondarySunbeam.alpha = currentSunbeamAlpha * 0.62
    }

    private func buildWeatherPools() {
        // 1. 12 pooled blossom petals & sunlit leaves
        for idx in 0..<12 {
            let name = (idx % 3 == 0) ? "fx_leaf_fresh" : "fx_petal_pink"
            let size: CGFloat = (idx % 3 == 0) ? 16 : 14
            let sprite = CozyArtworkFactory.makeSprite(named: name, targetWidth: size)
            sprite.position = CGPoint(x: CGFloat((idx * 97) % 1040) - 520, y: CGFloat((idx * 131) % 720) - 360)
            sprite.alpha = 0
            sprite.isHidden = true
            weatherLayer.addChild(sprite)

            petalParticles.append(
                DriftingWeatherParticle(
                    node: sprite,
                    velocity: CGVector(dx: 24 + CGFloat(idx % 4) * 7, dy: -22 - CGFloat(idx % 3) * 6),
                    spinSpeed: (idx % 2 == 0 ? 1.1 : -1.3),
                    swayPhase: CGFloat(idx) * 0.7,
                    kind: .petal
                )
            )
        }

        // 2. 96 pooled glistening elongated rain streaks tightly framing the Landscape viewport
        let rainStreakTex = makeRainStreakTexture()
        for idx in 0..<96 {
            let depth = CGFloat(idx % 3) // 0=far, 1=mid, 2=near parallax
            let w: CGFloat = 2.4 + depth * 0.9
            let h: CGFloat = 22.0 + depth * 9.0
            let sprite = SKSpriteNode(texture: rainStreakTex, size: CGSize(width: w, height: h))
            sprite.position = CGPoint(x: CGFloat((idx * 67) % 1000) - 500, y: CGFloat((idx * 89) % 560) - 280)
            sprite.zRotation = -0.18
            sprite.alpha = 0
            sprite.isHidden = true
            weatherLayer.addChild(sprite)

            rainParticles.append(
                DriftingWeatherParticle(
                    node: sprite,
                    velocity: CGVector(dx: -62 - depth * 16, dy: -390 - depth * 75 - CGFloat(idx % 4) * 24),
                    spinSpeed: 0,
                    swayPhase: 0,
                    kind: .rain
                )
            )
        }

        // 3. 72 pooled multi-depth glowing 6-point crystal snowflakes for Snowy weather
        let snowTex = makeSoftSnowflakeTexture()
        for idx in 0..<72 {
            let depth = CGFloat(idx % 3)
            let size: CGFloat = 6.5 + depth * 3.4 + CGFloat(idx % 2) * 1.5
            let sprite = SKSpriteNode(texture: snowTex, size: CGSize(width: size, height: size))
            sprite.position = CGPoint(x: CGFloat((idx * 79) % 1000) - 500, y: CGFloat((idx * 103) % 560) - 280)
            sprite.alpha = 0
            sprite.isHidden = true
            weatherLayer.addChild(sprite)

            snowParticles.append(
                DriftingWeatherParticle(
                    node: sprite,
                    velocity: CGVector(dx: -14 + CGFloat(idx % 3) * 8, dy: -38 - depth * 18 - CGFloat(idx % 4) * 8),
                    spinSpeed: (idx % 2 == 0 ? 0.75 : -0.75),
                    swayPhase: CGFloat(idx) * 0.55,
                    kind: .snow
                )
            )
        }

        // 4. 5 pooled drifting Cloud Shadow banks (Cloudy / Rain / Storm)
        let cloudTex = makeSoftCloudBankTexture()
        for idx in 0..<5 {
            let width: CGFloat = 460 + CGFloat(idx % 3) * 140
            let height: CGFloat = width * 0.36
            let sprite = SKSpriteNode(texture: cloudTex, size: CGSize(width: width, height: height))
            let yPos: CGFloat = 240 - CGFloat(idx) * 115
            sprite.position = CGPoint(x: CGFloat(idx * 260) - 520, y: yPos)
            sprite.alpha = 0
            sprite.isHidden = true
            cloudLayer.addChild(sprite)
            cloudBands.append(DriftingBand(node: sprite, baseSpeed: 18 + CGFloat(idx % 3) * 8, baseY: yPos))
        }

        // 5. 4 pooled drifting Fog Veil sheets (Foggy / misty rain)
        let fogTex = makeSoftFogTexture()
        for idx in 0..<4 {
            let sprite = SKSpriteNode(texture: fogTex, size: CGSize(width: 1180, height: 320))
            let yPos: CGFloat = -220 + CGFloat(idx) * 145
            sprite.position = CGPoint(x: CGFloat(idx * 220) - 330, y: yPos)
            sprite.alpha = 0
            sprite.isHidden = true
            fogLayer.addChild(sprite)
            fogBands.append(DriftingBand(node: sprite, baseSpeed: (idx % 2 == 0 ? 12 : -10), baseY: yPos))
        }

        // 6. 6 shimmering ground puddle ripples (Rainy / Heavy Rain / Storm)
        let puddleCoords: [CGPoint] = [
            CGPoint(x: -240, y: -110),
            CGPoint(x: 190, y: -140),
            CGPoint(x: -60, y: -195),
            CGPoint(x: 310, y: -40),
            CGPoint(x: -320, y: 20),
            CGPoint(x: 80, y: 95)
        ]
        for (idx, pt) in puddleCoords.enumerated() {
            let w: CGFloat = 44 + CGFloat(idx % 3) * 14
            let h: CGFloat = w * 0.44
            let shape = SKShapeNode(ellipseOf: CGSize(width: w, height: h))
            shape.fillColor = SKColor(red: 0.62, green: 0.80, blue: 0.96, alpha: 0.24)
            shape.strokeColor = SKColor(red: 0.88, green: 0.95, blue: 1.0, alpha: 0.50)
            shape.lineWidth = 1.2
            shape.position = pt
            shape.alpha = 0
            shape.isHidden = true
            puddleLayer.addChild(shape)
            puddleNodes.append(shape)
        }
    }

    private func updateCloudBands(deltaTime dt: TimeInterval, targetAlpha: CGFloat, darkness: CGFloat) {
        let cdt = CGFloat(dt)
        let windMult: CGFloat = (weather == .storm) ? 2.6 : 1.0
        let shade = max(0.18, 0.92 - darkness * 0.72)
        let color = SKColor(red: shade * 0.92, green: shade * 0.95, blue: shade, alpha: 1.0)
        for band in cloudBands {
            band.node.color = color
            band.node.colorBlendFactor = 1.0
            band.node.alpha = targetAlpha
            band.node.isHidden = targetAlpha < 0.01
            guard !band.node.isHidden else { continue }
            var x = band.node.position.x + band.baseSpeed * windMult * cdt
            if x > 760 { x = -760 }
            band.node.position = CGPoint(x: x, y: band.baseY)
        }
    }

    private func updateFogBands(deltaTime dt: TimeInterval, targetAlpha: CGFloat) {
        let cdt = CGFloat(dt)
        for (idx, band) in fogBands.enumerated() {
            let pulse = 0.88 + 0.12 * CGFloat(sin(elapsed * 0.55 + Double(idx)))
            band.node.alpha = targetAlpha * pulse
            band.node.isHidden = targetAlpha < 0.01
            guard !band.node.isHidden else { continue }
            var x = band.node.position.x + band.baseSpeed * cdt
            if x > 580 { x = -580 }
            if x < -580 { x = 580 }
            band.node.position = CGPoint(x: x, y: band.baseY)
        }
    }

    private func updatePuddles(targetAlpha: CGFloat) {
        for (idx, puddle) in puddleNodes.enumerated() {
            if targetAlpha < 0.01 {
                puddle.alpha = 0
                puddle.isHidden = true
                continue
            }
            puddle.isHidden = false
            let ripple = 0.88 + 0.14 * CGFloat(sin(elapsed * 3.4 + Double(idx) * 1.1))
            puddle.alpha = targetAlpha * 0.55
            puddle.setScale(ripple)
        }
    }

    private func updateLightning(deltaTime dt: TimeInterval) {
        guard weatherEffectsEnabled && weather == .storm else {
            currentLightningAlpha = max(0, currentLightningAlpha - CGFloat(dt) * 4.0)
            lightningFlashNode.alpha = currentLightningAlpha
            lightningFlashNode.isHidden = currentLightningAlpha < 0.01
            return
        }

        lightningCooldown -= dt
        if lightningCooldown <= 0 {
            currentLightningAlpha = min(0.75, 0.52 * weatherIntensity.particleMultiplier)
            let intervalBase = weatherIntensity == .high ? 3.2 : (weatherIntensity == .low ? 6.5 : 4.6)
            lightningCooldown = intervalBase + Double(abs(sin(elapsed * 1.73))) * 2.2
            onThunderClap?()
        } else if currentLightningAlpha > 0 {
            currentLightningAlpha = max(0, currentLightningAlpha - CGFloat(dt) * 2.8)
        }

        lightningFlashNode.alpha = currentLightningAlpha
        lightningFlashNode.isHidden = currentLightningAlpha < 0.01
    }

    private func updateParticles(
        _ pool: inout [DriftingWeatherParticle],
        deltaTime dt: TimeInterval,
        activeCount: Int,
        targetAlpha: CGFloat,
        speedScale: CGFloat,
        windPush: CGFloat
    ) {
        let cdt = CGFloat(dt)
        let alphaRate = min(1.0, cdt * 3.4)
        for idx in pool.indices {
            let desiredAlpha: CGFloat = (idx < activeCount) ? targetAlpha : 0.0
            let node = pool[idx].node
            node.alpha += (desiredAlpha - node.alpha) * alphaRate
            if node.alpha < 0.01 && desiredAlpha == 0 {
                node.isHidden = true
                continue
            }
            node.isHidden = false

            var pos = node.position
            switch pool[idx].kind {
            case .rain:
                let vx = (pool[idx].velocity.dx + windPush) * speedScale
                let vy = pool[idx].velocity.dy * speedScale
                pos.x += vx * cdt
                pos.y += vy * cdt
                node.zRotation = max(-0.55, min(-0.12, atan2(vx, -vy) * 0.55))
            case .snow:
                pool[idx].swayPhase += cdt * 1.9
                pos.x += (pool[idx].velocity.dx + windPush + sin(pool[idx].swayPhase) * 24) * cdt
                pos.y += pool[idx].velocity.dy * speedScale * cdt
                node.zRotation += pool[idx].spinSpeed * cdt
            case .petal:
                pool[idx].swayPhase += cdt * 2.1
                pos.x += (pool[idx].velocity.dx + sin(pool[idx].swayPhase) * 14) * cdt
                pos.y += pool[idx].velocity.dy * cdt
                node.zRotation += pool[idx].spinSpeed * cdt
            }

            if pos.y < -290 { pos.y = 290 }
            if pos.x > 520 { pos.x = -520 }
            if pos.x < -520 { pos.x = 520 }
            node.position = pos
        }
    }

    /// Builds a SpriteKit texture with strict premultiplied RGBA8 alpha via CGImage.
    /// Prevents SpriteKit/Metal additive-white rectangle artifacts where transparent pixels (alpha == 0)
    /// must carry (R=0, G=0, B=0, A=0).
    private func makePremultipliedTexture(
        width w: Int,
        height h: Int,
        pixelColor: (_ x: Int, _ y: Int) -> (r: Double, g: Double, b: Double, a: Double)
    ) -> SKTexture {
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        for y in 0..<h {
            for x in 0..<w {
                let c = pixelColor(x, y)
                let a = max(0.0, min(1.0, c.a))
                let i = (y * w + x) * 4
                pixels[i]     = UInt8(max(0, min(255, Int(round(c.r * a * 255.0)))))
                pixels[i + 1] = UInt8(max(0, min(255, Int(round(c.g * a * 255.0)))))
                pixels[i + 2] = UInt8(max(0, min(255, Int(round(c.b * a * 255.0)))))
                pixels[i + 3] = UInt8(max(0, min(255, Int(round(a * 255.0)))))
            }
        }
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        if let provider = CGDataProvider(data: Data(pixels) as CFData),
           let cgImage = CGImage(
               width: w,
               height: h,
               bitsPerComponent: 8,
               bitsPerPixel: 32,
               bytesPerRow: w * 4,
               space: colorSpace,
               bitmapInfo: bitmapInfo,
               provider: provider,
               decode: nil,
               shouldInterpolate: true,
               intent: .defaultIntent
           ) {
            return SKTexture(cgImage: cgImage)
        }
        return SKTexture(data: Data(pixels), size: CGSize(width: w, height: h))
    }

    private func makeRainStreakTexture() -> SKTexture {
        let w = 8
        let h = 48
        let halfW = Double(w) * 0.5
        return makePremultipliedTexture(width: w, height: h) { x, y in
            // Vertical gradient: bright rounded drop tip at bottom (y=h-1 in CG top-down), tapered tail upward
            let v = Double(h - 1 - y) / Double(h - 1)
            let tailFade = pow(1.0 - v, 1.45)
            let tipBoost = (h - 1 - y) < 6 ? Double(h - y) / 6.0 : 1.0
            let dx = abs((Double(x) + 0.5 - halfW) / halfW)
            let core = max(0.0, 1.0 - dx * dx)
            let a = min(1.0, core * tailFade * tipBoost)
            return (0.86, 0.93, 1.0, a)
        }
    }

    private func makeSoftSnowflakeTexture() -> SKTexture {
        let size = 32
        let half = Double(size) * 0.5
        return makePremultipliedTexture(width: size, height: size) { x, y in
            let dx = (Double(x) + 0.5 - half) / half
            let dy = (Double(y) + 0.5 - half) / half
            let r = sqrt(dx * dx + dy * dy)
            if r >= 0.95 {
                return (0.0, 0.0, 0.0, 0.0)
            }
            let angle = atan2(dy, dx)
            let spokes = pow(abs(cos(angle * 3.0)), 6.0)
            let radialFade = max(0.0, 1.0 - r / 0.95)
            let crystal = radialFade * radialFade * (0.50 + 0.50 * spokes)
            let core = max(0.0, 1.0 - r * 2.1)
            let a = min(1.0, max(crystal, core * core))
            return (1.0, 1.0, 1.0, a)
        }
    }

    private func makeSoftCloudBankTexture() -> SKTexture {
        let w = 64
        let h = 24
        return makePremultipliedTexture(width: w, height: h) { x, y in
            let nx = (Double(x) + 0.5 - Double(w) * 0.5) / (Double(w) * 0.5)
            let ny = (Double(y) + 0.5 - Double(h) * 0.5) / (Double(h) * 0.5)
            let d = sqrt(nx * nx + ny * ny)
            if d >= 0.96 {
                return (0.0, 0.0, 0.0, 0.0)
            }
            let t = max(0.0, 1.0 - d / 0.96)
            let soft = t * t * t * 0.65
            return (1.0, 1.0, 1.0, soft)
        }
    }

    private func makeSoftFogTexture() -> SKTexture {
        let w = 64
        let h = 24
        return makePremultipliedTexture(width: w, height: h) { x, y in
            let nx = (Double(x) + 0.5 - Double(w) * 0.5) / (Double(w) * 0.5)
            let ny = (Double(y) + 0.5 - Double(h) * 0.5) / (Double(h) * 0.5)
            let d = sqrt(nx * nx + ny * ny)
            if d >= 0.96 {
                return (0.0, 0.0, 0.0, 0.0)
            }
            let t = max(0.0, 1.0 - d / 0.96)
            let soft = t * t * t * 0.55
            return (0.92, 0.95, 0.98, soft)
        }
    }
}

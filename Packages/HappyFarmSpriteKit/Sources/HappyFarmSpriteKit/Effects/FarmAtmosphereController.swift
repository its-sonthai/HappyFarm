import CoreGraphics
import Foundation
import HappyFarmCore
import SpriteKit

public enum FarmTimeOfDay: String, CaseIterable, Equatable, Hashable, Sendable {
    case morning
    case afternoon
    case goldenHour
    case twilight

    public static func from(date: Date, calendar: Calendar = .current) -> FarmTimeOfDay {
        let hour = calendar.component(.hour, from: date)
        switch hour {
        case 6..<11:
            return .morning
        case 11..<16:
            return .afternoon
        case 16..<20:
            return .goldenHour
        default:
            return .twilight
        }
    }

    public var next: FarmTimeOfDay {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return .morning }
        return all[(idx + 1) % all.count]
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch (self, language) {
        case (.morning, .vi): return "Bình minh"
        case (.morning, .en): return "Morning"
        case (.afternoon, .vi): return "Nắng trưa"
        case (.afternoon, .en): return "Sunny Day"
        case (.goldenHour, .vi): return "Hoàng hôn"
        case (.goldenHour, .en): return "Golden Hour"
        case (.twilight, .vi): return "Chạng vạng"
        case (.twilight, .en): return "Cozy Dusk"
        }
    }

    public var iconSpriteName: String {
        switch self {
        case .morning, .afternoon:
            return "ui_time_sun"
        case .goldenHour, .twilight:
            return "ui_time_sunset"
        }
    }

    public var isEveningGlowActive: Bool {
        self == .goldenHour || self == .twilight
    }
}

public enum FarmWeather: String, CaseIterable, Equatable, Hashable, Sendable {
    case sunny
    case blossomBreeze
    case sunshower

    public var next: FarmWeather {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return .sunny }
        return all[(idx + 1) % all.count]
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch (self, language) {
        case (.sunny, .vi): return "Nắng đẹp"
        case (.sunny, .en): return "Clear Sky"
        case (.blossomBreeze, .vi): return "Gió hoa"
        case (.blossomBreeze, .en): return "Blossom Breeze"
        case (.sunshower, .vi): return "Mưa nhẹ"
        case (.sunshower, .en): return "Sunshower"
        }
    }
}

private struct AtmospherePalette {
    let tintHex: String
    let tintAlpha: CGFloat
    let sunbeamAlpha: CGFloat
    let lanternAlpha: CGFloat
    let fireflyAlpha: CGFloat

    static func forTime(_ time: FarmTimeOfDay, weather: FarmWeather) -> AtmospherePalette {
        let rainDamp: CGFloat = (weather == .sunshower) ? 0.55 : 1.0
        switch time {
        case .morning:
            return AtmospherePalette(
                tintHex: weather == .sunshower ? "#B6D4EE" : "#FFF3CE",
                tintAlpha: weather == .sunshower ? 0.14 : 0.08,
                sunbeamAlpha: 0.34 * rainDamp,
                lanternAlpha: 0.0,
                fireflyAlpha: 0.0
            )
        case .afternoon:
            return AtmospherePalette(
                tintHex: weather == .sunshower ? "#9EC0DF" : "#FFF7E2",
                tintAlpha: weather == .sunshower ? 0.15 : 0.04,
                sunbeamAlpha: 0.28 * rainDamp,
                lanternAlpha: 0.0,
                fireflyAlpha: 0.0
            )
        case .goldenHour:
            return AtmospherePalette(
                tintHex: "#F49A52",
                tintAlpha: 0.17,
                sunbeamAlpha: 0.44 * rainDamp,
                lanternAlpha: 0.58,
                fireflyAlpha: 0.55
            )
        case .twilight:
            // Cozy pastel indigo twilight — always preserves sharp farm readability!
            return AtmospherePalette(
                tintHex: "#31417A",
                tintAlpha: 0.24,
                sunbeamAlpha: 0.05,
                lanternAlpha: 0.92,
                fireflyAlpha: 0.95
            )
        }
    }
}

/// Drives smooth day-to-evening lighting transitions, warm building lantern glows,
/// blossom petal breeze, and gentle cozy sunshowers with zero per-frame allocations.
@MainActor
public final class FarmAtmosphereController {
    public private(set) var timeOfDay: FarmTimeOfDay
    public private(set) var weather: FarmWeather
    public var autoSyncClock: Bool = true

    public let cameraOverlayNode = SKNode()
    private let screenTintNode: SKSpriteNode
    private let primarySunbeam: SKSpriteNode
    private let secondarySunbeam: SKSpriteNode
    private let weatherLayer = SKNode()

    private struct DriftingWeatherParticle {
        let node: SKSpriteNode
        var velocity: CGVector
        var spinSpeed: CGFloat
        var swayPhase: CGFloat
        let isRain: Bool
    }

    private var petalParticles: [DriftingWeatherParticle] = []
    private var rainParticles: [DriftingWeatherParticle] = []
    private var lanternNodes: [SKSpriteNode] = []

    private var currentTintAlpha: CGFloat = 0.04
    private var currentSunbeamAlpha: CGFloat = 0.28
    private var currentLanternAlpha: CGFloat = 0.0
    private var currentFireflyAlpha: CGFloat = 0.0
    private var elapsed: TimeInterval = 0

    public var fireflyVisibility: CGFloat { currentFireflyAlpha }
    public var currentOverlayTintAlpha: CGFloat { currentTintAlpha }
    public var currentLanternGlowAlpha: CGFloat { currentLanternAlpha }

    public init(initialDate: Date = Date(), weather: FarmWeather = .sunny) {
        self.timeOfDay = FarmTimeOfDay.from(date: initialDate)
        self.weather = weather

        cameraOverlayNode.zPosition = 90_000

        let coverSize = CGSize(width: 2_200, height: 2_200)
        self.screenTintNode = SKSpriteNode(color: SKColor(happyFarmHex: "#FFF7E2"), size: coverSize)
        self.screenTintNode.alpha = 0.04
        self.screenTintNode.blendMode = .alpha
        self.screenTintNode.zPosition = 1
        cameraOverlayNode.addChild(screenTintNode)

        self.primarySunbeam = CozyArtworkFactory.makeSprite(named: "fx_sunbeam_soft", targetWidth: 680)
        self.primarySunbeam.blendMode = .add
        self.primarySunbeam.position = CGPoint(x: -240, y: 310)
        self.primarySunbeam.alpha = 0.28
        self.primarySunbeam.zPosition = 2
        cameraOverlayNode.addChild(primarySunbeam)

        self.secondarySunbeam = CozyArtworkFactory.makeSprite(named: "fx_sunbeam_soft", targetWidth: 420)
        self.secondarySunbeam.blendMode = .add
        self.secondarySunbeam.position = CGPoint(x: -110, y: 240)
        self.secondarySunbeam.alpha = 0.16
        self.secondarySunbeam.zPosition = 3
        cameraOverlayNode.addChild(secondarySunbeam)

        weatherLayer.zPosition = 4
        cameraOverlayNode.addChild(weatherLayer)

        buildWeatherPools()
        applyImmediatePalette()
    }

    public func setAtmosphere(timeOfDay: FarmTimeOfDay, weather: FarmWeather, autoSync: Bool = false) {
        self.autoSyncClock = autoSync
        self.timeOfDay = timeOfDay
        self.weather = weather
        let target = AtmospherePalette.forTime(timeOfDay, weather: weather)
        screenTintNode.color = SKColor(happyFarmHex: target.tintHex)
    }

    public func syncClockIfEnabled(now: Date) {
        guard autoSyncClock else { return }
        let computed = FarmTimeOfDay.from(date: now)
        if computed != timeOfDay {
            timeOfDay = computed
            let target = AtmospherePalette.forTime(timeOfDay, weather: weather)
            screenTintNode.color = SKColor(happyFarmHex: target.tintHex)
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

        let target = AtmospherePalette.forTime(timeOfDay, weather: weather)
        let lerpRate = min(1.0, CGFloat(dt) * 2.4)

        currentTintAlpha += (target.tintAlpha - currentTintAlpha) * lerpRate
        currentSunbeamAlpha += (target.sunbeamAlpha - currentSunbeamAlpha) * lerpRate
        currentLanternAlpha += (target.lanternAlpha - currentLanternAlpha) * lerpRate
        currentFireflyAlpha += (target.fireflyAlpha - currentFireflyAlpha) * lerpRate

        screenTintNode.alpha = currentTintAlpha
        let sunBreath = 1.0 + CGFloat(sin(elapsed * 0.45)) * 0.06
        primarySunbeam.alpha = currentSunbeamAlpha
        primarySunbeam.setScale(sunBreath)
        secondarySunbeam.alpha = currentSunbeamAlpha * 0.62

        // Gentle lantern warm flicker on buildings at Golden Hour & Twilight
        let flicker = 0.92 + CGFloat(sin(elapsed * 3.1)) * 0.08
        for node in lanternNodes {
            node.alpha = currentLanternAlpha * flicker
        }

        // Update pooled Blossom Breeze petals (active during blossomBreeze or soft golden hour!)
        let petalTargetAlpha: CGFloat = {
            if weather == .blossomBreeze { return 0.90 }
            if timeOfDay == .goldenHour && weather == .sunny { return 0.45 }
            return 0.0
        }()
        updateParticles(&petalParticles, deltaTime: dt, targetAlpha: petalTargetAlpha)

        // Update pooled Cozy Sunshower raindrops
        let rainTargetAlpha: CGFloat = (weather == .sunshower) ? 0.62 : 0.0
        updateParticles(&rainParticles, deltaTime: dt, targetAlpha: rainTargetAlpha)
    }

    private func applyImmediatePalette() {
        let target = AtmospherePalette.forTime(timeOfDay, weather: weather)
        screenTintNode.color = SKColor(happyFarmHex: target.tintHex)
        currentTintAlpha = target.tintAlpha
        currentSunbeamAlpha = target.sunbeamAlpha
        currentLanternAlpha = target.lanternAlpha
        currentFireflyAlpha = target.fireflyAlpha
        screenTintNode.alpha = currentTintAlpha
        primarySunbeam.alpha = currentSunbeamAlpha
        secondarySunbeam.alpha = currentSunbeamAlpha * 0.62
    }

    private func buildWeatherPools() {
        // 12 pooled blossom petals & sunlit leaves
        for idx in 0..<12 {
            let name = (idx % 3 == 0) ? "fx_leaf_fresh" : "fx_petal_pink"
            let size: CGFloat = (idx % 3 == 0) ? 16 : 14
            let sprite = CozyArtworkFactory.makeSprite(named: name, targetWidth: size)
            let startX = CGFloat((idx * 97) % 900) - 450
            let startY = CGFloat((idx * 131) % 900) - 450
            sprite.position = CGPoint(x: startX, y: startY)
            sprite.alpha = 0
            weatherLayer.addChild(sprite)

            petalParticles.append(
                DriftingWeatherParticle(
                    node: sprite,
                    velocity: CGVector(dx: 24 + CGFloat(idx % 4) * 7, dy: -22 - CGFloat(idx % 3) * 6),
                    spinSpeed: (idx % 2 == 0 ? 1.1 : -1.3),
                    swayPhase: CGFloat(idx) * 0.7,
                    isRain: false
                )
            )
        }

        // 18 pooled gentle cozy sunshower drops
        for idx in 0..<18 {
            let sprite = CozyArtworkFactory.makeSprite(named: "fx_raindrop", targetWidth: 7)
            let startX = CGFloat((idx * 83) % 900) - 450
            let startY = CGFloat((idx * 113) % 900) - 450
            sprite.position = CGPoint(x: startX, y: startY)
            sprite.zRotation = -0.18
            sprite.alpha = 0
            weatherLayer.addChild(sprite)

            rainParticles.append(
                DriftingWeatherParticle(
                    node: sprite,
                    velocity: CGVector(dx: -54, dy: -360 - CGFloat(idx % 4) * 35),
                    spinSpeed: 0,
                    swayPhase: 0,
                    isRain: true
                )
            )
        }
    }

    private func updateParticles(
        _ pool: inout [DriftingWeatherParticle],
        deltaTime dt: TimeInterval,
        targetAlpha: CGFloat
    ) {
        let cdt = CGFloat(dt)
        let alphaRate = min(1.0, cdt * 3.0)
        for idx in pool.indices {
            let node = pool[idx].node
            node.alpha += (targetAlpha - node.alpha) * alphaRate
            if node.alpha < 0.01 && targetAlpha == 0 {
                node.isHidden = true
                continue
            }
            node.isHidden = false

            var pos = node.position
            if pool[idx].isRain {
                pos.x += pool[idx].velocity.dx * cdt
                pos.y += pool[idx].velocity.dy * cdt
            } else {
                pool[idx].swayPhase += cdt * 2.1
                pos.x += (pool[idx].velocity.dx + sin(pool[idx].swayPhase) * 14) * cdt
                pos.y += pool[idx].velocity.dy * cdt
                node.zRotation += pool[idx].spinSpeed * cdt
            }

            // Wrap seamlessly around camera viewport
            if pos.y < -480 { pos.y = 480 }
            if pos.x > 480 { pos.x = -480 }
            if pos.x < -480 { pos.x = 480 }
            node.position = pos
        }
    }
}

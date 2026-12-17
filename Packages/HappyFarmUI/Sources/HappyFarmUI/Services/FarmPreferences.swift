import Foundation
import HappyFarmSpriteKit
import Observation

@MainActor
@Observable
public final class FarmPreferences {
    private enum Keys {
        static let bgmVolume = "happyfarm.pref.bgmVolume"
        static let sfxVolume = "happyfarm.pref.sfxVolume"
        static let hapticsEnabled = "happyfarm.pref.hapticsEnabled"
        static let notificationsEnabled = "happyfarm.pref.notificationsEnabled"
        static let environmentEffectsEnabled = "happyfarm.pref.environmentEffectsEnabled"
        static let autoWeatherEnabled = "happyfarm.pref.autoWeatherEnabled"
        static let autoDayNightEnabled = "happyfarm.pref.autoDayNightEnabled"
        static let manualWeather = "happyfarm.pref.manualWeather"
        static let previousWeather = "happyfarm.pref.previousWeather"
        static let manualTimeOfDay = "happyfarm.pref.manualTimeOfDay"
        static let weatherEffectsEnabled = "happyfarm.pref.weatherEffectsEnabled"
        static let weatherIntensity = "happyfarm.pref.weatherIntensity"
        static let ambientSoundEnabled = "happyfarm.pref.ambientSoundEnabled"
        static let rainSoundEnabled = "happyfarm.pref.rainSoundEnabled"
        static let windSoundEnabled = "happyfarm.pref.windSoundEnabled"
        static let cameraFollowByDefault = "happyfarm.pref.cameraFollowByDefault"
        static let confirmExpensiveActions = "happyfarm.pref.confirmExpensiveActions"
        static let testerModeEnabled = "happyfarm.pref.testerModeEnabled"
    }

    private let defaults: UserDefaults
    public var onEnvironmentPreferenceChanged: (() -> Void)?

    public var bgmVolume: Double {
        didSet {
            let clamped = min(1.0, max(0.0, bgmVolume))
            if clamped != bgmVolume {
                bgmVolume = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.bgmVolume)
            CozyAudioService.shared.bgmVolume = Float(clamped)
        }
    }

    public var sfxVolume: Double {
        didSet {
            let clamped = min(1.0, max(0.0, sfxVolume))
            if clamped != sfxVolume {
                sfxVolume = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.sfxVolume)
            CozyAudioService.shared.sfxVolume = Float(clamped)
            syncAudioAmbience()
        }
    }

    public var hapticsEnabled: Bool {
        didSet {
            defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled)
            CozyHaptics.isEnabled = hapticsEnabled
        }
    }

    public var notificationsEnabled: Bool {
        didSet {
            defaults.set(notificationsEnabled, forKey: Keys.notificationsEnabled)
        }
    }

    public var environmentEffectsEnabled: Bool {
        didSet {
            defaults.set(environmentEffectsEnabled, forKey: Keys.environmentEffectsEnabled)
            onEnvironmentPreferenceChanged?()
        }
    }

    public var autoWeatherEnabled: Bool {
        didSet {
            defaults.set(autoWeatherEnabled, forKey: Keys.autoWeatherEnabled)
            onEnvironmentPreferenceChanged?()
        }
    }

    public var autoDayNightEnabled: Bool {
        didSet {
            defaults.set(autoDayNightEnabled, forKey: Keys.autoDayNightEnabled)
            onEnvironmentPreferenceChanged?()
        }
    }

    public var manualWeather: FarmWeather {
        didSet {
            if oldValue != manualWeather {
                previousWeather = oldValue
            }
            defaults.set(manualWeather.rawValue, forKey: Keys.manualWeather)
            syncAudioAmbience()
            onEnvironmentPreferenceChanged?()
        }
    }

    public var previousWeather: FarmWeather {
        didSet {
            defaults.set(previousWeather.rawValue, forKey: Keys.previousWeather)
        }
    }

    public var manualTimeOfDay: FarmTimeOfDay {
        didSet {
            defaults.set(manualTimeOfDay.rawValue, forKey: Keys.manualTimeOfDay)
            onEnvironmentPreferenceChanged?()
        }
    }

    public var weatherEffectsEnabled: Bool {
        didSet {
            defaults.set(weatherEffectsEnabled, forKey: Keys.weatherEffectsEnabled)
            onEnvironmentPreferenceChanged?()
        }
    }

    public var weatherIntensity: FarmWeatherIntensity {
        didSet {
            defaults.set(weatherIntensity.rawValue, forKey: Keys.weatherIntensity)
            syncAudioAmbience()
            onEnvironmentPreferenceChanged?()
        }
    }

    public var ambientSoundEnabled: Bool {
        didSet {
            defaults.set(ambientSoundEnabled, forKey: Keys.ambientSoundEnabled)
            syncAudioAmbience()
        }
    }

    public var rainSoundEnabled: Bool {
        didSet {
            defaults.set(rainSoundEnabled, forKey: Keys.rainSoundEnabled)
            syncAudioAmbience()
        }
    }

    public var windSoundEnabled: Bool {
        didSet {
            defaults.set(windSoundEnabled, forKey: Keys.windSoundEnabled)
            syncAudioAmbience()
        }
    }

    public var cameraFollowByDefault: Bool {
        didSet {
            defaults.set(cameraFollowByDefault, forKey: Keys.cameraFollowByDefault)
        }
    }

    public var confirmExpensiveActions: Bool {
        didSet {
            defaults.set(confirmExpensiveActions, forKey: Keys.confirmExpensiveActions)
        }
    }

    #if DEBUG
    /// Enabled by default in DEBUG / development builds and persisted across dev sessions.
    public var testerModeEnabled: Bool {
        didSet {
            defaults.set(testerModeEnabled, forKey: Keys.testerModeEnabled)
        }
    }
    #endif

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        let storedBGM = defaults.object(forKey: Keys.bgmVolume) as? Double ?? 0.45
        let storedSFX = defaults.object(forKey: Keys.sfxVolume) as? Double ?? 0.80
        let storedHaptics = defaults.object(forKey: Keys.hapticsEnabled) as? Bool ?? true
        let storedNotifs = defaults.object(forKey: Keys.notificationsEnabled) as? Bool ?? true
        let storedEnvFX = defaults.object(forKey: Keys.environmentEffectsEnabled) as? Bool ?? true
        let storedAutoWeather = defaults.object(forKey: Keys.autoWeatherEnabled) as? Bool ?? true
        let storedAutoDayNight = defaults.object(forKey: Keys.autoDayNightEnabled) as? Bool ?? true
        let storedWeatherRaw = defaults.string(forKey: Keys.manualWeather) ?? FarmWeather.sunny.rawValue
        let storedPrevWeatherRaw = defaults.string(forKey: Keys.previousWeather) ?? FarmWeather.sunny.rawValue
        let storedTimeRaw = defaults.string(forKey: Keys.manualTimeOfDay) ?? FarmTimeOfDay.afternoon.rawValue
        let storedWeatherFX = defaults.object(forKey: Keys.weatherEffectsEnabled) as? Bool ?? true
        let storedIntensityRaw = defaults.string(forKey: Keys.weatherIntensity) ?? FarmWeatherIntensity.medium.rawValue
        let storedAmbient = defaults.object(forKey: Keys.ambientSoundEnabled) as? Bool ?? true
        let storedRain = defaults.object(forKey: Keys.rainSoundEnabled) as? Bool ?? true
        let storedWind = defaults.object(forKey: Keys.windSoundEnabled) as? Bool ?? true
        let storedCamFollow = defaults.object(forKey: Keys.cameraFollowByDefault) as? Bool ?? false
        let storedConfirm = defaults.object(forKey: Keys.confirmExpensiveActions) as? Bool ?? true

        self.bgmVolume = min(1.0, max(0.0, storedBGM))
        self.sfxVolume = min(1.0, max(0.0, storedSFX))
        self.hapticsEnabled = storedHaptics
        self.notificationsEnabled = storedNotifs
        self.environmentEffectsEnabled = storedEnvFX
        self.autoWeatherEnabled = storedAutoWeather
        self.autoDayNightEnabled = storedAutoDayNight
        self.manualWeather = FarmWeather(rawValue: storedWeatherRaw) ?? .sunny
        self.previousWeather = FarmWeather(rawValue: storedPrevWeatherRaw) ?? .sunny
        self.manualTimeOfDay = FarmTimeOfDay(rawValue: storedTimeRaw) ?? .afternoon
        self.weatherEffectsEnabled = storedWeatherFX
        self.weatherIntensity = FarmWeatherIntensity(rawValue: storedIntensityRaw) ?? .medium
        self.ambientSoundEnabled = storedAmbient
        self.rainSoundEnabled = storedRain
        self.windSoundEnabled = storedWind
        self.cameraFollowByDefault = storedCamFollow
        self.confirmExpensiveActions = storedConfirm

        #if DEBUG
        self.testerModeEnabled = defaults.object(forKey: Keys.testerModeEnabled) as? Bool ?? true
        #endif

        applyToSubsystems()
    }

    public func applyToSubsystems() {
        CozyHaptics.isEnabled = hapticsEnabled
        CozyAudioService.shared.bgmVolume = Float(bgmVolume)
        CozyAudioService.shared.sfxVolume = Float(sfxVolume)
        syncAudioAmbience()
    }

    public func syncAudioAmbience(activeWeather: FarmWeather? = nil) {
        CozyAudioService.shared.updateWeatherAmbience(
            weather: activeWeather ?? manualWeather,
            intensity: weatherIntensity,
            ambientEnabled: ambientSoundEnabled,
            rainEnabled: rainSoundEnabled,
            windEnabled: windSoundEnabled
        )
    }

    public func resetEnvironmentToDefault(now: Date = Date()) {
        autoWeatherEnabled = true
        autoDayNightEnabled = true
        manualWeather = .sunny
        manualTimeOfDay = FarmTimeOfDay.from(date: now)
        weatherEffectsEnabled = true
        environmentEffectsEnabled = true
        weatherIntensity = .medium
        ambientSoundEnabled = true
        rainSoundEnabled = true
        windSoundEnabled = true
    }
}

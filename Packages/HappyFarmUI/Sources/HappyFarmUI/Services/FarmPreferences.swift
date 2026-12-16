import Foundation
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
    }

    private let defaults: UserDefaults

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
        }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        let storedBGM = defaults.object(forKey: Keys.bgmVolume) as? Double ?? 0.45
        let storedSFX = defaults.object(forKey: Keys.sfxVolume) as? Double ?? 0.80
        let storedHaptics = defaults.object(forKey: Keys.hapticsEnabled) as? Bool ?? true
        let storedNotifs = defaults.object(forKey: Keys.notificationsEnabled) as? Bool ?? true
        let storedEnvFX = defaults.object(forKey: Keys.environmentEffectsEnabled) as? Bool ?? true

        self.bgmVolume = min(1.0, max(0.0, storedBGM))
        self.sfxVolume = min(1.0, max(0.0, storedSFX))
        self.hapticsEnabled = storedHaptics
        self.notificationsEnabled = storedNotifs
        self.environmentEffectsEnabled = storedEnvFX

        applyToSubsystems()
    }

    public func applyToSubsystems() {
        CozyHaptics.isEnabled = hapticsEnabled
        CozyAudioService.shared.bgmVolume = Float(bgmVolume)
        CozyAudioService.shared.sfxVolume = Float(sfxVolume)
    }
}

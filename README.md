# Happy Farm – My Little Village

A complete, production-ready 2D isometric cozy farming simulation game for **iPhone & iPad** (iOS 17+) built with **Swift 6**, **SwiftUI**, **SpriteKit**, **SwiftData**, and **StoreKit 2**, featuring **100 hand-crafted Retina visual assets** and full **English & Vietnamese** bilingual support.

## Highlights

- **Farming System:** 10 crops with 4 distinct visual stages (`emptySoil → planted → growing → readyToHarvest`), tap & drag-sweep gestures, wind sway animations, and water/harvest particles.
- **Animal System:** 6 species (Chicken, Cow, Duck, Sheep, Goat, Pig) across animated enclosures with idle, walking, eating, and harvest states + Tier 1–3 upgrades.
- **Production System:** 5 artisan factories (Feed Mill, Bakery, Dairy Factory, Juice Factory, Jam Factory) with 26 value-added recipes and offline-accurate sequential queues.
- **Economy & Progression:** 30 levels (up to 36 farm plots + 5 endgame perks), 6 unlockable land zones on a 32×32 valley, 15 decorations with Village Cozy Charm bonus, 6-slot Villager Order Board, 15 Main Quests, 12 Daily Mission templates + 4/4 Bonus Chest, and 7-Day Daily Rewards.
- **UI/UX & Audio:** All 10 native SwiftUI screens with cozy storybook glossy controls (zero SF Symbols, zero emojis), 5-step interactive chibi Mina onboarding, procedural `AVAudioEngine` pastoral BGM & SFX, tactile haptics, and responsive iPhone + iPad layouts.
- **Offline & Persistence:** Dual-slot (`primary` + `backup`) SwiftData repository with FNV-1a checksum self-healing, debounced auto-save, multi-hour `OfflineSimulator` with Welcome-Back summary banner, clock-skew protection, and opt-in `UNUserNotificationCenter` harvest reminders.
- **Player-First Monetization:** StoreKit 2 IAP (`StoreKitManager` + `App/Resources/StoreConfig.storekit`) with cryptographic receipt verification, transaction deduplication, Restore Purchases (`AppStore.sync()`), and 100% voluntary rewarded gifts (zero forced ads).
- **App Store Ready:** Includes `App/Resources/PrivacyInfo.xcprivacy`, `ITSAppUsesNonExemptEncryption = false`, warm `LaunchBackground`, and bilingual App Store metadata.

## Modular Architecture

| Module | Responsibility | Platform Dependencies |
| :--- | :--- | :--- |
| `Packages/HappyFarmCore` | Headless simulation engines, 7 JSON catalogs, value-type `FarmState`, `OfflineSimulator`, `NotificationPlanBuilder` | Foundation only |
| `Packages/HappyFarmPersistence` | SwiftData dual-slot persistence, FNV-1a checksums, schema migrator | Foundation, SwiftData |
| `Packages/HappyFarmSpriteKit` | 2D Isometric 2:1 projection, 100 Retina PNG sprites, cached `FarmArtCatalog`, `FarmScene`, camera & sweep gestures | SpriteKit |
| `Packages/HappyFarmUI` | Responsive SwiftUI design system (`CozyTheme`), 10 native screens, FTUE onboarding, `CozyAudioService`, `FarmPreferences` | SwiftUI, AVFoundation |
| `Packages/HappyFarmMonetization` | StoreKit 2 `StoreKitManager`, 7 IAP specs, opt-in `RewardedAdService` | StoreKit |
| `App/` | iOS app shell, `GameStore` coordinator, `FarmNotificationScheduler`, Privacy Manifest, App Icon | All packages |

## Quick Start (macOS / Xcode 16+)

```bash
# 1. Run modular Swift Package unit tests
swift test --package-path Packages/HappyFarmCore
swift test --package-path Packages/HappyFarmPersistence
swift test --package-path Packages/HappyFarmSpriteKit
swift test --package-path Packages/HappyFarmMonetization

# 2. Generate Xcode project
brew install xcodegen
xcodegen generate

# 3. Open in Xcode (use App/Resources/StoreConfig.storekit for local IAP testing)
open HappyFarm.xcodeproj
```

## Documentation

- [Docs/GDD.md](Docs/GDD.md) — Complete Game Design Document, economy formulas, 30-level progression table, and 10-phase development roadmap.
- [Docs/APP_STORE_CHECKLIST.md](Docs/APP_STORE_CHECKLIST.md) — Bilingual App Store Connect metadata (EN/VI), IAP table, Privacy Nutrition Label, Apple Review notes, and TestFlight release checklist.

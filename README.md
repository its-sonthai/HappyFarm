# Happy Farm – My Little Village

A cozy 2D isometric farming simulation game for **iPhone & iPad** built with **Swift 6**, **SwiftUI**, **SpriteKit**, **SwiftData**, and **StoreKit 2**.

## Architecture

| Module | Responsibility | Platform Dependencies |
| :--- | :--- | :--- |
| `Packages/HappyFarmCore` | Headless simulation engines, JSON catalogs, value-type `FarmState`, deterministic `GameClock`, offline simulator | Foundation only |
| `Packages/HappyFarmPersistence` | SwiftData persistence, atomic snapshots, dual-slot backup recovery | Foundation, SwiftData |
| `Packages/HappyFarmSpriteKit` | 2D Isometric 2:1 projection, `FarmScene`, camera, sweep gestures, cozy animations | SpriteKit |
| `Packages/HappyFarmUI` | Responsive SwiftUI design system (`CozyTheme`), 10 native screens, FTUE onboarding | SwiftUI |
| `Packages/HappyFarmMonetization` | StoreKit 2 IAP & opt-in Rewarded Ad service protocols | StoreKit |
| `App/` | iOS app shell, `GameStore` coordinator, asset catalog | All packages |

## Quick Start (macOS / Xcode 16+)

```bash
# 1. Run pure-Swift domain tests
swift test --package-path Packages/HappyFarmCore

# 2. Generate Xcode project
brew install xcodegen
xcodegen generate

# 3. Open in Xcode
open HappyFarm.xcodeproj
```

## Documentation

See [Docs/GDD.md](Docs/GDD.md) for the complete Game Design Document, economy formulas, 30-level progression table, and 10-phase development roadmap.

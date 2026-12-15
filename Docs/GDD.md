# Happy Farm – My Little Village — Game Design Document (Approved Baseline)

> Version: 1.0 (Phase 1 Approved)  
> Target Platform: iOS 17+ (iPhone primary, iPad adaptive)  
> Tech Stack: Swift 6, SwiftUI, SpriteKit, SwiftData, StoreKit 2

## 1. Core Concept & Visual Direction
- **Genre:** Relaxing 2D Isometric (2:1) Farming Simulation Game.
- **Aesthetic:** Cozy golden-hour storybook palette (`#88B955` sage grass, `#8B5E3C` dry soil, `#5E3D26` watered soil, `#4E342E` soft espresso outlines, `#FFF8E7` cream UI, `#F6AE2D` honey amber accents).
- **Design Pillars:**
  1. Zero-stress cozy progression (crops never wither, animals never flee).
  2. Fluid one-hand/two-hand touch with tap-and-drag sweep planting, watering, and harvesting.
  3. Interconnected farm-to-factory economy (`Wheat → Flour → Bread`, `Milk → Cheese`, `Strawberry → Strawberry Jam`, `Tomato → Tomato Juice`, `Pig → Golden Truffle → Truffle Cheese`).
  4. Bilingual Vietnamese & English support (`vi` / `en`).

## 2. Core Gameplay Systems
- **Farming (10 Crops, 4 Plot States):** `emptySoil → planted → growing (watered) → readyToHarvest`.
- **Animals (6 Species, 3 States):** `hungry → producing → readyToCollect` (Chicken, Cow, Duck, Sheep, Goat, Pig).
- **Production (5 Buildings, 26 Recipes):** Feed Mill, Bakery, Dairy Factory, Juice Factory, Jam Factory with sequential queues (2 default slots, expandable to 5) and Lv 1–3 speed upgrades.
- **Economy & Progression:** Coins + Gems, atomic non-negative transaction validation, 30 Levels (`XP(L) = round10(40 * L^1.75 + 10 * L)`), 15 Main Quests, Daily Missions (4/day), Order Board (+20% Coins / +50% XP bonus), 7-Day Daily Rewards, 6 Expandable Land Zones, Silo/Barn Storage Upgrades.
- **Monetization:** 100% player-first — no forced ads; opt-in Rewarded Ads and StoreKit 2 IAP (Starter Pack, Gem Packs, Cosmetics).

## 3. Data Source of Truth
All static game definitions live in `Packages/HappyFarmCore/Sources/HappyFarmCore/Resources/`:
- `items.json` (52 items)
- `crops.json` (10 crops)
- `animals.json` (6 animals & pens)
- `production.json` (5 buildings & 26 recipes)
- `levels.json` (30 levels)
- `quests.json` (15 main quests, 12 daily mission templates, 7-day rewards)
- `world.json` (32×32 map, starter layout, 6 land zones, 15 decorations)

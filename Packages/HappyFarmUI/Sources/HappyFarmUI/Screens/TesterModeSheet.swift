#if DEBUG
import HappyFarmCore
import HappyFarmSpriteKit
import SwiftUI

public struct TesterModeSheet: View {
    public let state: FarmState
    public let catalog: GameCatalog
    public let isSandboxActive: Bool
    public let timeScale: Double
    public let isTimePaused: Bool
    public let currentWeather: FarmWeather
    public let currentTimeOfDay: FarmTimeOfDay
    public let debugOptions: SceneDebugOverlayOptions
    public let debugReport: String
    public let hasSavedTestState: Bool

    public let onToggleSandbox: (Bool) -> Void
    public let onAddLevels: (Int) -> Void
    public let onSetLevel: (Int) -> Void
    public let onUnlockAllLevels: () -> Void
    public let onUnlockAllBuildings: () -> Void
    public let onUnlockAllCrops: () -> Void
    public let onUnlockAllAnimals: () -> Void
    public let onUnlockAllContent: () -> Void
    public let onAddCoins: (Int) -> Void
    public let onAddGems: (Int) -> Void
    public let onAddAllSeeds: () -> Void
    public let onAddAllMaterials: () -> Void
    public let onAddAllProducts: () -> Void
    public let onFillInventory: () -> Void
    public let onSetTimeScale: (Double) -> Void
    public let onTogglePauseTime: () -> Void
    public let onInstantCrops: () -> Void
    public let onInstantProduction: () -> Void
    public let onCompleteAllTimers: () -> Void
    public let onUnlockAllLand: () -> Void
    public let onResetLand: () -> Void
    public let onFillTerrain: () -> Void
    public let onClearObstacles: () -> Void
    public let onEnableBuildMode: () -> Void
    public let onUpdateDebugOptions: (SceneDebugOverlayOptions) -> Void
    public let onForceWeather: (FarmWeather) -> Void
    public let onForceTimeOfDay: (FarmTimeOfDay) -> Void
    public let onTestWeatherTransitions: () -> Void
    public let onTestAutoWeatherCycle: () -> Void
    public let onResetWeather: () -> Void
    public let onSpawnAllAnimals: () -> Void
    public let onUnlockAllPets: () -> Void
    public let onForceCropStage: (TesterCropForceStage) -> Void
    public let onCompleteQuest: () -> Void
    public let onResetDailyMissions: () -> Void
    public let onTriggerRewards: () -> Void
    public let onTestCompanionAI: () -> Void
    public let onSaveTestState: () -> Void
    public let onLoadTestState: () -> Void
    public let onResetTestData: () -> Void
    public let onRestoreDefaultState: () -> Void
    public let onClose: () -> Void

    private enum TesterTab: Int, CaseIterable {
        case level = 0
        case economy = 1
        case time = 2
        case world = 3
        case weather = 4
        case gameplay = 5
        case data = 6

        var title: String {
            switch self {
            case .level: return "Level"
            case .economy: return "Economy"
            case .time: return "Time"
            case .world: return "World"
            case .weather: return "Weather"
            case .gameplay: return "Gameplay"
            case .data: return "Data"
            }
        }
    }

    @State private var selectedTab: TesterTab = .level
    @State private var customLevelDraft: Double = 10
    @State private var showResetConfirm = false
    @State private var showRestoreDefaultConfirm = false

    public init(
        state: FarmState,
        catalog: GameCatalog,
        isSandboxActive: Bool,
        timeScale: Double,
        isTimePaused: Bool,
        currentWeather: FarmWeather,
        currentTimeOfDay: FarmTimeOfDay,
        debugOptions: SceneDebugOverlayOptions,
        debugReport: String,
        hasSavedTestState: Bool = false,
        onToggleSandbox: @escaping (Bool) -> Void,
        onAddLevels: @escaping (Int) -> Void,
        onSetLevel: @escaping (Int) -> Void,
        onUnlockAllLevels: @escaping () -> Void,
        onUnlockAllBuildings: @escaping () -> Void,
        onUnlockAllCrops: @escaping () -> Void,
        onUnlockAllAnimals: @escaping () -> Void,
        onUnlockAllContent: @escaping () -> Void,
        onAddCoins: @escaping (Int) -> Void,
        onAddGems: @escaping (Int) -> Void,
        onAddAllSeeds: @escaping () -> Void,
        onAddAllMaterials: @escaping () -> Void,
        onAddAllProducts: @escaping () -> Void,
        onFillInventory: @escaping () -> Void,
        onSetTimeScale: @escaping (Double) -> Void,
        onTogglePauseTime: @escaping () -> Void,
        onInstantCrops: @escaping () -> Void,
        onInstantProduction: @escaping () -> Void,
        onCompleteAllTimers: @escaping () -> Void,
        onUnlockAllLand: @escaping () -> Void,
        onResetLand: @escaping () -> Void,
        onFillTerrain: @escaping () -> Void,
        onClearObstacles: @escaping () -> Void,
        onEnableBuildMode: @escaping () -> Void,
        onUpdateDebugOptions: @escaping (SceneDebugOverlayOptions) -> Void,
        onForceWeather: @escaping (FarmWeather) -> Void,
        onForceTimeOfDay: @escaping (FarmTimeOfDay) -> Void,
        onTestWeatherTransitions: @escaping () -> Void,
        onTestAutoWeatherCycle: @escaping () -> Void,
        onResetWeather: @escaping () -> Void,
        onSpawnAllAnimals: @escaping () -> Void,
        onUnlockAllPets: @escaping () -> Void,
        onForceCropStage: @escaping (TesterCropForceStage) -> Void,
        onCompleteQuest: @escaping () -> Void,
        onResetDailyMissions: @escaping () -> Void,
        onTriggerRewards: @escaping () -> Void,
        onTestCompanionAI: @escaping () -> Void,
        onSaveTestState: @escaping () -> Void,
        onLoadTestState: @escaping () -> Void,
        onResetTestData: @escaping () -> Void,
        onRestoreDefaultState: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.state = state
        self.catalog = catalog
        self.isSandboxActive = isSandboxActive
        self.timeScale = timeScale
        self.isTimePaused = isTimePaused
        self.currentWeather = currentWeather
        self.currentTimeOfDay = currentTimeOfDay
        self.debugOptions = debugOptions
        self.debugReport = debugReport
        self.hasSavedTestState = hasSavedTestState
        self.onToggleSandbox = onToggleSandbox
        self.onAddLevels = onAddLevels
        self.onSetLevel = onSetLevel
        self.onUnlockAllLevels = onUnlockAllLevels
        self.onUnlockAllBuildings = onUnlockAllBuildings
        self.onUnlockAllCrops = onUnlockAllCrops
        self.onUnlockAllAnimals = onUnlockAllAnimals
        self.onUnlockAllContent = onUnlockAllContent
        self.onAddCoins = onAddCoins
        self.onAddGems = onAddGems
        self.onAddAllSeeds = onAddAllSeeds
        self.onAddAllMaterials = onAddAllMaterials
        self.onAddAllProducts = onAddAllProducts
        self.onFillInventory = onFillInventory
        self.onSetTimeScale = onSetTimeScale
        self.onTogglePauseTime = onTogglePauseTime
        self.onInstantCrops = onInstantCrops
        self.onInstantProduction = onInstantProduction
        self.onCompleteAllTimers = onCompleteAllTimers
        self.onUnlockAllLand = onUnlockAllLand
        self.onResetLand = onResetLand
        self.onFillTerrain = onFillTerrain
        self.onClearObstacles = onClearObstacles
        self.onEnableBuildMode = onEnableBuildMode
        self.onUpdateDebugOptions = onUpdateDebugOptions
        self.onForceWeather = onForceWeather
        self.onForceTimeOfDay = onForceTimeOfDay
        self.onTestWeatherTransitions = onTestWeatherTransitions
        self.onTestAutoWeatherCycle = onTestAutoWeatherCycle
        self.onResetWeather = onResetWeather
        self.onSpawnAllAnimals = onSpawnAllAnimals
        self.onUnlockAllPets = onUnlockAllPets
        self.onForceCropStage = onForceCropStage
        self.onCompleteQuest = onCompleteQuest
        self.onResetDailyMissions = onResetDailyMissions
        self.onTriggerRewards = onTriggerRewards
        self.onTestCompanionAI = onTestCompanionAI
        self.onSaveTestState = onSaveTestState
        self.onLoadTestState = onLoadTestState
        self.onResetTestData = onResetTestData
        self.onRestoreDefaultState = onRestoreDefaultState
        self.onClose = onClose
        self._customLevelDraft = State(initialValue: Double(state.player.level))
    }

    private var primaryText: Color { CozyTheme.primaryText }
    private var secondaryText: Color { CozyTheme.secondaryText }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                sandboxBanner
                tabStrip

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        switch selectedTab {
                        case .level: levelSection
                        case .economy: economySection
                        case .time: timeSection
                        case .world: worldSection
                        case .weather: weatherSection
                        case .gameplay: gameplaySection
                        case .data: dataSection
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 20)
                }
            }
            .background(CozyTheme.settingsBackground.ignoresSafeArea())
            .navigationTitle("Tester Mode (DEBUG)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { onClose() }
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(primaryText)
                }
            }
            .alert("Reset Test Data?", isPresented: $showResetConfirm) {
                Button("Cancel", role: .cancel) {}
                Button("Reset", role: .destructive) { onResetTestData() }
            } message: {
                Text("Resets the isolated test state back to Level 1 defaults. Production SwiftData save is protected.")
            }
            .alert("Restore Default Game State?", isPresented: $showRestoreDefaultConfirm) {
                Button("Cancel", role: .cancel) {}
                Button("Restore Defaults", role: .destructive) {
                    onRestoreDefaultState()
                    onClose()
                }
            } message: {
                Text("Exits test sandbox and resets the farm back to a fresh Level 1 starter village.")
            }
        }
        .preferredColorScheme(.light)
        .tint(CozyTheme.accentGreen)
    }

    private var tabStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(TesterTab.allCases, id: \.self) { tab in
                    let isSelected = (selectedTab == tab)
                    Button {
                        CozyHaptics.lightTap()
                        selectedTab = tab
                    } label: {
                        Text(tab.title)
                            .font(.system(size: 12, weight: .heavy, design: .rounded))
                            .foregroundStyle(isSelected ? .white : primaryText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(isSelected ? CozyTheme.accentGreen : CozyTheme.settingsCard)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule().stroke(
                                    isSelected ? CozyTheme.espressoOutline : CozyTheme.cardBorder,
                                    lineWidth: 1.4
                                )
                            )
                    }
                    .buttonStyle(CozyPressButtonStyle())
                }
            }
            .padding(.horizontal)
        }
    }

    private var sandboxBanner: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(isSandboxActive ? "TEST SANDBOX ACTIVE — REAL SAVE PROTECTED" : "TEST MODE READY (AUTO-SANDBOX ON ACTION)")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(isSandboxActive ? CozyTheme.accentGreen : Color(hex: "#B54A28"))
                Text(
                    isSandboxActive
                        ? "All cheats mutate live game state in memory; toggle OFF anytime to restore your real farm."
                        : "Running any tester control automatically isolates changes from your production save."
                )
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .foregroundStyle(secondaryText)
            }
            Spacer()
            Toggle("", isOn: Binding(get: { isSandboxActive }, set: { onToggleSandbox($0) }))
                .labelsHidden()
                .tint(CozyTheme.accentGreen)
        }
        .padding(10)
        .background(CozyTheme.settingsCard)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(CozyTheme.cardBorder, lineWidth: 1.5))
        .padding(.horizontal)
    }

    private var levelSection: some View {
        testerCard(title: "Level & Unlock Control") {
            Text("Current Level: \(state.player.level) / \(catalog.maxLevel)  •  XP: \(state.player.xp)")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(primaryText)

            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "+1 Level", palette: .leafGreen) { onAddLevels(1) }
                CozyGlossyActionButton(title: "+5 Levels", palette: .leafGreen) { onAddLevels(5) }
                CozyGlossyActionButton(title: "+10 Levels", palette: .leafGreen) { onAddLevels(10) }
            }

            HStack(spacing: 10) {
                Text("Custom: Lv \(Int(customLevelDraft))")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(primaryText)
                Slider(value: $customLevelDraft, in: 1...Double(catalog.maxLevel), step: 1)
                    .tint(CozyTheme.accentGreen)
                CozyGlossyActionButton(title: "Set Level", palette: .skyBlue) { onSetLevel(Int(customLevelDraft)) }
            }

            Divider()

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                CozyGlossyActionButton(title: "Unlock All Levels", palette: .honeyAmber) { onUnlockAllLevels() }
                CozyGlossyActionButton(title: "Unlock All Buildings", palette: .honeyAmber) { onUnlockAllBuildings() }
                CozyGlossyActionButton(title: "Unlock All Crops", palette: .leafGreen) { onUnlockAllCrops() }
                CozyGlossyActionButton(title: "Unlock All Animals", palette: .skyBlue) { onUnlockAllAnimals() }
            }

            CozyGlossyActionButton(title: "Unlock Everything (Lv 30 + Land + Pets + Inventory)", palette: .honeyAmber) {
                onUnlockAllContent()
            }
        }
    }

    private var economySection: some View {
        testerCard(title: "Economy & Inventory Control") {
            Text("Coins: \(state.player.coins)  •  Gems: \(state.player.gems)")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(primaryText)

            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "+1,000 Coins", palette: .honeyAmber) { onAddCoins(1_000) }
                CozyGlossyActionButton(title: "+10,000 Coins", palette: .honeyAmber) { onAddCoins(10_000) }
                CozyGlossyActionButton(title: "+100,000 Coins", palette: .honeyAmber) { onAddCoins(100_000) }
            }

            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "+100 Gems", palette: .skyBlue) { onAddGems(100) }
                CozyGlossyActionButton(title: "+1,000 Gems", palette: .skyBlue) { onAddGems(1_000) }
            }

            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "Add All Seeds", palette: .leafGreen) { onAddAllSeeds() }
                CozyGlossyActionButton(title: "Add All Materials", palette: .leafGreen) { onAddAllMaterials() }
                CozyGlossyActionButton(title: "Add All Products", palette: .leafGreen) { onAddAllProducts() }
            }

            CozyGlossyActionButton(title: "Fill Full Inventory & Decorations", palette: .honeyAmber) { onFillInventory() }
        }
    }

    private var timeSection: some View {
        testerCard(title: "Game Clock & Timers") {
            Text("Clock Speed: \(isTimePaused ? "PAUSED" : "\(Int(timeScale))x")")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(primaryText)

            HStack(spacing: 6) {
                ForEach([1.0, 2.0, 5.0, 10.0, 50.0], id: \.self) { mult in
                    CozyGlossyActionButton(
                        title: mult == 1.0 ? "1x" : "x\(Int(mult))",
                        palette: (!isTimePaused && abs(timeScale - mult) < 0.1) ? .leafGreen : .skyBlue
                    ) {
                        onSetTimeScale(mult)
                    }
                }
                CozyGlossyActionButton(title: isTimePaused ? "Resume" : "Pause", palette: .softCoral) {
                    onTogglePauseTime()
                }
            }

            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "Instant Crop Growth", palette: .leafGreen) { onInstantCrops() }
                CozyGlossyActionButton(title: "Instant Production", palette: .honeyAmber) { onInstantProduction() }
                CozyGlossyActionButton(title: "Complete All Timers", palette: .skyBlue) { onCompleteAllTimers() }
            }
        }
    }

    private var worldSection: some View {
        testerCard(title: "World & Debug Overlays") {
            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "Unlock All Land", palette: .leafGreen) { onUnlockAllLand() }
                CozyGlossyActionButton(title: "Clear Obstacles", palette: .honeyAmber) { onClearObstacles() }
                CozyGlossyActionButton(title: "Fill Plots", palette: .skyBlue) { onFillTerrain() }
            }

            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "Enable Build Mode", palette: .leafGreen) {
                    onEnableBuildMode()
                    onClose()
                }
                CozyGlossyActionButton(title: "Reset Land", palette: .softCoral) { onResetLand() }
            }

            Divider()

            Text("Visual Debug Overlays")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(primaryText)

            overlayToggle("Show Grid", keyPath: \.showGridOverlay)
            overlayToggle("Show Collision Boxes", keyPath: \.showCollisionBoxes)
            overlayToggle("Show Object Occupancy", keyPath: \.showOccupancyMap)
            overlayToggle("Show Navigation Paths", keyPath: \.showNavigationPaths)
            overlayToggle("Show Entity Coordinates", keyPath: \.showEntityPositions)
        }
    }

    private var weatherSection: some View {
        testerCard(title: "Weather & Atmosphere Testing") {
            Text("Active: \(currentWeather.localizedTitle(language: .en))  •  \(currentTimeOfDay.localizedTitle(language: .en))")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(primaryText)

            Text("Force Weather (bypasses progression)")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(secondaryText)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                CozyGlossyActionButton(title: "Force Sunny", palette: currentWeather == .sunny ? .leafGreen : .honeyAmber) {
                    onForceWeather(.sunny)
                }
                CozyGlossyActionButton(title: "Force Rainy", palette: currentWeather == .rainy ? .leafGreen : .skyBlue) {
                    onForceWeather(.rainy)
                }
                CozyGlossyActionButton(title: "Force Storm", palette: currentWeather == .storm ? .leafGreen : .softCoral) {
                    onForceWeather(.storm)
                }
                CozyGlossyActionButton(title: "Force Fog", palette: currentWeather == .foggy ? .leafGreen : .skyBlue) {
                    onForceWeather(.foggy)
                }
                CozyGlossyActionButton(title: "Force Snow", palette: currentWeather == .snowy ? .leafGreen : .skyBlue) {
                    onForceWeather(.snowy)
                }
                CozyGlossyActionButton(title: "Heavy Rain", palette: currentWeather == .heavyRain ? .leafGreen : .skyBlue) {
                    onForceWeather(.heavyRain)
                }
            }

            Divider()

            Text("Force Time of Day")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(secondaryText)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                CozyGlossyActionButton(title: "Sunrise", palette: currentTimeOfDay == .sunrise ? .leafGreen : .honeyAmber) {
                    onForceTimeOfDay(.sunrise)
                }
                CozyGlossyActionButton(title: "Noon", palette: currentTimeOfDay == .noon ? .leafGreen : .honeyAmber) {
                    onForceTimeOfDay(.noon)
                }
                CozyGlossyActionButton(title: "Sunset", palette: currentTimeOfDay == .sunset ? .leafGreen : .softCoral) {
                    onForceTimeOfDay(.sunset)
                }
                CozyGlossyActionButton(title: "Night", palette: currentTimeOfDay == .night ? .leafGreen : .skyBlue) {
                    onForceTimeOfDay(.night)
                }
            }

            Divider()

            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "Test Transitions", palette: .leafGreen) {
                    onTestWeatherTransitions()
                    onClose()
                }
                CozyGlossyActionButton(title: "Test Auto Cycle", palette: .skyBlue) {
                    onTestAutoWeatherCycle()
                }
                CozyGlossyActionButton(title: "Reset Default", palette: .softCoral) {
                    onResetWeather()
                }
            }
        }
    }

    private var gameplaySection: some View {
        testerCard(title: "Gameplay & Companion AI Testing") {
            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "Spawn Animals", palette: .leafGreen) { onSpawnAllAnimals() }
                CozyGlossyActionButton(title: "Spawn Pets", palette: .honeyAmber) { onUnlockAllPets() }
                CozyGlossyActionButton(title: "Test Pet AI", palette: .skyBlue) {
                    onTestCompanionAI()
                    onClose()
                }
            }

            Text("Force Crop Growth Stage")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(secondaryText)

            HStack(spacing: 6) {
                CozyGlossyActionButton(title: "Seed", palette: .skyBlue) { onForceCropStage(.seed) }
                CozyGlossyActionButton(title: "Growing", palette: .leafGreen) { onForceCropStage(.growingMid) }
                CozyGlossyActionButton(title: "Ready", palette: .honeyAmber) { onForceCropStage(.readyToHarvest) }
                CozyGlossyActionButton(title: "Empty", palette: .softCoral) { onForceCropStage(.empty) }
            }

            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "Complete Quest", palette: .leafGreen) { onCompleteQuest() }
                CozyGlossyActionButton(title: "Reset Dailies", palette: .honeyAmber) { onResetDailyMissions() }
                CozyGlossyActionButton(title: "Trigger Rewards", palette: .skyBlue) { onTriggerRewards() }
            }
        }
    }

    private var dataSection: some View {
        testerCard(title: "Data Management & Debug Report") {
            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "Save Current Test State", palette: .leafGreen) {
                    onSaveTestState()
                }
                CozyGlossyActionButton(title: "Load Test State", palette: .skyBlue, enabled: hasSavedTestState) {
                    onLoadTestState()
                }
            }

            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "Reset Test Data", palette: .softCoral) {
                    showResetConfirm = true
                }
                CozyGlossyActionButton(title: "Restore Default Game State", palette: .softCoral) {
                    showRestoreDefaultConfirm = true
                }
            }

            Text(debugReport)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(primaryText)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CozyTheme.settingsFieldBg)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(CozyTheme.cardBorder, lineWidth: 1.2))
        }
    }

    private func testerCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 14, weight: .black, design: .rounded))
                .foregroundStyle(primaryText)
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CozyTheme.settingsCard)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(CozyTheme.cardBorder, lineWidth: 1.6))
    }

    private func overlayToggle(_ title: String, keyPath: WritableKeyPath<SceneDebugOverlayOptions, Bool>) -> some View {
        Toggle(isOn: Binding(
            get: { debugOptions[keyPath: keyPath] },
            set: { newVal in
                var copy = debugOptions
                copy[keyPath: keyPath] = newVal
                onUpdateDebugOptions(copy)
            }
        )) {
            Text(title)
                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                .foregroundStyle(primaryText)
        }
        .tint(CozyTheme.accentGreen)
    }
}
#endif

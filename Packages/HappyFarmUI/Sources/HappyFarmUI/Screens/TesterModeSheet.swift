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
    public let debugOptions: SceneDebugOverlayOptions
    public let debugReport: String

    public let onToggleSandbox: (Bool) -> Void
    public let onAddLevels: (Int) -> Void
    public let onSetLevel: (Int) -> Void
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
    public let onSpawnAllAnimals: () -> Void
    public let onUnlockAllPets: () -> Void
    public let onForceCropStage: (TesterCropForceStage) -> Void
    public let onCompleteQuest: () -> Void
    public let onResetDailyMissions: () -> Void
    public let onTestCompanionAI: () -> Void
    public let onResetTestData: () -> Void
    public let onClose: () -> Void

    @State private var selectedTab: Int = 0
    @State private var customLevelDraft: Double = 10
    @State private var showResetConfirm = false

    public init(
        state: FarmState,
        catalog: GameCatalog,
        isSandboxActive: Bool,
        timeScale: Double,
        isTimePaused: Bool,
        debugOptions: SceneDebugOverlayOptions,
        debugReport: String,
        onToggleSandbox: @escaping (Bool) -> Void,
        onAddLevels: @escaping (Int) -> Void,
        onSetLevel: @escaping (Int) -> Void,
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
        onSpawnAllAnimals: @escaping () -> Void,
        onUnlockAllPets: @escaping () -> Void,
        onForceCropStage: @escaping (TesterCropForceStage) -> Void,
        onCompleteQuest: @escaping () -> Void,
        onResetDailyMissions: @escaping () -> Void,
        onTestCompanionAI: @escaping () -> Void,
        onResetTestData: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.state = state
        self.catalog = catalog
        self.isSandboxActive = isSandboxActive
        self.timeScale = timeScale
        self.isTimePaused = isTimePaused
        self.debugOptions = debugOptions
        self.debugReport = debugReport
        self.onToggleSandbox = onToggleSandbox
        self.onAddLevels = onAddLevels
        self.onSetLevel = onSetLevel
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
        self.onSpawnAllAnimals = onSpawnAllAnimals
        self.onUnlockAllPets = onUnlockAllPets
        self.onForceCropStage = onForceCropStage
        self.onCompleteQuest = onCompleteQuest
        self.onResetDailyMissions = onResetDailyMissions
        self.onTestCompanionAI = onTestCompanionAI
        self.onResetTestData = onResetTestData
        self.onClose = onClose
        self._customLevelDraft = State(initialValue: Double(state.player.level))
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                sandboxBanner

                Picker("Section", selection: $selectedTab) {
                    Text("Level").tag(0)
                    Text("Econ").tag(1)
                    Text("Time").tag(2)
                    Text("World").tag(3)
                    Text("Play").tag(4)
                    Text("Debug").tag(5)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        switch selectedTab {
                        case 0: levelSection
                        case 1: economySection
                        case 2: timeSection
                        case 3: worldSection
                        case 4: gameplaySection
                        default: debugSection
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 20)
                }
            }
            .background(Color(hex: "#FBF1D9").ignoresSafeArea())
            .navigationTitle("Tester Mode (DEBUG)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { onClose() }
                }
            }
            .alert("Reset Tester Sandbox?", isPresented: $showResetConfirm) {
                Button("Cancel", role: .cancel) {}
                Button("Reset", role: .destructive) { onResetTestData() }
            } message: {
                Text("Resets the isolated test state back to Level 1 defaults. Real player save data is never affected.")
            }
        }
    }

    private var sandboxBanner: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(isSandboxActive ? "ISOLATED TEST SANDBOX ACTIVE" : "PRODUCTION SAVE PROTECTED")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(isSandboxActive ? Color(hex: "#2E8A38") : Color(hex: "#B54A28"))
                Text(isSandboxActive ? "Changes stay in memory; real SwiftData save is untouched." : "Enable Sandbox before running cheats to protect real save.")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.75))
            }
            Spacer()
            Toggle("", isOn: Binding(get: { isSandboxActive }, set: { onToggleSandbox($0) }))
                .labelsHidden()
        }
        .padding(10)
        .background(Color(hex: "#FFFBF0"))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.5))
        .padding(.horizontal)
    }

    private var levelSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Current Level: \(state.player.level) / \(catalog.maxLevel)  (XP: \(state.player.xp))")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "+1 Lv", palette: .leafGreen) { onAddLevels(1) }
                CozyGlossyActionButton(title: "+5 Lv", palette: .leafGreen) { onAddLevels(5) }
                CozyGlossyActionButton(title: "+10 Lv", palette: .leafGreen) { onAddLevels(10) }
            }
            HStack {
                Text("Custom: Lv \(Int(customLevelDraft))")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                Slider(value: $customLevelDraft, in: 1...Double(catalog.maxLevel), step: 1)
                CozyGlossyActionButton(title: "Set", palette: .skyBlue) { onSetLevel(Int(customLevelDraft)) }
            }
            CozyGlossyActionButton(title: "Unlock ALL Levels, Crops, Buildings, Land & Pets", palette: .honeyAmber) {
                onUnlockAllContent()
            }
        }
    }

    private var economySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Coins: \(state.player.coins) • Gems: \(state.player.gems)")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "+1k Xu", palette: .honeyAmber) { onAddCoins(1_000) }
                CozyGlossyActionButton(title: "+10k Xu", palette: .honeyAmber) { onAddCoins(10_000) }
                CozyGlossyActionButton(title: "+100k Xu", palette: .honeyAmber) { onAddCoins(100_000) }
            }
            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "+100 Gems", palette: .skyBlue) { onAddGems(100) }
                CozyGlossyActionButton(title: "+1,000 Gems", palette: .skyBlue) { onAddGems(1_000) }
            }
            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "+All Seeds", palette: .leafGreen) { onAddAllSeeds() }
                CozyGlossyActionButton(title: "+Materials", palette: .leafGreen) { onAddAllMaterials() }
                CozyGlossyActionButton(title: "+Products", palette: .leafGreen) { onAddAllProducts() }
            }
            CozyGlossyActionButton(title: "Fill Full Inventory & Decorations", palette: .honeyAmber) { onFillInventory() }
        }
    }

    private var timeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Clock Speed: \(isTimePaused ? "PAUSED" : "\(Int(timeScale))x")")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
            HStack(spacing: 6) {
                ForEach([1.0, 2.0, 5.0, 10.0, 50.0], id: \.self) { mult in
                    CozyGlossyActionButton(
                        title: "\(Int(mult))x",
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
                CozyGlossyActionButton(title: "Instant Crops", palette: .leafGreen) { onInstantCrops() }
                CozyGlossyActionButton(title: "Instant Craft", palette: .honeyAmber) { onInstantProduction() }
                CozyGlossyActionButton(title: "Complete All Timers", palette: .skyBlue) { onCompleteAllTimers() }
            }
        }
    }

    private var worldSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "Unlock All Land", palette: .leafGreen) { onUnlockAllLand() }
                CozyGlossyActionButton(title: "Clear Obstacles", palette: .honeyAmber) { onClearObstacles() }
                CozyGlossyActionButton(title: "Fill Plots", palette: .skyBlue) { onFillTerrain() }
            }
            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "Open Build Mode", palette: .leafGreen) {
                    onEnableBuildMode()
                    onClose()
                }
                CozyGlossyActionButton(title: "Reset Land", palette: .softCoral) { onResetLand() }
            }
            Divider()
            Text("Visual Debug Overlays")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
            overlayToggle("Show Isometric Grid Overlay", keyPath: \.showGridOverlay)
            overlayToggle("Show Collision Boxes", keyPath: \.showCollisionBoxes)
            overlayToggle("Show Occupancy Map", keyPath: \.showOccupancyMap)
            overlayToggle("Show A* Navigation Paths", keyPath: \.showNavigationPaths)
            overlayToggle("Show Entity Coordinates", keyPath: \.showEntityPositions)
        }
    }

    private var gameplaySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "Spawn All Animals", palette: .leafGreen) { onSpawnAllAnimals() }
                CozyGlossyActionButton(title: "Unlock All Pets", palette: .honeyAmber) { onUnlockAllPets() }
                CozyGlossyActionButton(title: "Test Pet AI", palette: .skyBlue) {
                    onTestCompanionAI()
                    onClose()
                }
            }
            Text("Force Crop Growth Stage")
                .font(.system(size: 12, weight: .bold, design: .rounded))
            HStack(spacing: 6) {
                CozyGlossyActionButton(title: "Seed", palette: .skyBlue) { onForceCropStage(.seed) }
                CozyGlossyActionButton(title: "Mid", palette: .leafGreen) { onForceCropStage(.growingMid) }
                CozyGlossyActionButton(title: "Ready", palette: .honeyAmber) { onForceCropStage(.readyToHarvest) }
                CozyGlossyActionButton(title: "Empty", palette: .softCoral) { onForceCropStage(.empty) }
            }
            HStack(spacing: 8) {
                CozyGlossyActionButton(title: "Complete Quest", palette: .leafGreen) { onCompleteQuest() }
                CozyGlossyActionButton(title: "Reset Dailies", palette: .honeyAmber) { onResetDailyMissions() }
            }
        }
    }

    private var debugSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(debugReport)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(hex: "#FFFBF0"))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            CozyGlossyActionButton(title: "Reset Isolated Test State", palette: .softCoral) {
                showResetConfirm = true
            }
        }
    }

    private func overlayToggle(_ title: String, keyPath: WritableKeyPath<SceneDebugOverlayOptions, Bool>) -> some View {
        Toggle(title, isOn: Binding(
            get: { debugOptions[keyPath: keyPath] },
            set: { newVal in
                var copy = debugOptions
                copy[keyPath: keyPath] = newVal
                onUpdateDebugOptions(copy)
            }
        ))
        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
    }
}
#endif

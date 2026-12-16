import HappyFarmCore
import HappyFarmSpriteKit
import SwiftUI

public struct SettingsSheet: View {
    public let state: FarmState
    public let catalog: GameCatalog
    @Bindable public var preferences: FarmPreferences
    public let onRenameFarm: (String) -> Void
    public let onSetLanguage: (AppLanguage) -> Void
    public let onSaveNow: () -> Void
    public let onRestorePurchases: () -> Void
    public let onResetFarm: () -> Void
    public let onClose: () -> Void
    public let currentTimeOfDay: FarmTimeOfDay
    public let currentWeather: FarmWeather
    public let isAutoAtmosphere: Bool
    public let onSetAtmosphere: ((FarmTimeOfDay, FarmWeather, Bool) -> Void)?

    @State private var draftFarmName: String
    @State private var selectedTimeOfDay: FarmTimeOfDay
    @State private var selectedWeather: FarmWeather
    @State private var autoAtmosphere: Bool
    @State private var showResetConfirmation = false

    public init(
        state: FarmState,
        catalog: GameCatalog,
        preferences: FarmPreferences,
        onRenameFarm: @escaping (String) -> Void,
        onSetLanguage: @escaping (AppLanguage) -> Void,
        onSaveNow: @escaping () -> Void,
        onRestorePurchases: @escaping () -> Void = {},
        onResetFarm: @escaping () -> Void,
        onClose: @escaping () -> Void,
        currentTimeOfDay: FarmTimeOfDay = .afternoon,
        currentWeather: FarmWeather = .sunny,
        isAutoAtmosphere: Bool = true,
        onSetAtmosphere: ((FarmTimeOfDay, FarmWeather, Bool) -> Void)? = nil
    ) {
        self.state = state
        self.catalog = catalog
        self.preferences = preferences
        self.onRenameFarm = onRenameFarm
        self.onSetLanguage = onSetLanguage
        self.onSaveNow = onSaveNow
        self.onRestorePurchases = onRestorePurchases
        self.onResetFarm = onResetFarm
        self.onClose = onClose
        self.currentTimeOfDay = currentTimeOfDay
        self.currentWeather = currentWeather
        self.isAutoAtmosphere = isAutoAtmosphere
        self.onSetAtmosphere = onSetAtmosphere
        self._draftFarmName = State(initialValue: state.player.farmName)
        self._selectedTimeOfDay = State(initialValue: currentTimeOfDay)
        self._selectedWeather = State(initialValue: currentWeather)
        self._autoAtmosphere = State(initialValue: isAutoAtmosphere)
    }

    private var language: AppLanguage { state.player.language }

    private var formattedLastSaved: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .medium
        return formatter.string(from: state.timestamps.lastSavedAt)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    farmProfileCard
                    languageCard
                    if onSetAtmosphere != nil {
                        atmosphereCard
                    }
                    audioAndHapticsCard
                    saveAndDangerCard
                }
                .padding()
            }
            .background(Color(hex: "#FBF1D9").ignoresSafeArea())
            .navigationTitle(language == .vi ? "Cài Đặt Trang Trại" : "Farm Settings")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language == .vi ? "Đóng" : "Close") { onClose() }
                        .foregroundStyle(CozyTheme.espressoOutline)
                }
            }
            .alert(
                language == .vi ? "Đặt lại toàn bộ trang trại?" : "Reset Entire Farm?",
                isPresented: $showResetConfirmation
            ) {
                Button(language == .vi ? "Hủy" : "Cancel", role: .cancel) {}
                Button(language == .vi ? "Xóa & Chơi Lại" : "Erase & Start Fresh", role: .destructive) {
                    onResetFarm()
                    onClose()
                }
            } message: {
                Text(
                    language == .vi
                        ? "Mọi cây trồng, vật nuôi, công trình và xu hiện tại sẽ được đặt lại về Cấp 1. Hành động này không thể hoàn tác."
                        : "All crops, animals, buildings, and coins will be reset back to Level 1. This cannot be undone."
                )
            }
        }
    }

    private var farmProfileCard: some View {
        let charm = WorldLayoutQueries.totalCharmScore(in: state, catalog: catalog)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                FarmArtImage(name: "landmark_farmhouse", size: 54)
                VStack(alignment: .leading, spacing: 3) {
                    Text(state.player.farmName)
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline)
                    Text(
                        language == .vi
                            ? "Cấp \(state.player.level) • \(charm) Điểm Ấm Cúng • \(state.orders.totalDeliveredCount) Đơn đã giao"
                            : "Level \(state.player.level) • \(charm) Charm • \(state.orders.totalDeliveredCount) Orders Delivered"
                    )
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.72))
                }
                Spacer()
            }

            HStack(spacing: 8) {
                TextField(
                    language == .vi ? "Tên nông trại của bạn" : "Your Farm Name",
                    text: $draftFarmName
                )
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(Color(hex: "#F6E9CB"))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.4))

                let trimmed = draftFarmName.trimmingCharacters(in: .whitespacesAndNewlines)
                CozyGlossyActionButton(
                    title: language == .vi ? "Đổi tên" : "Rename",
                    palette: .leafGreen,
                    enabled: !trimmed.isEmpty && trimmed != state.player.farmName
                ) {
                    onRenameFarm(trimmed)
                }
            }
        }
        .padding(14)
        .background(Color(hex: "#FFFBF0"))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.8))
    }

    private var languageCard: some View {
        let binding = Binding<AppLanguage>(
            get: { state.player.language },
            set: { onSetLanguage($0) }
        )

        return VStack(alignment: .leading, spacing: 8) {
            Text(language == .vi ? "Ngôn Ngữ / Language" : "Language / Ngôn Ngữ")
                .font(.system(size: 14, weight: .heavy, design: .rounded))
                .foregroundStyle(CozyTheme.espressoOutline)

            Picker("Language", selection: binding) {
                Text("Tiếng Việt").tag(AppLanguage.vi)
                Text("English").tag(AppLanguage.en)
            }
            .pickerStyle(.segmented)
        }
        .padding(14)
        .background(Color(hex: "#FFFBF0"))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.8))
    }

    private var atmosphereCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                FarmArtImage(name: selectedTimeOfDay.iconSpriteName, size: 26)
                Text(language == .vi ? "Bầu Không Khí & Thời Tiết" : "Atmosphere & Weather")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline)
                Spacer()
            }

            Toggle(
                language == .vi ? "Hiệu ứng môi trường (Thời tiết, Bướm, Mây)" : "Environment Effects (Weather, Wildlife, Clouds)",
                isOn: $preferences.environmentEffectsEnabled
            )
            .font(.system(size: 13, weight: .bold, design: .rounded))
            .tint(Color(hex: "#73B834"))

            Toggle(
                language == .vi ? "Tự động theo giờ thực tế" : "Auto-sync real clock",
                isOn: Binding(
                    get: { autoAtmosphere },
                    set: { newAuto in
                        autoAtmosphere = newAuto
                        let time = newAuto ? FarmTimeOfDay.from(date: Date()) : selectedTimeOfDay
                        selectedTimeOfDay = time
                        onSetAtmosphere?(time, selectedWeather, newAuto)
                        CozyAudioService.shared.play(.atmosphereShift)
                    }
                )
            )
            .font(.system(size: 13, weight: .bold, design: .rounded))
            .tint(Color(hex: "#73B834"))

            Picker(
                language == .vi ? "Ánh sáng" : "Lighting",
                selection: Binding(
                    get: { selectedTimeOfDay },
                    set: { nextTime in
                        autoAtmosphere = false
                        selectedTimeOfDay = nextTime
                        onSetAtmosphere?(nextTime, selectedWeather, false)
                        CozyAudioService.shared.play(.atmosphereShift)
                    }
                )
            ) {
                ForEach(FarmTimeOfDay.allCases, id: \.self) { tod in
                    Text(tod.localizedTitle(language: language)).tag(tod)
                }
            }
            .pickerStyle(.segmented)

            Picker(
                language == .vi ? "Thời tiết" : "Weather",
                selection: Binding(
                    get: { selectedWeather },
                    set: { nextWeather in
                        selectedWeather = nextWeather
                        onSetAtmosphere?(selectedTimeOfDay, nextWeather, autoAtmosphere)
                        CozyAudioService.shared.play(.atmosphereShift)
                    }
                )
            ) {
                ForEach(FarmWeather.allCases, id: \.self) { w in
                    Text(w.localizedTitle(language: language)).tag(w)
                }
            }
            .pickerStyle(.segmented)
        }
        .padding(14)
        .background(Color(hex: "#FFFBF0"))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.8))
    }

    private var audioAndHapticsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(language == .vi ? "Âm Thanh & Rung Phản Hồi" : "Audio & Haptics")
                .font(.system(size: 14, weight: .heavy, design: .rounded))
                .foregroundStyle(CozyTheme.espressoOutline)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(language == .vi ? "Nhạc nền đồng quê (BGM)" : "Pastoral Music (BGM)")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline)
                    Spacer()
                    Text("\(Int((preferences.bgmVolume * 100).rounded()))%")
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(CozyTheme.honeyAmber)
                }
                Slider(value: $preferences.bgmVolume, in: 0...1, step: 0.05)
                    .tint(CozyTheme.honeyAmber)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(language == .vi ? "Hiệu ứng âm thanh (SFX)" : "Sound Effects (SFX)")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline)
                    Spacer()
                    Text("\(Int((preferences.sfxVolume * 100).rounded()))%")
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(CozyTheme.leafGreen)
                }
                HStack(spacing: 10) {
                    Slider(value: $preferences.sfxVolume, in: 0...1, step: 0.05)
                        .tint(CozyTheme.leafGreen)
                    CozyGlossyActionButton(title: language == .vi ? "Thử" : "Test", palette: .skyBlue) {
                        CozyAudioService.shared.play(.harvest)
                    }
                }
            }

            Toggle(isOn: $preferences.hapticsEnabled) {
                Text(language == .vi ? "Rung phản hồi khi chạm (Haptics)" : "Tactile Haptics")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline)
            }
            .tint(CozyTheme.leafGreen)

            Toggle(isOn: $preferences.notificationsEnabled) {
                Text(language == .vi ? "Nhắc khi cây chín & xưởng xong" : "Harvest & Craft Notifications")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline)
            }
            .tint(CozyTheme.leafGreen)
        }
        .padding(14)
        .background(Color(hex: "#FFFBF0"))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.8))
    }

    private var saveAndDangerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(language == .vi ? "Lưu Tiến Trình Tự Động" : "Auto-Save Status")
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline)
                    Text(
                        language == .vi
                            ? "Lần lưu gần nhất: \(formattedLastSaved)"
                            : "Last saved at: \(formattedLastSaved)"
                    )
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.7))
                }
                Spacer()
                CozyGlossyActionButton(title: language == .vi ? "Lưu ngay" : "Save Now", palette: .honeyAmber) {
                    CozyHaptics.success()
                    onSaveNow()
                }
            }

            Divider()

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(language == .vi ? "Giao Dịch App Store" : "App Store Purchases")
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline)
                    Text(language == .vi ? "Khôi phục gói khởi đầu hoặc trang trí đã mua" : "Restore owned starter pack or decor bundles")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline.opacity(0.68))
                }
                Spacer()
                CozyGlossyActionButton(title: language == .vi ? "Khôi phục" : "Restore", palette: .skyBlue) {
                    onRestorePurchases()
                }
            }

            Divider()

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(language == .vi ? "Khởi tạo lại nông trại" : "Reset Farm Progress")
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundStyle(CozyTheme.softCoral)
                    Text(language == .vi ? "Xóa dữ liệu lưu cục bộ để chơi lại từ đầu" : "Clear local save and begin a new village")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline.opacity(0.68))
                }
                Spacer()
                CozyGlossyActionButton(title: language == .vi ? "Đặt lại" : "Reset", palette: .softCoral) {
                    showResetConfirmation = true
                }
            }
        }
        .padding(14)
        .background(Color(hex: "#FFFBF0"))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color(hex: "#D4B180"), lineWidth: 1.8))
    }
}

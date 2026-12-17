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
    public let onApplyEnvironment: ((FarmTimeOfDay, FarmWeather, FarmWeatherIntensity, Bool, Bool, Bool) -> Void)?
    public let onRestorePreviousWeather: (() -> Void)?
    public let onOpenTesterMode: (() -> Void)?

    public enum SettingsSection: Int, CaseIterable, Identifiable {
        case general = 0
        case graphics = 1
        case sound = 2
        case weather = 3
        case gameplay = 4
        case language = 5
        #if DEBUG
        case developer = 6
        #endif

        public var id: Int { rawValue }

        public func title(language: AppLanguage) -> String {
            switch (self, language) {
            case (.general, .vi): return "Chung"
            case (.general, .en): return "General"
            case (.graphics, .vi): return "Đồ họa"
            case (.graphics, .en): return "Graphics"
            case (.sound, .vi): return "Âm thanh"
            case (.sound, .en): return "Sound"
            case (.weather, .vi): return "Thời tiết"
            case (.weather, .en): return "Weather"
            case (.gameplay, .vi): return "Lối chơi"
            case (.gameplay, .en): return "Gameplay"
            case (.language, .vi): return "Ngôn ngữ"
            case (.language, .en): return "Language"
            #if DEBUG
            case (.developer, .vi): return "Test Mode"
            case (.developer, .en): return "Developer"
            #endif
            }
        }
    }

    @State private var activeSection: SettingsSection = .general
    @State private var draftFarmName: String
    @State private var draftTimeOfDay: FarmTimeOfDay
    @State private var draftWeather: FarmWeather
    @State private var draftIntensity: FarmWeatherIntensity
    @State private var draftAutoDayNight: Bool
    @State private var draftAutoWeather: Bool
    @State private var draftWeatherFX: Bool
    @State private var previousAppliedWeather: FarmWeather
    @State private var weatherAppliedNotice: Bool = false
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
        onSetAtmosphere: ((FarmTimeOfDay, FarmWeather, Bool) -> Void)? = nil,
        onApplyEnvironment: ((FarmTimeOfDay, FarmWeather, FarmWeatherIntensity, Bool, Bool, Bool) -> Void)? = nil,
        onRestorePreviousWeather: (() -> Void)? = nil,
        onOpenTesterMode: (() -> Void)? = nil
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
        self.onApplyEnvironment = onApplyEnvironment
        self.onRestorePreviousWeather = onRestorePreviousWeather
        self.onOpenTesterMode = onOpenTesterMode
        self._draftFarmName = State(initialValue: state.player.farmName)
        self._draftTimeOfDay = State(initialValue: currentTimeOfDay)
        self._draftWeather = State(initialValue: currentWeather)
        self._draftIntensity = State(initialValue: preferences.weatherIntensity)
        self._draftAutoDayNight = State(initialValue: preferences.autoDayNightEnabled)
        self._draftAutoWeather = State(initialValue: preferences.autoWeatherEnabled)
        self._draftWeatherFX = State(initialValue: preferences.weatherEffectsEnabled)
        self._previousAppliedWeather = State(initialValue: preferences.previousWeather)
    }

    private var language: AppLanguage { state.player.language }
    private var primaryText: Color { CozyTheme.primaryText }
    private var secondaryText: Color { CozyTheme.secondaryText }

    private var formattedLastSaved: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .medium
        return formatter.string(from: state.timestamps.lastSavedAt)
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                sectionTabBar
                    .padding(.vertical, 8)
                    .background(CozyTheme.settingsFieldBg.opacity(0.65))
                    .overlay(
                        Rectangle()
                            .fill(CozyTheme.cardBorder.opacity(0.6))
                            .frame(height: 1),
                        alignment: .bottom
                    )

                ScrollView {
                    VStack(spacing: 14) {
                        switch activeSection {
                        case .general:
                            generalSection
                        case .graphics:
                            graphicsSection
                        case .sound:
                            soundSection
                        case .weather:
                            weatherAndAtmosphereSection
                        case .gameplay:
                            gameplaySection
                        case .language:
                            languageSection
                        #if DEBUG
                        case .developer:
                            developerSection
                        #endif
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                }
            }
            .background(CozyTheme.settingsBackground.ignoresSafeArea())
            .navigationTitle(language == .vi ? "Cài Đặt Trang Trại" : "Farm Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        CozyHaptics.lightTap()
                        onClose()
                    } label: {
                        Text(language == .vi ? "Đóng" : "Close")
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .foregroundStyle(primaryText)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(CozyTheme.settingsCard)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(CozyTheme.cardBorder, lineWidth: 1.2))
                    }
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
        .preferredColorScheme(.light)
        .tint(CozyTheme.accentGreen)
    }

    // MARK: - Section Navigation Strip (Compact & Landscape-friendly)

    private var sectionTabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SettingsSection.allCases) { section in
                    let isSelected = (activeSection == section)
                    Button {
                        CozyHaptics.lightTap()
                        activeSection = section
                    } label: {
                        Text(section.title(language: language))
                            .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                            .foregroundStyle(isSelected ? .white : primaryText)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8)
                            .background(isSelected ? CozyTheme.accentGreen : CozyTheme.settingsCard)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule().stroke(
                                    isSelected ? CozyTheme.espressoOutline : CozyTheme.cardBorder,
                                    lineWidth: 1.5
                                )
                            )
                    }
                    .buttonStyle(CozyPressButtonStyle())
                }
            }
            .padding(.horizontal, 16)
        }
    }

    // MARK: - 1. General Section

    private var generalSection: some View {
        let charm = WorldLayoutQueries.totalCharmScore(in: state, catalog: catalog)
        return VStack(spacing: 14) {
            settingsCard(title: language == .vi ? "Hồ Sơ Nông Trại" : "Farm Profile") {
                HStack(spacing: 12) {
                    FarmArtImage(name: "landmark_farmhouse", size: 54)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(state.player.farmName)
                            .font(.system(size: 16, weight: .black, design: .rounded))
                            .foregroundStyle(primaryText)
                        Text(
                            language == .vi
                                ? "Cấp \(state.player.level) • \(charm) Điểm Ấm Cúng • \(state.orders.totalDeliveredCount) Đơn đã giao"
                                : "Level \(state.player.level) • \(charm) Charm • \(state.orders.totalDeliveredCount) Orders"
                        )
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(secondaryText)
                    }
                    Spacer()
                }

                HStack(spacing: 8) {
                    TextField(
                        "",
                        text: $draftFarmName,
                        prompt: Text(language == .vi ? "Tên nông trại của bạn" : "Your Farm Name")
                            .foregroundStyle(secondaryText.opacity(0.75))
                    )
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(primaryText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(CozyTheme.settingsFieldBg)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(CozyTheme.cardBorder, lineWidth: 1.4)
                    )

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

            settingsCard(title: language == .vi ? "Lưu Trữ & Dữ Liệu" : "Save & Data") {
                settingsActionRow(
                    title: language == .vi ? "Lưu Tiến Trình Tự Động" : "Auto-Save Status",
                    subtitle: language == .vi ? "Lần lưu gần nhất: \(formattedLastSaved)" : "Last saved at: \(formattedLastSaved)",
                    buttonTitle: language == .vi ? "Lưu ngay" : "Save Now",
                    palette: .honeyAmber
                ) {
                    CozyHaptics.success()
                    onSaveNow()
                }

                Divider().overlay(CozyTheme.cardBorder.opacity(0.6))

                settingsActionRow(
                    title: language == .vi ? "Giao Dịch App Store" : "App Store Purchases",
                    subtitle: language == .vi ? "Khôi phục gói khởi đầu hoặc trang trí đã mua" : "Restore owned starter pack or decor bundles",
                    buttonTitle: language == .vi ? "Khôi phục" : "Restore",
                    palette: .skyBlue
                ) {
                    onRestorePurchases()
                }

                Divider().overlay(CozyTheme.cardBorder.opacity(0.6))

                settingsActionRow(
                    title: language == .vi ? "Khởi tạo lại nông trại" : "Reset Farm Progress",
                    subtitle: language == .vi ? "Xóa dữ liệu lưu cục bộ để chơi lại từ đầu" : "Clear local save and begin a new village",
                    titleColor: Color(hex: "#C0392B"),
                    buttonTitle: language == .vi ? "Đặt lại" : "Reset",
                    palette: .softCoral
                ) {
                    showResetConfirmation = true
                }
            }
        }
    }

    // MARK: - 2. Graphics Section

    private var graphicsSection: some View {
        settingsCard(title: language == .vi ? "Đồ Họa & Hiệu Ứng" : "Graphics & Visual Effects") {
            settingsToggleRow(
                title: language == .vi ? "Hiệu ứng môi trường" : "Environment Effects",
                subtitle: language == .vi ? "Bướm, chim hót, đom đóm, mây trôi & ánh sáng ngày/đêm" : "Butterflies, birds, fireflies, clouds & day/night lighting",
                isOn: $preferences.environmentEffectsEnabled
            )

            Divider().overlay(CozyTheme.cardBorder.opacity(0.6))

            settingsToggleRow(
                title: language == .vi ? "Hiệu ứng thời tiết" : "Weather Effects",
                subtitle: language == .vi ? "Hạt mưa, tuyết rơi, sương mù, mây giông & tia chớp" : "Rain particles, snowfall, fog overlay, storm clouds & lightning",
                isOn: Binding(
                    get: { draftWeatherFX },
                    set: { next in
                        draftWeatherFX = next
                        preferences.weatherEffectsEnabled = next
                        pushEnvironmentPreview(commitToPreferences: true)
                    }
                )
            )

            Divider().overlay(CozyTheme.cardBorder.opacity(0.6))

            intensityPickerRow
        }
    }

    // MARK: - 3. Sound Section

    private var soundSection: some View {
        settingsCard(title: language == .vi ? "Âm Thanh & Rung Phản Hồi" : "Sound & Haptics") {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(language == .vi ? "Nhạc nền đồng quê (BGM)" : "Pastoral Music (BGM)")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(primaryText)
                    Spacer()
                    Text("\(Int((preferences.bgmVolume * 100).rounded()))%")
                        .font(.system(size: 12.5, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Color(hex: "#B86B00"))
                }
                Slider(value: $preferences.bgmVolume, in: 0...1, step: 0.05)
                    .tint(CozyTheme.accentGreen)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(language == .vi ? "Hiệu ứng âm thanh (SFX)" : "Sound Effects (SFX)")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(primaryText)
                    Spacer()
                    Text("\(Int((preferences.sfxVolume * 100).rounded()))%")
                        .font(.system(size: 12.5, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(CozyTheme.accentGreen)
                }
                HStack(spacing: 10) {
                    Slider(value: $preferences.sfxVolume, in: 0...1, step: 0.05)
                        .tint(CozyTheme.accentGreen)
                    CozyGlossyActionButton(title: language == .vi ? "Thử" : "Test", palette: .skyBlue) {
                        CozyAudioService.shared.play(.harvest)
                    }
                }
            }

            Divider().overlay(CozyTheme.cardBorder.opacity(0.6))

            settingsToggleRow(
                title: language == .vi ? "Âm thanh môi trường (Ambient)" : "Ambient Sound",
                subtitle: language == .vi ? "Bật/tắt toàn bộ âm thanh thiên nhiên & thời tiết" : "Master toggle for rain, wind & nature ambience",
                isOn: $preferences.ambientSoundEnabled
            )

            settingsToggleRow(
                title: language == .vi ? "Tiếng mưa & sấm (Rain Sound)" : "Rain & Thunder Sound",
                subtitle: language == .vi ? "Phát tiếng mưa rơi & sấm rền khi trời mưa/bão" : "Plays rain loop & thunderclaps during rain and storms",
                isOn: $preferences.rainSoundEnabled,
                isDisabled: !preferences.ambientSoundEnabled
            )

            settingsToggleRow(
                title: language == .vi ? "Tiếng gió (Wind Sound)" : "Wind Sound",
                subtitle: language == .vi ? "Phát tiếng gió thổi khi nhiều mây, sương, tuyết & bão" : "Plays gentle or strong breeze during cloudy, fog, snow & storm",
                isOn: $preferences.windSoundEnabled,
                isDisabled: !preferences.ambientSoundEnabled
            )

            Divider().overlay(CozyTheme.cardBorder.opacity(0.6))

            settingsToggleRow(
                title: language == .vi ? "Rung phản hồi khi chạm (Haptics)" : "Tactile Haptics",
                subtitle: language == .vi ? "Rung nhẹ khi thu hoạch, gieo hạt và mở khóa" : "Subtle tactile response when planting, harvesting & unlocking",
                isOn: $preferences.hapticsEnabled
            )
        }
    }

    // MARK: - 4. Weather & Atmosphere Section

    private var weatherAndAtmosphereSection: some View {
        VStack(spacing: 14) {
            // Current Weather & Time Live Status Banner
            HStack(spacing: 12) {
                FarmArtImage(name: draftTimeOfDay.iconSpriteName, size: 38)
                VStack(alignment: .leading, spacing: 3) {
                    Text(
                        language == .vi
                            ? "Hiện tại: \(draftWeather.localizedTitle(language: .vi)) • \(draftTimeOfDay.localizedTitle(language: .vi))"
                            : "Active: \(draftWeather.localizedTitle(language: .en)) • \(draftTimeOfDay.localizedTitle(language: .en))"
                    )
                    .font(.system(size: 14.5, weight: .black, design: .rounded))
                    .foregroundStyle(primaryText)
                    Text(draftWeather.localizedSummary(language: language))
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(secondaryText)
                }
                Spacer()
                if weatherAppliedNotice {
                    Text(language == .vi ? "Đã lưu!" : "Applied!")
                        .font(.system(size: 11.5, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(CozyTheme.accentGreen)
                        .clipShape(Capsule())
                }
            }
            .padding(14)
            .background(CozyTheme.selectedCardFill)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(CozyTheme.selectedCardBorder, lineWidth: 1.8))

            // Automation Toggles
            settingsCard(title: language == .vi ? "Chế Độ Tự Động" : "Environment Automation") {
                settingsToggleRow(
                    title: language == .vi ? "Thời tiết tự động" : "Automatic Weather",
                    subtitle: language == .vi
                        ? "Tắt để giữ cố định thời tiết bạn chọn thủ công"
                        : "Turn OFF to keep your manually selected weather active",
                    isOn: Binding(
                        get: { draftAutoWeather },
                        set: { newVal in
                            draftAutoWeather = newVal
                            pushEnvironmentPreview(commitToPreferences: true)
                        }
                    )
                )

                Divider().overlay(CozyTheme.cardBorder.opacity(0.6))

                settingsToggleRow(
                    title: language == .vi ? "Chu kỳ Ngày/Đêm tự động" : "Automatic Day/Night Cycle",
                    subtitle: language == .vi
                        ? "Tắt để cố định buổi trong ngày bạn chọn"
                        : "Turn OFF to keep your manually selected time of day active",
                    isOn: Binding(
                        get: { draftAutoDayNight },
                        set: { newVal in
                            draftAutoDayNight = newVal
                            if newVal {
                                draftTimeOfDay = FarmTimeOfDay.from(date: Date())
                            }
                            pushEnvironmentPreview(commitToPreferences: true)
                        }
                    )
                )
            }

            // 7 Manual Weather Cards + Apply & Previous Weather
            settingsCard(title: language == .vi ? "Chọn Thời Tiết (Xem trước trực tiếp)" : "Weather Selection (Live Preview)") {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(FarmWeather.allCases, id: \.self) { weather in
                        let isSelected = (draftWeather == weather)
                        Button {
                            CozyHaptics.lightTap()
                            if draftWeather != weather {
                                previousAppliedWeather = draftWeather
                            }
                            draftWeather = weather
                            draftAutoWeather = false
                            draftWeatherFX = true
                            preferences.environmentEffectsEnabled = true
                            weatherAppliedNotice = false
                            pushEnvironmentPreview(commitToPreferences: true)
                            if weather == .storm {
                                CozyAudioService.shared.play(.thunder)
                            } else {
                                CozyAudioService.shared.play(.atmosphereShift)
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(weatherTag(weather))
                                        .font(.system(size: 10, weight: .black, design: .rounded))
                                        .foregroundStyle(isSelected ? .white : primaryText)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(isSelected ? CozyTheme.accentGreen : CozyTheme.settingsFieldBg)
                                        .clipShape(Capsule())
                                    Spacer()
                                    if isSelected {
                                        Circle()
                                            .fill(CozyTheme.accentGreen)
                                            .frame(width: 9, height: 9)
                                    }
                                }
                                Text(weather.localizedTitle(language: language))
                                    .font(.system(size: 13, weight: .black, design: .rounded))
                                    .foregroundStyle(primaryText)
                                    .lineLimit(1)
                                Text(weather.localizedSummary(language: language))
                                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                    .foregroundStyle(secondaryText)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(isSelected ? CozyTheme.selectedCardFill : CozyTheme.settingsCard)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(isSelected ? CozyTheme.selectedCardBorder : CozyTheme.cardBorder, lineWidth: isSelected ? 2.2 : 1.3)
                            )
                        }
                        .buttonStyle(CozyPressButtonStyle())
                    }
                }

                HStack(spacing: 10) {
                    CozyGlossyActionButton(
                        title: language == .vi ? "Áp Dụng & Lưu" : "Apply Weather",
                        palette: .leafGreen
                    ) {
                        CozyHaptics.success()
                        pushEnvironmentPreview(commitToPreferences: true)
                        weatherAppliedNotice = true
                    }

                    CozyGlossyActionButton(
                        title: language == .vi
                            ? "Quay lại: \(previousAppliedWeather.localizedTitle(language: .vi))"
                            : "Previous: \(previousAppliedWeather.localizedTitle(language: .en))",
                        palette: .skyBlue,
                        enabled: previousAppliedWeather != draftWeather
                    ) {
                        CozyHaptics.lightTap()
                        let target = previousAppliedWeather
                        previousAppliedWeather = draftWeather
                        draftWeather = target
                        draftAutoWeather = false
                        if let onRestorePreviousWeather {
                            onRestorePreviousWeather()
                        }
                        pushEnvironmentPreview(commitToPreferences: true)
                        CozyAudioService.shared.play(.atmosphereShift)
                    }
                }
                .padding(.top, 4)

                Divider().overlay(CozyTheme.cardBorder.opacity(0.6))

                intensityPickerRow
            }

            // 6 Atmosphere & Time of Day Cards
            settingsCard(title: language == .vi ? "Thời Gian & Bầu Không Khí" : "Atmosphere & Time of Day") {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(FarmTimeOfDay.allCases, id: \.self) { tod in
                        let isSelected = (draftTimeOfDay == tod)
                        Button {
                            CozyHaptics.lightTap()
                            draftTimeOfDay = tod
                            draftAutoDayNight = false
                            pushEnvironmentPreview(commitToPreferences: true)
                            CozyAudioService.shared.play(.atmosphereShift)
                        } label: {
                            HStack(spacing: 8) {
                                FarmArtImage(name: tod.iconSpriteName, size: 22)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(tod.localizedTitle(language: language))
                                        .font(.system(size: 12.5, weight: .black, design: .rounded))
                                        .foregroundStyle(primaryText)
                                        .lineLimit(1)
                                    Text(timeHint(tod))
                                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                                        .foregroundStyle(secondaryText)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(isSelected ? CozyTheme.selectedCardFill : CozyTheme.settingsCard)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(isSelected ? CozyTheme.selectedCardBorder : CozyTheme.cardBorder, lineWidth: isSelected ? 2.2 : 1.3)
                            )
                        }
                        .buttonStyle(CozyPressButtonStyle())
                    }
                }
            }
        }
    }

    // MARK: - 5. Gameplay Section

    private var gameplaySection: some View {
        settingsCard(title: language == .vi ? "Tùy Chọn Lối Chơi" : "Gameplay Preferences") {
            settingsToggleRow(
                title: language == .vi ? "Nhắc khi cây chín & xưởng xong" : "Harvest & Craft Notifications",
                subtitle: language == .vi ? "Gửi thông báo cục bộ khi nông sản sẵn sàng thu hoạch" : "Local alerts when crops mature or factory queues finish",
                isOn: $preferences.notificationsEnabled
            )

            Divider().overlay(CozyTheme.cardBorder.opacity(0.6))

            settingsToggleRow(
                title: language == .vi ? "Camera tự bám theo nông dân" : "Camera Follow Farmer by Default",
                subtitle: language == .vi ? "Tự động theo dõi nhân vật khi mở trang trại" : "Automatically tracks your farmer when opening the village",
                isOn: $preferences.cameraFollowByDefault
            )

            Divider().overlay(CozyTheme.cardBorder.opacity(0.6))

            settingsToggleRow(
                title: language == .vi ? "Xác nhận thao tác quan trọng" : "Confirm Important Actions",
                subtitle: language == .vi ? "Hiển thị hộp thoại xác nhận trước khi đặt lại hoặc xóa" : "Show confirmation prompt before resets or major actions",
                isOn: $preferences.confirmExpensiveActions
            )
        }
    }

    // MARK: - 6. Language Section

    private var languageSection: some View {
        settingsCard(title: language == .vi ? "Chọn Ngôn Ngữ / Language" : "Language / Ngôn Ngữ") {
            HStack(spacing: 12) {
                languageChoiceCard(
                    lang: .vi,
                    title: "Tiếng Việt",
                    subtitle: "Giao diện, nhiệm vụ & hướng dẫn tiếng Việt"
                )
                languageChoiceCard(
                    lang: .en,
                    title: "English",
                    subtitle: "Full English UI, quests & village guide"
                )
            }
        }
    }

    private func languageChoiceCard(lang: AppLanguage, title: String, subtitle: String) -> some View {
        let isSelected = (state.player.language == lang)
        return Button {
            CozyHaptics.lightTap()
            onSetLanguage(lang)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(lang == .vi ? "VI" : "EN")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(isSelected ? .white : primaryText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(isSelected ? CozyTheme.accentGreen : CozyTheme.settingsFieldBg)
                        .clipShape(Capsule())
                    Spacer()
                    Text(isSelected ? (language == .vi ? "Đang dùng" : "Active") : "")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .foregroundStyle(CozyTheme.accentGreen)
                }
                Text(title)
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .foregroundStyle(primaryText)
                Text(subtitle)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(secondaryText)
                    .multilineTextAlignment(.leading)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? CozyTheme.selectedCardFill : CozyTheme.settingsCard)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isSelected ? CozyTheme.selectedCardBorder : CozyTheme.cardBorder, lineWidth: isSelected ? 2.2 : 1.4)
            )
        }
        .buttonStyle(CozyPressButtonStyle())
    }

    // MARK: - 7. Developer / Tester Mode Section (#if DEBUG ONLY)

    #if DEBUG
    private var developerSection: some View {
        settingsCard(title: language == .vi ? "Chế Độ Test / Nhà Phát Triển (DEBUG)" : "Developer / Tester Mode (DEBUG Build)") {
            settingsToggleRow(
                title: language == .vi ? "Bật chế độ Tester Mode" : "Enable Tester Mode",
                subtitle: language == .vi
                    ? "Hiển thị nút TEST MODE trên màn hình chính và giữ trạng thái trong phiên phát triển"
                    : "Shows the TEST MODE indicator on the main HUD and persists across dev sessions",
                isOn: $preferences.testerModeEnabled
            )

            Divider().overlay(CozyTheme.cardBorder.opacity(0.6))

            if let onOpenTesterMode {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(language == .vi ? "Bảng Điều Khiển Tester" : "Tester Control Panel")
                            .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                            .foregroundStyle(primaryText)
                        Text(
                            language == .vi
                                ? "Level, Xu/Gem, Tua nhanh thời gian, Thời tiết, Debug Overlays & Sandbox"
                                : "Level, Coins/Gems, Clock Speed, Weather Force, Debug Overlays & Sandbox"
                        )
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(secondaryText)
                    }
                    Spacer()
                    CozyGlossyActionButton(
                        title: language == .vi ? "Mở Tester Menu" : "Open Tester Menu",
                        palette: .leafGreen,
                        enabled: preferences.testerModeEnabled
                    ) {
                        onClose()
                        onOpenTesterMode()
                    }
                }
            }
        }
    }
    #endif

    // MARK: - Reusable High-Contrast Components

    private var intensityPickerRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(language == .vi ? "Cường độ thời tiết (Weather Intensity)" : "Weather Intensity")
                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                .foregroundStyle(primaryText)

            HStack(spacing: 8) {
                ForEach(FarmWeatherIntensity.allCases, id: \.self) { level in
                    let isSelected = (draftIntensity == level)
                    Button {
                        CozyHaptics.lightTap()
                        draftIntensity = level
                        preferences.weatherIntensity = level
                        pushEnvironmentPreview(commitToPreferences: true)
                    } label: {
                        Text(level.localizedTitle(language: language))
                            .font(.system(size: 12.5, weight: .black, design: .rounded))
                            .foregroundStyle(isSelected ? .white : primaryText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(isSelected ? CozyTheme.accentGreen : CozyTheme.settingsFieldBg)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(isSelected ? CozyTheme.espressoOutline : CozyTheme.cardBorder, lineWidth: 1.4)
                            )
                    }
                    .buttonStyle(CozyPressButtonStyle())
                }
            }
        }
    }

    private func settingsCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 15, weight: .black, design: .rounded))
                .foregroundStyle(primaryText)
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CozyTheme.settingsCard)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(CozyTheme.cardBorder, lineWidth: 1.8)
        )
    }

    private func settingsToggleRow(
        title: String,
        subtitle: String,
        isOn: Binding<Bool>,
        isDisabled: Bool = false
    ) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(isDisabled ? CozyTheme.disabledText : primaryText)
                Text(subtitle)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(isDisabled ? CozyTheme.disabledText.opacity(0.85) : secondaryText)
            }
        }
        .disabled(isDisabled)
        .tint(CozyTheme.accentGreen)
    }

    private func settingsActionRow(
        title: String,
        subtitle: String,
        titleColor: Color? = nil,
        buttonTitle: String,
        palette: GlossyButtonPalette,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(titleColor ?? primaryText)
                Text(subtitle)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(secondaryText)
            }
            Spacer()
            CozyGlossyActionButton(title: buttonTitle, palette: palette, action: action)
        }
    }

    private func pushEnvironmentPreview(commitToPreferences: Bool) {
        if commitToPreferences {
            if let onApplyEnvironment {
                onApplyEnvironment(
                    draftTimeOfDay,
                    draftWeather,
                    draftIntensity,
                    draftAutoDayNight,
                    draftAutoWeather,
                    draftWeatherFX
                )
                return
            }
            preferences.autoDayNightEnabled = draftAutoDayNight
            preferences.autoWeatherEnabled = draftAutoWeather
            preferences.weatherEffectsEnabled = draftWeatherFX
            preferences.weatherIntensity = draftIntensity
            preferences.manualTimeOfDay = draftTimeOfDay
            preferences.manualWeather = draftWeather
        }
        onSetAtmosphere?(draftTimeOfDay, draftWeather, draftAutoDayNight)
        preferences.syncAudioAmbience(activeWeather: draftWeather)
    }

    private func weatherTag(_ weather: FarmWeather) -> String {
        switch weather {
        case .sunny: return "SUN"
        case .cloudy: return "CLD"
        case .rainy: return "RAIN"
        case .heavyRain: return "HEAVY"
        case .storm: return "STORM"
        case .foggy: return "FOG"
        case .snowy: return "SNOW"
        }
    }

    private func timeHint(_ time: FarmTimeOfDay) -> String {
        switch time {
        case .sunrise: return "06:00"
        case .morning: return "09:00"
        case .noon: return "12:00"
        case .afternoon: return "15:00"
        case .sunset: return "18:00"
        case .night: return "22:00"
        }
    }
}

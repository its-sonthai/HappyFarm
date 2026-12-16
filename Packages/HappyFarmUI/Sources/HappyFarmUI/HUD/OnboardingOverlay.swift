import HappyFarmCore
import HappyFarmSpriteKit
import SwiftUI

public enum OnboardingGuide {
    public static let completedStep: Int = 5

    public static func isActive(ftueStep: Int) -> Bool {
        ftueStep < completedStep
    }
}

/// Compact collapsible Mina Quest Pill tailored for Landscape play.
/// Starts collapsed as a slim unobtrusive pill so the Farmhouse & playfield remain 100% clear;
/// tapping expands smoothly with action buttons and Skip.
public struct OnboardingOverlay: View {
    public let step: Int
    public let language: AppLanguage
    public let onSelectTool: (FarmInteractionTool) -> Void
    public let onOpenQuests: () -> Void
    public let onOpenMarket: () -> Void
    public let onAdvanceStep: (Int) -> Void

    @State private var isExpanded: Bool = false

    public init(
        step: Int,
        language: AppLanguage,
        onSelectTool: @escaping (FarmInteractionTool) -> Void,
        onOpenQuests: @escaping () -> Void,
        onOpenMarket: @escaping () -> Void,
        onAdvanceStep: @escaping (Int) -> Void
    ) {
        self.step = step
        self.language = language
        self.onSelectTool = onSelectTool
        self.onOpenQuests = onOpenQuests
        self.onOpenMarket = onOpenMarket
        self.onAdvanceStep = onAdvanceStep
    }

    private var clampedStep: Int {
        min(max(0, step), OnboardingGuide.completedStep - 1)
    }

    private var titleText: String {
        switch clampedStep {
        case 0:
            return language == .vi ? "Mina: Xới đất & gieo Lúa Mì!" : "Mina: Till & Plant Wheat!"
        case 1:
            return language == .vi ? "Mina: Tưới nước cho cây!" : "Mina: Water Your Crop!"
        case 2:
            return language == .vi ? "Mina: Thu hoạch vụ đầu!" : "Mina: Harvest Gold!"
        case 3:
            return language == .vi ? "Mina: Chợ & Nhiệm Vụ" : "Mina: Market & Quests"
        default:
            return language == .vi ? "Mina: Sẵn sàng nông trại!" : "Mina: Ready to Farm!"
        }
    }

    private var bodyText: String {
        switch clampedStep {
        case 0:
            return language == .vi
                ? "Dùng Cuốc xới đất tự nhiên hoặc chọn hạt Lúa Mì để gieo lên ô đất trống nhé."
                : "Use the Hoe to till natural grass or pick Wheat seeds to plant on soil."
        case 1:
            return language == .vi
                ? "Chạm ô đất vừa gieo hoặc chọn Bình Tưới để cây lớn nhanh."
                : "Tap your planted plot or select the Watering Can so crops grow fast."
        case 2:
            return language == .vi
                ? "Đợi 30 giây cho Lúa Mì chín vàng rồi chạm thu hoạch vào Silo."
                : "Wait 30 seconds for golden Wheat to ripen, then tap to harvest."
        case 3:
            return language == .vi
                ? "Giao đơn hàng ở Chợ Làng hoặc nhận thưởng ở Bảng Nhiệm Vụ để lên cấp!"
                : "Deliver orders at the Market or claim Quests to level up!"
        default:
            return language == .vi
                ? "Lên Cấp 2 mở Chuồng Gà, Cối Xay, Mèo Mochi & thêm đất. Chúc bạn vui vẻ!"
                : "Level 2 unlocks Chicken Coop, Feed Mill & Mochi the Kitten. Have fun!"
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Always-compact header pill (never blocks Farmhouse!)
            Button {
                CozyHaptics.lightTap()
                withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .fill(Color(hex: "#F6E2B3"))
                            .frame(width: 28, height: 28)
                            .overlay(Circle().stroke(CozyTheme.honeyAmber, lineWidth: 1.6))
                        FarmArtImage(name: "char_girl", size: 24)
                    }

                    Text(titleText)
                        .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline)
                        .lineLimit(1)

                    Text("\(clampedStep + 1)/\(OnboardingGuide.completedStep)")
                        .font(.system(size: 9.5, weight: .black, design: .rounded))
                        .foregroundStyle(Color(hex: "#5A3619"))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color(hex: "#FFE074"))
                        .clipShape(Capsule())

                    Text(isExpanded ? "▲" : "▼")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(CozyTheme.espressoOutline.opacity(0.6))
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(alignment: .leading, spacing: 6) {
                    Text(bodyText)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline.opacity(0.84))
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 6) {
                        primaryStepAction
                        Spacer(minLength: 4)
                        if clampedStep < OnboardingGuide.completedStep - 1 {
                            Button {
                                CozyHaptics.lightTap()
                                onAdvanceStep(OnboardingGuide.completedStep)
                            } label: {
                                Text(language == .vi ? "Bỏ qua" : "Skip")
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.65))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                            }
                            .buttonStyle(CozyPressButtonStyle())
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(Color(hex: "#FFF9E8").opacity(0.94))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(CozyTheme.honeyAmber, lineWidth: 1.8)
        )
        .shadow(color: CozyTheme.espressoOutline.opacity(0.18), radius: 5, y: 3)
        .frame(maxWidth: isExpanded ? 340 : 285, alignment: .leading)
    }

    @ViewBuilder
    private var primaryStepAction: some View {
        switch clampedStep {
        case 0:
            HStack(spacing: 6) {
                CozyGlossyActionButton(title: language == .vi ? "Cuốc" : "Hoe", palette: .skyBlue) {
                    onSelectTool(.hoe)
                    isExpanded = false
                }
                CozyGlossyActionButton(title: language == .vi ? "Lúa Mì" : "Wheat", palette: .leafGreen) {
                    onSelectTool(.plant(cropId: "wheat"))
                    isExpanded = false
                }
            }
        case 1:
            CozyGlossyActionButton(title: language == .vi ? "Bình Tưới" : "Water", palette: .skyBlue) {
                onSelectTool(.water)
                isExpanded = false
            }
        case 2:
            CozyGlossyActionButton(title: language == .vi ? "Thu Hoạch" : "Harvest", palette: .honeyAmber) {
                onSelectTool(.harvest)
                isExpanded = false
            }
        case 3:
            HStack(spacing: 6) {
                CozyGlossyActionButton(title: language == .vi ? "Chợ" : "Market", palette: .leafGreen) {
                    onOpenMarket()
                }
                CozyGlossyActionButton(title: language == .vi ? "Nhiệm vụ" : "Quests", palette: .honeyAmber) {
                    onOpenQuests()
                }
            }
        default:
            CozyGlossyActionButton(title: language == .vi ? "Bắt đầu!" : "Let's Farm!", palette: .honeyAmber) {
                CozyHaptics.success()
                onAdvanceStep(OnboardingGuide.completedStep)
            }
        }
    }
}

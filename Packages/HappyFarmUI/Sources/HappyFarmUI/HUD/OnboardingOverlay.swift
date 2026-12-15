import HappyFarmCore
import HappyFarmSpriteKit
import SwiftUI

public enum OnboardingGuide {
    public static let completedStep: Int = 5

    public static func isActive(ftueStep: Int) -> Bool {
        ftueStep < completedStep
    }
}

public struct OnboardingOverlay: View {
    public let step: Int
    public let language: AppLanguage
    public let onSelectTool: (FarmInteractionTool) -> Void
    public let onOpenQuests: () -> Void
    public let onOpenMarket: () -> Void
    public let onAdvanceStep: (Int) -> Void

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
            return language == .vi ? "Mina: Chào mừng về làng!" : "Mina: Welcome Home!"
        case 1:
            return language == .vi ? "Mina: Tưới nước cho cây!" : "Mina: Time to Water!"
        case 2:
            return language == .vi ? "Mina: Thu hoạch vụ đầu!" : "Mina: Harvest Gold!"
        case 3:
            return language == .vi ? "Mina: Chợ Làng & Nhiệm Vụ" : "Mina: Market & Quests"
        default:
            return language == .vi ? "Mina: Bạn đã sẵn sàng rồi!" : "Mina: You're a Real Farmer!"
        }
    }

    private var bodyText: String {
        switch clampedStep {
        case 0:
            return language == .vi
                ? "Chọn hạt Lúa Mì bên dưới rồi chạm hoặc vuốt lên ô đất để gieo hạt nhé."
                : "Pick Wheat seeds below and tap or drag across the soil plots to plant."
        case 1:
            return language == .vi
                ? "Chạm vào ô đất vừa gieo hoặc chọn Bình Tưới để cây phát triển 100% tốc độ."
                : "Tap your planted plot or select the Watering Can so crops grow at full speed."
        case 2:
            return language == .vi
                ? "Đợi 30 giây cho Lúa Mì chín vàng rực rồi chạm thu hoạch vào kho Silo."
                : "Wait 30 seconds for golden Wheat to ripen, then tap to harvest into your Silo."
        case 3:
            return language == .vi
                ? "Giao đơn hàng tại Chợ Làng hoặc nhận thưởng ở Bảng Nhiệm Vụ để tăng cấp!"
                : "Deliver village orders at the Market or claim Quest rewards to level up!"
        default:
            return language == .vi
                ? "Lên Cấp 2 sẽ mở Chuồng Gà, Cối Xay và thêm đất mới. Chúc bạn thư giãn vui vẻ!"
                : "Reach Level 2 to unlock Chicken Coop, Feed Mill & new plots. Enjoy your cozy village!"
        }
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 10) {
            ZStack {
                Circle()
                    .fill(Color(hex: "#F6E2B3"))
                    .frame(width: 52, height: 52)
                    .overlay(Circle().stroke(CozyTheme.honeyAmber, lineWidth: 2))
                FarmArtImage(name: "char_girl", size: 46)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(titleText)
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundStyle(CozyTheme.espressoOutline)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    Text("\(clampedStep + 1)/\(OnboardingGuide.completedStep)")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundStyle(Color(hex: "#5A3619"))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color(hex: "#FFE074"))
                        .clipShape(Capsule())
                }

                Text(bodyText)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoOutline.opacity(0.84))
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    primaryStepAction

                    Spacer(minLength: 4)

                    if clampedStep < OnboardingGuide.completedStep - 1 {
                        Button {
                            CozyHaptics.lightTap()
                            onAdvanceStep(OnboardingGuide.completedStep)
                        } label: {
                            Text(language == .vi ? "Bỏ qua" : "Skip")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(CozyTheme.espressoOutline.opacity(0.65))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                        }
                        .buttonStyle(CozyPressButtonStyle())
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(hex: "#FFF9E8").opacity(0.97))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(CozyTheme.honeyAmber, lineWidth: 2.2)
        )
        .shadow(color: CozyTheme.espressoOutline.opacity(0.22), radius: 7, y: 4)
        .frame(maxWidth: 460)
    }

    @ViewBuilder
    private var primaryStepAction: some View {
        switch clampedStep {
        case 0:
            CozyGlossyActionButton(title: language == .vi ? "Chọn Lúa Mì" : "Select Wheat", palette: .leafGreen) {
                onSelectTool(.plant(cropId: "wheat"))
            }
        case 1:
            CozyGlossyActionButton(title: language == .vi ? "Chọn Bình Tưới" : "Water Tool", palette: .skyBlue) {
                onSelectTool(.water)
            }
        case 2:
            CozyGlossyActionButton(title: language == .vi ? "Giỏ Thu Hoạch" : "Harvest Tool", palette: .honeyAmber) {
                onSelectTool(.harvest)
            }
        case 3:
            HStack(spacing: 6) {
                CozyGlossyActionButton(title: language == .vi ? "Mở Chợ" : "Market", palette: .leafGreen) {
                    onOpenMarket()
                }
                CozyGlossyActionButton(title: language == .vi ? "Nhiệm vụ" : "Quests", palette: .honeyAmber) {
                    onOpenQuests()
                }
            }
        default:
            CozyGlossyActionButton(title: language == .vi ? "Bắt đầu hành trình!" : "Let's Farm!", palette: .honeyAmber) {
                CozyHaptics.success()
                onAdvanceStep(OnboardingGuide.completedStep)
            }
        }
    }
}

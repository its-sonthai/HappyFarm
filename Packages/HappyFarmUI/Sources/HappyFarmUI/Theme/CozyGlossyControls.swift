import HappyFarmSpriteKit
import SwiftUI

public struct FarmArtImage: View {
    public let name: String
    public let size: CGFloat

    public init(name: String, size: CGFloat) {
        self.name = name
        self.size = size
    }

    public var body: some View {
        if let image = FarmArtCatalog.swiftUIImage(named: name) {
            image
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: size, height: size)
        } else {
            Image(systemName: "leaf.fill")
                .resizable()
                .scaledToFit()
                .frame(width: size * 0.65, height: size * 0.65)
                .foregroundStyle(CozyTheme.leafGreen)
        }
    }
}

public enum GlossyButtonPalette {
    case skyBlue
    case honeyAmber
    case leafGreen
    case softCoral
    case gemViolet

    var topColor: Color {
        switch self {
        case .skyBlue: return Color(hex: "#78D8F7")
        case .honeyAmber: return Color(hex: "#FFE074")
        case .leafGreen: return Color(hex: "#8CE063")
        case .softCoral: return Color(hex: "#F78C6B")
        case .gemViolet: return Color(hex: "#B08FF7")
        }
    }

    var bottomColor: Color {
        switch self {
        case .skyBlue: return Color(hex: "#3DA8D8")
        case .honeyAmber: return Color(hex: "#F2A127")
        case .leafGreen: return Color(hex: "#52AA3B")
        case .softCoral: return Color(hex: "#D95D42")
        case .gemViolet: return Color(hex: "#7A55D6")
        }
    }

    var lipColor: Color {
        switch self {
        case .skyBlue: return Color(hex: "#267BA3")
        case .honeyAmber: return Color(hex: "#C47514")
        case .leafGreen: return Color(hex: "#3A7E28")
        case .softCoral: return Color(hex: "#A33E29")
        case .gemViolet: return Color(hex: "#5638A3")
        }
    }

    var labelColor: Color {
        switch self {
        case .honeyAmber: return Color(hex: "#5A3619")
        default: return .white
        }
    }
}

/// Chunky 3D glossy square-rounded hero button inspired by top cozy mobile farming HUDs.
public struct GlossyHeroButton: View {
    public let title: String
    public let artName: String
    public let palette: GlossyButtonPalette
    public let size: CGFloat
    public let badgeCount: Int
    public let action: () -> Void

    public init(
        title: String,
        artName: String,
        palette: GlossyButtonPalette,
        size: CGFloat = 66,
        badgeCount: Int = 0,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.artName = artName
        self.palette = palette
        self.size = size
        self.badgeCount = badgeCount
        self.action = action
    }

    public var body: some View {
        Button {
            CozyHaptics.lightTap()
            action()
        } label: {
            ZStack(alignment: .topTrailing) {
                ZStack {
                    // 3D bottom lip
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(palette.lipColor)
                        .offset(y: 4)

                    // Main gradient body
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [palette.topColor, palette.bottomColor],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            // Soft top gloss reflection
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [.white.opacity(0.42), .white.opacity(0.0)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .padding(3)
                                .frame(height: size * 0.44),
                            alignment: .top
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(Color(hex: "#5A3825").opacity(0.85), lineWidth: 2.2)
                        )

                    VStack(spacing: 1) {
                        FarmArtImage(name: artName, size: size * 0.58)
                            .shadow(color: Color(hex: "#4E342E").opacity(0.28), radius: 2, y: 2)
                        Text(title)
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundStyle(palette.labelColor)
                            .lineLimit(1)
                            .shadow(color: Color(hex: "#4E342E").opacity(palette == .honeyAmber ? 0.0 : 0.45), radius: 1, y: 1)
                    }
                    .padding(.vertical, 4)
                }
                .frame(width: size, height: size)

                if badgeCount > 0 {
                    Text("\(badgeCount)")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color(hex: "#E85443"))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(.white, lineWidth: 1.5))
                        .offset(x: 4, y: -4)
                }
            }
        }
        .buttonStyle(CozyPressButtonStyle())
    }
}

/// Floating circular wooden dish pedestal for tools & seeds in the center dock.
public struct WoodenPedestalItem: View {
    public let artName: String
    public let countText: String
    public let isSelected: Bool
    public let badgeCount: Int
    public let isDimmed: Bool
    public let action: () -> Void

    public init(
        artName: String,
        countText: String,
        isSelected: Bool,
        badgeCount: Int = 0,
        isDimmed: Bool = false,
        action: @escaping () -> Void
    ) {
        self.artName = artName
        self.countText = countText
        self.isSelected = isSelected
        self.badgeCount = badgeCount
        self.isDimmed = isDimmed
        self.action = action
    }

    public var body: some View {
        Button {
            CozyHaptics.lightTap()
            action()
        } label: {
            VStack(spacing: 3) {
                ZStack(alignment: .topTrailing) {
                    ZStack {
                        // Wooden pedestal base shadow
                        Ellipse()
                            .fill(Color(hex: "#8C5528"))
                            .frame(width: 52, height: 22)
                            .offset(y: 16)

                        // Wooden pedestal top dish
                        Ellipse()
                            .fill(
                                LinearGradient(
                                    colors: isSelected
                                        ? [Color(hex: "#FFE78A"), Color(hex: "#F5B83D")]
                                        : [Color(hex: "#F3D399"), Color(hex: "#D6A15E")],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: 52, height: 21)
                            .overlay(
                                Ellipse()
                                    .stroke(isSelected ? Color(hex: "#FFF8D6") : Color(hex: "#6B4022"), lineWidth: isSelected ? 2.4 : 1.6)
                            )
                            .offset(y: 13)

                        FarmArtImage(name: artName, size: 42)
                            .opacity(isDimmed ? 0.5 : 1.0)
                            .offset(y: -3)
                            .shadow(color: Color(hex: "#4E342E").opacity(0.28), radius: 2, y: 2)
                    }
                    .frame(width: 54, height: 50)

                    if badgeCount > 0 {
                        Text("\(badgeCount)")
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color(hex: "#E85443"))
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(.white, lineWidth: 1.2))
                            .offset(x: 2, y: -2)
                    }
                }

                Text(countText)
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 1.5)
                    .background(Color(hex: "#5A3825").opacity(isSelected ? 0.92 : 0.72))
                    .clipShape(Capsule())
            }
        }
        .buttonStyle(CozyPressButtonStyle())
    }
}

/// Warm cream HUD resource counter pill with illustrated overflowing currency icon.
public struct CozyResourcePill: View {
    public let artName: String
    public let value: String

    public init(artName: String, value: String) {
        self.artName = artName
        self.value = value
    }

    public var body: some View {
        HStack(spacing: 5) {
            FarmArtImage(name: artName, size: 26)
                .shadow(color: Color(hex: "#4E342E").opacity(0.25), radius: 1.5, y: 1.5)
            Text(value)
                .font(.system(size: 14, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Color(hex: "#5A3825"))
                .padding(.trailing, 4)
        }
        .padding(.leading, 6)
        .padding(.trailing, 8)
        .padding(.vertical, 4)
        .background(
            ZStack {
                Capsule()
                    .fill(Color(hex: "#B98B56"))
                    .offset(y: 2.5)
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "#FFF9E8"), Color(hex: "#F5E4BE")],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        Capsule().stroke(Color(hex: "#6B4326").opacity(0.75), lineWidth: 1.8)
                    )
            }
        )
    }
}

/// Chunky 3D glossy action button for Shop & Workshop cards.
public struct CozyGlossyActionButton: View {
    public let title: String
    public let palette: GlossyButtonPalette
    public let enabled: Bool
    public let action: () -> Void

    public init(
        title: String,
        palette: GlossyButtonPalette,
        enabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.palette = palette
        self.enabled = enabled
        self.action = action
    }

    public var body: some View {
        Button {
            CozyHaptics.lightTap()
            action()
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundStyle(enabled ? palette.labelColor : Color(hex: "#6E5643").opacity(0.55))
                .padding(.horizontal, 12)
                .frame(minHeight: 36)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(enabled ? palette.lipColor : Color(hex: "#C5B49A"))
                            .offset(y: 2.5)
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: enabled ? [palette.topColor, palette.bottomColor] : [Color(hex: "#E5D8C1"), Color(hex: "#D4C5AA")],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .stroke(Color(hex: "#5A3825").opacity(enabled ? 0.65 : 0.25), lineWidth: 1.5)
                            )
                    }
                )
        }
        .buttonStyle(CozyPressButtonStyle())
        .disabled(!enabled)
    }
}

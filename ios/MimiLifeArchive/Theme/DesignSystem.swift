import SwiftUI

// MARK: - 1. MimiTheme (Warm Editorial & Soft UI Design Tokens)
enum MimiTheme {
    @MainActor static var current: MimiVisualTheme { SettingsStore.shared.visualTheme }
    @MainActor static var accent: Color { current.accentColor }
    @MainActor static var accentSoft: Color { current.softAccentBackground }
    @MainActor static var pageBackground: Color { current.pageBackground }
    @MainActor static var cardBackground: Color { current.cardBackground }
    @MainActor static var elevatedSurface: Color { current.elevatedSurface }

    static let forestGreen = Color(red: 30/255, green: 77/255, blue: 59/255)   // #1E4D3B
    static let softGreen = Color(red: 235/255, green: 242/255, blue: 238/255)  // #EBF2EE
    static let warmAmber = Color(red: 217/255, green: 154/255, blue: 91/255)   // #D99A5B
    static let warmAmberSoft = Color(red: 253/255, green: 243/255, blue: 231/255) // #FDF3E7
    static let cobalt = Color(red: 0.20, green: 0.46, blue: 0.80)

    static let titleInk = Color(red: 24/255, green: 36/255, blue: 30/255)      // #18241E
    static let bodyInk = Color(red: 58/255, green: 71/255, blue: 64/255)       // #3A4740
    static let mutedInk = Color(red: 122/255, green: 135/255, blue: 128/255)   // #7A8780

    static let cardBorder = Color(red: 45/255, green: 62/255, blue: 53/255).opacity(0.06)
    static let cardShadow = Color(red: 28/255, green: 43/255, blue: 35/255).opacity(0.04)

    static let heroCorner: CGFloat = 22
    static let cardCorner: CGFloat = 20
    static let tileCorner: CGFloat = 16
    static let spacing: CGFloat = 16
    static let sectionSpacing: CGFloat = 16
}

// MARK: - Button Press Feedback
struct MimiPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.90 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.75), value: configuration.isPressed)
    }
}

// MARK: - 2. MimiCard (Soft UI: #FFFFFF, 20pt radius, 1px warm-gray border, soft shadow)
enum MimiCardStyle {
    case standard, tinted, glass
}

struct MimiCard<Content: View>: View {
    @ObservedObject private var settings = SettingsStore.shared
    var style: MimiCardStyle = .standard
    var padding: CGFloat = 18
    let content: Content

    init(style: MimiCardStyle = .standard, padding: CGFloat = 18, @ViewBuilder content: () -> Content) {
        self.style = style
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(backgroundView)
            .clipShape(RoundedRectangle(cornerRadius: MimiTheme.cardCorner, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: MimiTheme.cardCorner, style: .continuous)
                    .stroke(MimiTheme.cardBorder, lineWidth: 1)
            )
            .shadow(color: MimiTheme.cardShadow, radius: 12, x: 0, y: 6)
    }

    @ViewBuilder
    private var backgroundView: some View {
        switch style {
        case .standard:
            settings.visualTheme.cardBackground
        case .tinted:
            settings.visualTheme.softAccentBackground
        case .glass:
            Rectangle().fill(.ultraThinMaterial)
        }
    }
}

// MARK: - 3. MimiButton
enum MimiButtonVariant {
    case primary, secondary, ghost
}

struct MimiButton: View {
    @ObservedObject private var settings = SettingsStore.shared
    let title: String
    var systemImage: String? = nil
    var variant: MimiButtonVariant = .primary
    var isDisabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.subheadline.weight(.semibold))
                }
                Text(title)
                    .font(.subheadline.weight(.semibold))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .frame(maxWidth: variant == .ghost ? nil : .infinity)
            .background(bgColor)
            .foregroundStyle(fgColor)
            .clipShape(Capsule())
        }
        .buttonStyle(MimiPressStyle())
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.5 : 1)
    }

    private var bgColor: Color {
        switch variant {
        case .primary: return settings.visualTheme.accentColor
        case .secondary: return settings.visualTheme.softAccentBackground
        case .ghost: return .clear
        }
    }

    private var fgColor: Color {
        switch variant {
        case .primary: return .white
        case .secondary, .ghost: return settings.visualTheme.accentColor
        }
    }
}

// MARK: - 4. MimiSectionHeader
struct MimiSectionHeader: View {
    @ObservedObject private var settings = SettingsStore.shared
    let title: String
    var subtitle: String? = nil
    var systemImage: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 7) {
                    if let systemImage {
                        Image(systemName: systemImage)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(settings.visualTheme.accentColor)
                    }
                    Text(title)
                        .font(.headline.weight(.bold))
                        .tracking(-0.3)
                }
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let actionTitle, let action {
                Button(action: action) {
                    HStack(spacing: 3) {
                        Text(actionTitle)
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.bold))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(settings.visualTheme.accentColor)
                }
                .buttonStyle(MimiPressStyle())
            }
        }
    }
}

// MARK: - 5. MimiTabBar (Fixed iOS 16 SF Symbols: house.fill, frosted #F7F6F2, #EBF2EE capsule)
struct MimiTabItem: Identifiable {
    let id: Int
    let title: String
    let icon: String
    let activeIcon: String
}

struct MimiTabBar: View {
    @ObservedObject private var settings = SettingsStore.shared
    @Binding var selectedTab: Int
    @Namespace private var tabNamespace

    private let items: [MimiTabItem] = [
        MimiTabItem(id: 0, title: "首页", icon: "house", activeIcon: "house.fill"),
        MimiTabItem(id: 1, title: "记录", icon: "list.bullet.rectangle", activeIcon: "list.bullet.rectangle.fill"),
        MimiTabItem(id: 2, title: "AI 人生", icon: "sparkles", activeIcon: "sparkles"),
        MimiTabItem(id: 3, title: "数据", icon: "chart.bar", activeIcon: "chart.bar.fill"),
        MimiTabItem(id: 4, title: "我的", icon: "person", activeIcon: "person.fill")
    ]

    var body: some View {
        let accent = settings.visualTheme.accentColor
        let activePill = settings.visualTheme.softAccentBackground
        HStack(spacing: 4) {
            ForEach(items) { item in
                let active = selectedTab == item.id
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                        selectedTab = item.id
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: active ? item.activeIcon : item.icon)
                            .font(.system(size: 18, weight: active ? .semibold : .regular))
                            .foregroundStyle(active ? accent : .secondary)
                        Text(item.title)
                            .font(.system(size: 10, weight: active ? .bold : .medium))
                            .foregroundStyle(active ? accent : .secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background {
                        if active {
                            Capsule()
                                .fill(activePill)
                                .matchedGeometryEffect(id: "ACTIVE_TAB_BG", in: tabNamespace)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial)
        .background(settings.visualTheme.pageBackground.opacity(0.85))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(MimiTheme.cardBorder, lineWidth: 0.8))
        .shadow(color: Color.black.opacity(0.08), radius: 16, x: 0, y: 6)
        .padding(.horizontal, 14)
        .padding(.bottom, 4)
    }
}

// MARK: - 6. MimiInput
struct MimiInput: View {
    @ObservedObject private var settings = SettingsStore.shared
    let placeholder: String
    @Binding var text: String
    var systemImage: String? = nil
    var isSecure: Bool = false

    var body: some View {
        HStack(spacing: 10) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if isSecure {
                SecureField(placeholder, text: $text)
                    .font(.subheadline)
            } else {
                TextField(placeholder, text: $text)
                    .font(.subheadline)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(settings.visualTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(MimiTheme.cardBorder, lineWidth: 1)
        )
        .shadow(color: MimiTheme.cardShadow, radius: 8, x: 0, y: 3)
    }
}

// MARK: - 7. MimiEmptyState (Warm Dashed Border + Solid Forest Green Capsule CTA)
struct MimiEmptyState: View {
    @ObservedObject private var settings = SettingsStore.shared
    let systemImage: String
    let title: String
    let subtitle: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        let accent = settings.visualTheme.accentColor
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(accent)
                .padding(14)
                .background(settings.visualTheme.softAccentBackground)
                .clipShape(Circle())
            Text(title)
                .font(.headline.weight(.semibold))
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 10)
                        .background(accent)
                        .clipShape(Capsule())
                }
                .buttonStyle(MimiPressStyle())
                .padding(.top, 4)
            }
        }
        .padding(.vertical, 24)
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity)
        .background(settings.visualTheme.softAccentBackground.opacity(0.35))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(accent.opacity(0.22), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
        )
    }
}

// MARK: - 8. MimiLoadingView
struct MimiLoadingView: View {
    @ObservedObject private var settings = SettingsStore.shared
    var message: String = "正在整理记忆..."
    var body: some View {
        HStack(spacing: 10) {
            ProgressView()
                .tint(settings.visualTheme.accentColor)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(16)
    }
}

// MARK: - 9. MimiStatusPill
struct MimiStatusPill: View {
    let text: String
    let isPositive: Bool

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(isPositive ? Color.green : MimiTheme.warmAmber)
                .frame(width: 7, height: 7)
            Text(text)
                .font(.caption.weight(.medium))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color(uiColor: .tertiarySystemFill))
        .clipShape(Capsule())
    }
}

// MARK: - Stat Tile Helper
struct MimiStatTile: View {
    @ObservedObject private var settings = SettingsStore.shared
    let title: String
    let value: String
    let systemImage: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .padding(7)
                .background(tint.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(settings.visualTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: MimiTheme.cardCorner, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MimiTheme.cardCorner, style: .continuous)
                .stroke(MimiTheme.cardBorder, lineWidth: 1)
        )
        .shadow(color: MimiTheme.cardShadow, radius: 12, x: 0, y: 6)
    }
}

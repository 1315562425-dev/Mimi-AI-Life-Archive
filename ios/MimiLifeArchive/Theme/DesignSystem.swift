import SwiftUI

// MARK: - 1. MimiTheme
enum MimiTheme {
    static let accent = Color(red: 0.12, green: 0.37, blue: 0.30)
    static let accentLight = Color(red: 0.22, green: 0.56, blue: 0.46)
    static let accentSoft = Color(red: 0.12, green: 0.37, blue: 0.30).opacity(0.12)
    static let warmAmber = Color(red: 0.82, green: 0.49, blue: 0.12)
    static let cobalt = Color(red: 0.18, green: 0.42, blue: 0.72)

    static let cardBackground = Color(uiColor: .secondarySystemGroupedBackground)
    static let elevatedSurface = Color(uiColor: .tertiarySystemGroupedBackground)
    static let pageBackground = Color(uiColor: .systemGroupedBackground)

    static let heroCorner: CGFloat = 22
    static let cardCorner: CGFloat = 18
    static let tileCorner: CGFloat = 14
    static let spacing: CGFloat = 16
    static let sectionSpacing: CGFloat = 22
}

// MARK: - Button Press Feedback
struct MimiPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.75), value: configuration.isPressed)
    }
}

// MARK: - 2. MimiCard
enum MimiCardStyle {
    case standard, tinted, glass
}

struct MimiCard<Content: View>: View {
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
                    .stroke(Color.primary.opacity(0.05), lineWidth: 0.5)
            )
            .shadow(color: Color.black.opacity(0.05), radius: 12, x: 0, y: 4)
    }

    @ViewBuilder
    private var backgroundView: some View {
        switch style {
        case .standard:
            MimiTheme.cardBackground
        case .tinted:
            MimiTheme.accentSoft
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
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .frame(maxWidth: variant == .ghost ? nil : .infinity)
            .background(bgColor)
            .foregroundStyle(fgColor)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(MimiPressStyle())
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.5 : 1)
    }

    private var bgColor: Color {
        switch variant {
        case .primary: return MimiTheme.accent
        case .secondary: return MimiTheme.accentSoft
        case .ghost: return .clear
        }
    }

    private var fgColor: Color {
        switch variant {
        case .primary: return .white
        case .secondary: return MimiTheme.accent
        case .ghost: return MimiTheme.accent
        }
    }
}

// MARK: - 4. MimiSectionHeader
struct MimiSectionHeader: View {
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
                            .foregroundStyle(MimiTheme.accent)
                    }
                    Text(title)
                        .font(.title3.bold())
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
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(MimiTheme.accent)
                }
                .buttonStyle(MimiPressStyle())
            }
        }
    }
}

// MARK: - 5. MimiTabBar
struct MimiTabItem: Identifiable {
    let id: Int
    let title: String
    let icon: String
    let activeIcon: String
}

struct MimiTabBar: View {
    @Binding var selectedTab: Int
    @Namespace private var tabNamespace

    private let items: [MimiTabItem] = [
        MimiTabItem(id: 0, title: "首页", icon: "house", activeIcon: "house.fill"),
        MimiTabItem(id: 1, title: "记录", icon: "square.and.pencil", activeIcon: "square.and.pencil"),
        MimiTabItem(id: 2, title: "AI 人生", icon: "sparkles", activeIcon: "sparkles"),
        MimiTabItem(id: 3, title: "数据", icon: "square.grid.2x2", activeIcon: "square.grid.2x2.fill"),
        MimiTabItem(id: 4, title: "我的", icon: "person.crop.circle", activeIcon: "person.crop.circle.fill")
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                let active = selectedTab == item.id
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                        selectedTab = item.id
                    }
                } label: {
                    VStack(spacing: 4) {
                        ZStack {
                            if active {
                                Capsule()
                                    .fill(MimiTheme.accentSoft)
                                    .frame(width: 44, height: 28)
                                    .matchedGeometryEffect(id: "ACTIVE_TAB_BG", in: tabNamespace)
                            }
                            Image(systemName: active ? item.activeIcon : item.icon)
                                .font(.system(size: 17, weight: active ? .semibold : .regular))
                                .foregroundStyle(active ? MimiTheme.accent : .secondary)
                        }
                        Text(item.title)
                            .font(.system(size: 10.5, weight: active ? .semibold : .medium))
                            .foregroundStyle(active ? MimiTheme.accent : .secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 6)
        .padding(.bottom, 2)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Divider().opacity(0.45)
        }
    }
}

// MARK: - 6. MimiInput
struct MimiInput: View {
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
        .padding(.vertical, 11)
        .background(MimiTheme.elevatedSurface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - 7. MimiEmptyState
struct MimiEmptyState: View {
    let systemImage: String
    let title: String
    let subtitle: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 38, weight: .light))
                .foregroundStyle(MimiTheme.accent.opacity(0.8))
                .padding(14)
                .background(MimiTheme.accentSoft)
                .clipShape(Circle())
            Text(title)
                .font(.headline)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                MimiButton(title: actionTitle, variant: .secondary, action: action)
                    .frame(width: 180)
                    .padding(.top, 4)
            }
        }
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 8. MimiLoadingView
struct MimiLoadingView: View {
    var message: String = "正在整理记忆..."
    var body: some View {
        HStack(spacing: 10) {
            ProgressView()
                .tint(MimiTheme.accent)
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
                .font(.title2.bold().monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MimiTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: MimiTheme.tileCorner, style: .continuous))
        .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 2)
    }
}

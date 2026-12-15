import SwiftUI

@main
struct MimiLifeArchiveApp: App {
    @StateObject private var db = DatabaseManager.shared
    @StateObject private var security = SecurityManager.shared
    @AppStorage("mimi_color_scheme") private var colorSchemePref: String = "system"

    var resolvedScheme: ColorScheme? {
        switch colorSchemePref {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if security.isLocked {
                    LockScreenView()
                } else {
                    MainTabView()
                }
            }
            .environmentObject(db)
            .environmentObject(security)
            .preferredColorScheme(resolvedScheme)
            .onAppear {
                if security.faceIDEnabled {
                    security.authenticateWithBiometrics()
                } else {
                    security.isLocked = false
                }
            }
        }
    }
}

struct MainTabView: View {
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView(selectedTab: $selectedTab)
                .tabItem { Label("首页", systemImage: "house.fill") }
                .tag(0)
            RecordsView()
                .tabItem { Label("记录", systemImage: "square.and.pencil") }
                .tag(1)
            AILifeView()
                .tabItem { Label("AI 人生", systemImage: "brain.head.profile") }
                .tag(2)
            DataCentersView()
                .tabItem { Label("数据", systemImage: "square.grid.2x2.fill") }
                .tag(3)
            MeView()
                .tabItem { Label("我的", systemImage: "person.crop.circle.fill") }
                .tag(4)
        }
        .tint(MimiTheme.accent)
    }
}

struct LockScreenView: View {
    @EnvironmentObject var security: SecurityManager

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "faceid")
                .font(.system(size: 56, weight: .light))
                .foregroundStyle(MimiTheme.accent)
            VStack(spacing: 6) {
                Text("咪咪 AI 人生档案")
                    .font(.title2.bold())
                Text("已启用 Face ID 隐私保护")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Button {
                security.authenticateWithBiometrics()
            } label: {
                Text("验证解锁")
                    .font(.headline)
                    .frame(width: 180, height: 44)
            }
            .buttonStyle(.borderedProminent)
            .tint(MimiTheme.accent)
        }
        .padding()
    }
}

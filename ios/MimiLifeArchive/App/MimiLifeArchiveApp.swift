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
    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("首页", systemImage: "house.fill") }
            RecordsView()
                .tabItem { Label("记录", systemImage: "square.and.pencil") }
            AILifeView()
                .tabItem { Label("AI人生", systemImage: "brain.head.profile") }
            DataCentersView()
                .tabItem { Label("数据", systemImage: "square.grid.2x2.fill") }
            MeView()
                .tabItem { Label("我的", systemImage: "person.crop.circle.fill") }
        }
        .tint(Color(red: 0.17, green: 0.37, blue: 0.31))
    }
}

struct LockScreenView: View {
    @EnvironmentObject var security: SecurityManager

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "faceid")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)
            Text("咪咪 AI 人生档案")
                .font(.title2.bold())
            Text("已启用 Face ID 隐私保护")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button("解锁档案") {
                security.authenticateWithBiometrics()
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}

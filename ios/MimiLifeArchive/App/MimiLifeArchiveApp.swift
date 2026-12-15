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
        VStack(spacing: 0) {
            Group {
                switch selectedTab {
                case 0: HomeView(selectedTab: $selectedTab)
                case 1: RecordsView()
                case 2: AILifeView()
                case 3: DataCentersView()
                default: MeView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.opacity)

            MimiTabBar(selectedTab: $selectedTab)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }
}

struct LockScreenView: View {
    @EnvironmentObject var security: SecurityManager

    var body: some View {
        ZStack {
            MimiTheme.pageBackground.ignoresSafeArea()
            VStack(spacing: 24) {
                Image(systemName: "faceid")
                    .font(.system(size: 60, weight: .ultraLight))
                    .foregroundStyle(MimiTheme.accent)
                    .padding(24)
                    .background(MimiTheme.accentSoft)
                    .clipShape(Circle())
                VStack(spacing: 6) {
                    Text("咪咪 AI 人生档案")
                        .font(.title2.bold())
                    Text("已开启 Face ID 隐私保护")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                MimiButton(title: "轻触解锁档案", systemImage: "lock.open.fill") {
                    security.authenticateWithBiometrics()
                }
                .frame(width: 200)
            }
            .padding()
        }
    }
}

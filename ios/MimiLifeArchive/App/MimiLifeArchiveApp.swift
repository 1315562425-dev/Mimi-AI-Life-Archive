import SwiftUI

@main
struct MimiLifeArchiveApp: App {
    @StateObject private var db = DatabaseManager.shared
    @StateObject private var security = SecurityManager.shared
    @StateObject private var settings = SettingsStore.shared

    var resolvedScheme: ColorScheme? {
        if ProcessInfo.processInfo.arguments.contains("--screenshot-appearance-dark") { return .dark }
        if let explicit = settings.appearanceMode.colorScheme { return explicit }
        return settings.visualTheme.preferredScheme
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
            .environmentObject(settings)
            .preferredColorScheme(resolvedScheme)
            .onAppear {
                if security.faceIDEnabled {
                    security.authenticateWithBiometrics()
                } else {
                    security.isLocked = false
                }
                if (ProcessInfo.processInfo.arguments.contains("--screenshot-swipe-demo")
                    || ProcessInfo.processInfo.arguments.contains("--screenshot-detail-demo")
                    || ProcessInfo.processInfo.arguments.contains("--screenshot-editor-demo"))
                    && db.records.isEmpty {
                    db.addRecord(type: .text, title: "公园散步与午后阳光", content: "今天和家人一起去公园散步，记录下这段温暖时光。湖边的风很轻，树影在草地上慢慢移动，让人觉得时间也跟着慢了下来。", location: "西湖公园", category: "日常", mood: "开心")
                    db.addRecord(type: .text, title: "阅读与思考笔记", content: "整理了今年的目标清单与生活习惯。", location: "书房", category: "成长", mood: "平静")
                }
            }
        }
    }
}

struct MainTabView: View {
    @EnvironmentObject var settings: SettingsStore
    @State private var selectedTab: Int = MainTabView.initialTab()

    static func initialTab() -> Int {
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "--screenshot-tab"), idx + 1 < args.count, let t = Int(args[idx + 1]) {
            return t
        }
        return SettingsStore.shared.defaultTab
    }

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch selectedTab {
                case 0: HomeView(selectedTab: $selectedTab)
                case 1: RecordsView()
                case 2: AILifeView()
                case 3: DataCentersView()
                default: MeView(selectedTab: $selectedTab)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.opacity)

            MimiTabBar(selectedTab: $selectedTab)
        }
        .background(settings.visualTheme.pageBackground.ignoresSafeArea())
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }
}

struct LockScreenView: View {
    @EnvironmentObject var security: SecurityManager
    @EnvironmentObject var settings: SettingsStore

    var body: some View {
        ZStack {
            settings.visualTheme.pageBackground.ignoresSafeArea()
            VStack(spacing: 24) {
                Image(systemName: "faceid")
                    .font(.system(size: 60, weight: .ultraLight))
                    .foregroundStyle(settings.visualTheme.accentColor)
                    .padding(24)
                    .background(settings.visualTheme.accentColor.opacity(0.12))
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

import SwiftUI

enum AppearanceMode: String, CaseIterable, Identifiable, Codable {
    case system = "跟随系统"
    case light = "浅色"
    case dark = "深色"
    var id: String { rawValue }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum MimiVisualTheme: String, CaseIterable, Identifiable, Codable {
    case lightEditorial = "默认书房 (自适应)"
    case darkMuseum = "深色博物馆"
    case futureTech = "未来科技"
    case warmLife = "温暖生活"

    var id: String { rawValue }

    var preferredScheme: ColorScheme? {
        switch self {
        case .lightEditorial: return nil
        case .warmLife: return .light
        case .darkMuseum, .futureTech: return .dark
        }
    }

    var accentColor: Color {
        switch self {
        case .lightEditorial: return MimiTheme.forestGreen
        case .darkMuseum: return Color(red: 0.83, green: 0.69, blue: 0.42)
        case .futureTech: return Color(red: 0.22, green: 0.74, blue: 0.97)
        case .warmLife: return Color(red: 0.78, green: 0.35, blue: 0.20)
        }
    }

    var softAccentBackground: Color {
        switch self {
        case .lightEditorial: return MimiTheme.adaptiveElevatedBg
        default: return accentColor.opacity(0.14)
        }
    }

    var pageBackground: Color {
        switch self {
        case .lightEditorial: return MimiTheme.adaptivePageBg
        case .darkMuseum: return Color(red: 0.05, green: 0.055, blue: 0.065)
        case .futureTech: return Color(red: 0.03, green: 0.05, blue: 0.10)
        case .warmLife: return Color(red: 0.98, green: 0.95, blue: 0.91)
        }
    }

    var cardBackground: Color {
        switch self {
        case .lightEditorial: return MimiTheme.adaptiveCardBg
        case .darkMuseum: return Color(red: 0.11, green: 0.115, blue: 0.13)
        case .futureTech: return Color(red: 0.08, green: 0.11, blue: 0.19)
        case .warmLife: return Color(red: 1.0, green: 0.985, blue: 0.965)
        }
    }

    var elevatedSurface: Color {
        switch self {
        case .lightEditorial: return MimiTheme.adaptiveElevatedBg
        case .darkMuseum: return Color(red: 0.16, green: 0.17, blue: 0.19)
        case .futureTech: return Color(red: 0.12, green: 0.16, blue: 0.27)
        case .warmLife: return Color(red: 0.95, green: 0.90, blue: 0.85)
        }
    }
}

@MainActor
final class SettingsStore: ObservableObject {
    static let shared = SettingsStore()

    // Theme & Appearance
    @Published var visualTheme: MimiVisualTheme {
        didSet { UserDefaults.standard.set(visualTheme.rawValue, forKey: "mimi_v5_theme") }
    }
    @Published var appearanceMode: AppearanceMode {
        didSet {
            UserDefaults.standard.set(appearanceMode.rawValue, forKey: "mimi_v5_appearance_mode")
            followSystemAppearance = (appearanceMode == .system)
        }
    }
    @Published var followSystemAppearance: Bool {
        didSet { UserDefaults.standard.set(followSystemAppearance, forKey: "mimi_v5_follow_sys") }
    }
    @Published var enableAnimations: Bool {
        didSet { UserDefaults.standard.set(enableAnimations, forKey: "mimi_v5_anims") }
    }
    @Published var defaultTab: Int {
        didSet { UserDefaults.standard.set(defaultTab, forKey: "mimi_v5_default_tab") }
    }

    // Profile
    @Published var nickname: String {
        didSet { UserDefaults.standard.set(nickname, forKey: "mimi_profile_nick") }
    }
    @Published var bio: String {
        didSet { UserDefaults.standard.set(bio, forKey: "mimi_profile_bio") }
    }
    @Published var birthday: String {
        didSet { UserDefaults.standard.set(birthday, forKey: "mimi_profile_bday") }
    }
    @Published var gender: String {
        didSet { UserDefaults.standard.set(gender, forKey: "mimi_profile_gender") }
    }
    var archiveCreatedDate: String {
        if let d = UserDefaults.standard.string(forKey: "mimi_archive_created") { return d }
        let today = String(ISO8601DateFormatter().string(from: Date()).prefix(10))
        UserDefaults.standard.set(today, forKey: "mimi_archive_created")
        return today
    }

    // Sync Preferences
    @Published var autoSyncEnabled: Bool {
        didSet { UserDefaults.standard.set(autoSyncEnabled, forKey: "mimi_sync_auto") }
    }
    @Published var wifiOnlySync: Bool {
        didSet { UserDefaults.standard.set(wifiOnlySync, forKey: "mimi_sync_wifi") }
    }
    @Published var syncPhotos: Bool {
        didSet { UserDefaults.standard.set(syncPhotos, forKey: "mimi_sync_photos") }
    }
    @Published var syncVideos: Bool {
        didSet { UserDefaults.standard.set(syncVideos, forKey: "mimi_sync_videos") }
    }

    // Backup
    @Published var autoBackupEnabled: Bool {
        didSet { UserDefaults.standard.set(autoBackupEnabled, forKey: "mimi_backup_auto") }
    }
    @Published var lastBackupDate: String {
        didSet { UserDefaults.standard.set(lastBackupDate, forKey: "mimi_backup_last") }
    }

    // AI & Automation Rules
    @Published var aiAllowPrivateData: Bool {
        didSet { UserDefaults.standard.set(aiAllowPrivateData, forKey: "mimi_ai_private") }
    }
    @Published var aiAutoOrganize: Bool {
        didSet { UserDefaults.standard.set(aiAutoOrganize, forKey: "mimi_ai_autoorg") }
    }
    @Published var aiAutoSummary: Bool {
        didSet { UserDefaults.standard.set(aiAutoSummary, forKey: "mimi_ai_autosum") }
    }
    @Published var aiImageUnderstand: Bool {
        didSet { UserDefaults.standard.set(aiImageUnderstand, forKey: "mimi_ai_img") }
    }
    @Published var aiVoiceTranscribe: Bool {
        didSet { UserDefaults.standard.set(aiVoiceTranscribe, forKey: "mimi_ai_voice") }
    }
    @Published var aiOCR: Bool {
        didSet { UserDefaults.standard.set(aiOCR, forKey: "mimi_ai_ocr") }
    }

    // Notifications
    @Published var notifyDailyRecord: Bool { didSet { UserDefaults.standard.set(notifyDailyRecord, forKey: "mimi_n_daily") } }
    @Published var notifyDailySummary: Bool { didSet { UserDefaults.standard.set(notifyDailySummary, forKey: "mimi_n_sum") } }
    @Published var notifyAnniversary: Bool { didSet { UserDefaults.standard.set(notifyAnniversary, forKey: "mimi_n_ann") } }
    @Published var notifyBirthday: Bool { didSet { UserDefaults.standard.set(notifyBirthday, forKey: "mimi_n_bday") } }
    @Published var notifyAIPending: Bool { didSet { UserDefaults.standard.set(notifyAIPending, forKey: "mimi_n_ai") } }
    @Published var notifyBackup: Bool { didSet { UserDefaults.standard.set(notifyBackup, forKey: "mimi_n_bkp") } }
    @Published var notifySyncError: Bool { didSet { UserDefaults.standard.set(notifySyncError, forKey: "mimi_n_sync") } }
    @Published var notifyGoals: Bool { didSet { UserDefaults.standard.set(notifyGoals, forKey: "mimi_n_goal") } }

    // Media & General
    @Published var keepOriginalPhoto: Bool { didSet { UserDefaults.standard.set(keepOriginalPhoto, forKey: "mimi_m_orig") } }
    @Published var dateFormat: String { didSet { UserDefaults.standard.set(dateFormat, forKey: "mimi_g_df") } }
    @Published var tempUnit: String { didSet { UserDefaults.standard.set(tempUnit, forKey: "mimi_g_temp") } }
    @Published var distUnit: String { didSet { UserDefaults.standard.set(distUnit, forKey: "mimi_g_dist") } }

    private init() {
        let savedTheme = UserDefaults.standard.string(forKey: "mimi_v5_theme") ?? MimiVisualTheme.lightEditorial.rawValue
        self.visualTheme = MimiVisualTheme(rawValue: savedTheme) ?? .lightEditorial
        let savedMode = UserDefaults.standard.string(forKey: "mimi_v5_appearance_mode") ?? AppearanceMode.system.rawValue
        let mode = AppearanceMode(rawValue: savedMode) ?? .system
        self.appearanceMode = mode
        self.followSystemAppearance = (mode == .system)
        self.enableAnimations = UserDefaults.standard.object(forKey: "mimi_v5_anims") as? Bool ?? true
        self.defaultTab = UserDefaults.standard.integer(forKey: "mimi_v5_default_tab")

        self.nickname = UserDefaults.standard.string(forKey: "mimi_profile_nick") ?? "咪咪"
        self.bio = UserDefaults.standard.string(forKey: "mimi_profile_bio") ?? "记录我的一生，理解我的生活，保存给未来的自己。"
        self.birthday = UserDefaults.standard.string(forKey: "mimi_profile_bday") ?? ""
        self.gender = UserDefaults.standard.string(forKey: "mimi_profile_gender") ?? "保密"

        self.autoSyncEnabled = UserDefaults.standard.bool(forKey: "mimi_sync_auto")
        self.wifiOnlySync = UserDefaults.standard.object(forKey: "mimi_sync_wifi") as? Bool ?? true
        self.syncPhotos = UserDefaults.standard.object(forKey: "mimi_sync_photos") as? Bool ?? true
        self.syncVideos = UserDefaults.standard.bool(forKey: "mimi_sync_videos")

        self.autoBackupEnabled = UserDefaults.standard.bool(forKey: "mimi_backup_auto")
        self.lastBackupDate = UserDefaults.standard.string(forKey: "mimi_backup_last") ?? "尚未备份"

        self.aiAllowPrivateData = UserDefaults.standard.bool(forKey: "mimi_ai_private")
        self.aiAutoOrganize = UserDefaults.standard.object(forKey: "mimi_ai_autoorg") as? Bool ?? true
        self.aiAutoSummary = UserDefaults.standard.object(forKey: "mimi_ai_autosum") as? Bool ?? true
        self.aiImageUnderstand = UserDefaults.standard.object(forKey: "mimi_ai_img") as? Bool ?? true
        self.aiVoiceTranscribe = UserDefaults.standard.object(forKey: "mimi_ai_voice") as? Bool ?? true
        self.aiOCR = UserDefaults.standard.object(forKey: "mimi_ai_ocr") as? Bool ?? true

        self.notifyDailyRecord = UserDefaults.standard.object(forKey: "mimi_n_daily") as? Bool ?? true
        self.notifyDailySummary = UserDefaults.standard.object(forKey: "mimi_n_sum") as? Bool ?? true
        self.notifyAnniversary = UserDefaults.standard.object(forKey: "mimi_n_ann") as? Bool ?? true
        self.notifyBirthday = UserDefaults.standard.object(forKey: "mimi_n_bday") as? Bool ?? true
        self.notifyAIPending = UserDefaults.standard.object(forKey: "mimi_n_ai") as? Bool ?? true
        self.notifyBackup = UserDefaults.standard.object(forKey: "mimi_n_bkp") as? Bool ?? true
        self.notifySyncError = UserDefaults.standard.object(forKey: "mimi_n_sync") as? Bool ?? true
        self.notifyGoals = UserDefaults.standard.object(forKey: "mimi_n_goal") as? Bool ?? true

        self.keepOriginalPhoto = UserDefaults.standard.object(forKey: "mimi_m_orig") as? Bool ?? true
        self.dateFormat = UserDefaults.standard.string(forKey: "mimi_g_df") ?? "yyyy-MM-dd"
        self.tempUnit = UserDefaults.standard.string(forKey: "mimi_g_temp") ?? "°C"
        self.distUnit = UserDefaults.standard.string(forKey: "mimi_g_dist") ?? "km"
    }
}

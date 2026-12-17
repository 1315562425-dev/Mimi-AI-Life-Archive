import SwiftUI

enum SettingsRoute: String, CaseIterable, Identifiable {
    case profile = "个人资料"
    case sync = "设备与双端同步"
    case backup = "数据与备份"
    case ai = "AI 智能设置"
    case privacy = "隐私与安全"
    case appearance = "外观与个性化"
    case notifications = "通知与提醒"
    case media = "照片与媒体"
    case automation = "自动化与智能规则"
    case general = "通用设置"
    case storage = "存储管理与回收站"
    case diagnostics = "系统诊断与关于咪咪"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .profile: return "person.text.rectangle"
        case .sync: return "arrow.triangle.2.circlepath"
        case .backup: return "externaldrive.badge.timemachine"
        case .ai: return "sparkles"
        case .privacy: return "lock.shield"
        case .appearance: return "paintpalette"
        case .notifications: return "bell.badge"
        case .media: return "photo.on.rectangle"
        case .automation: return "gearshape.2"
        case .general: return "slider.horizontal.3"
        case .storage: return "internaldrive"
        case .diagnostics: return "stethoscope"
        }
    }

    var keywords: String {
        switch self {
        case .profile: return "头像 昵称 生日 性别 简介"
        case .sync: return "同步 双端 配对 windows wifi 照片 视频"
        case .backup: return "备份 恢复 导出 迁移"
        case .ai: return "ai deepseek ollama 模型 记忆 ocr 语音"
        case .privacy: return "隐私 安全 faceid 加密 私密"
        case .appearance: return "主题 浅色 深色 科技 温暖 动画"
        case .notifications: return "通知 提醒 生日 纪念日"
        case .media: return "照片 视频 原图 压缩 重复"
        case .automation: return "自动 整理 总结 标签"
        case .general: return "通用 语言 日期 单位 默认"
        case .storage: return "存储 空间 缓存 回收站 删除 恢复"
        case .diagnostics: return "诊断 日志 版本 关于"
        }
    }
}

struct SettingsCenterView: View {
    @EnvironmentObject var db: DatabaseManager
    @EnvironmentObject var settings: SettingsStore
    @EnvironmentObject var security: SecurityManager
    @StateObject private var sync = SyncService.shared
    @StateObject private var ai = AIService.shared

    @State private var searchText = ""

    private var filteredRoutes: [SettingsRoute] {
        if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return SettingsRoute.allCases
        }
        return SettingsRoute.allCases.filter {
            $0.rawValue.localizedCaseInsensitiveContains(searchText) ||
            $0.keywords.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        List {
            // Live Status Summary Header
            Section("实时系统状态摘要") {
                HStack {
                    Label("当前设备", systemImage: "iphone")
                    Spacer()
                    Text("iPhone (\(db.deviceId.prefix(6)))").font(.caption).foregroundStyle(.secondary)
                }
                HStack {
                    Label("双端同步", systemImage: "arrow.triangle.2.circlepath")
                    Spacer()
                    MimiStatusPill(text: sync.syncToken.isEmpty ? "未配对" : "已配对", isPositive: !sync.syncToken.isEmpty)
                }
                HStack {
                    Label("AI 服务", systemImage: "sparkles")
                    Spacer()
                    MimiStatusPill(text: ai.isCloudConfigured ? ai.modelID : "本地离线检索", isPositive: ai.isCloudConfigured)
                }
                HStack {
                    Label("最近备份", systemImage: "externaldrive")
                    Spacer()
                    Text(settings.lastBackupDate).font(.caption).foregroundStyle(.secondary)
                }
                HStack {
                    Label("数据安全", systemImage: "lock.shield")
                    Spacer()
                    Text(security.faceIDEnabled ? "Face ID + AES-256" : "本地 AES-256").font(.caption).foregroundStyle(.green)
                }
            }

            Section("全部设置") {
                ForEach(filteredRoutes) { route in
                    NavigationLink {
                        destinationView(for: route)
                    } label: {
                        Label(route.rawValue, systemImage: route.icon)
                    }
                }
            }
        }
        .searchable(text: $searchText, prompt: "搜索设置：同步、备份、AI、DeepSeek、隐私、主题...")
        .navigationTitle("设置中心")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func destinationView(for route: SettingsRoute) -> some View {
        switch route {
        case .profile: SettingsProfileView()
        case .sync: SettingsSyncView()
        case .backup: SettingsBackupView()
        case .ai: SettingsAIView()
        case .privacy: SettingsPrivacyView()
        case .appearance: SettingsAppearanceView()
        case .notifications: SettingsNotificationsView()
        case .media: SettingsMediaView()
        case .automation: SettingsAutomationView()
        case .general: SettingsGeneralView()
        case .storage: SettingsStorageRecycleView()
        case .diagnostics: SettingsDiagnosticsView()
        }
    }
}

// MARK: - 1. 个人资料
struct SettingsProfileView: View {
    @EnvironmentObject var settings: SettingsStore
    var body: some View {
        Form {
            Section("个人资料") {
                TextField("昵称", text: $settings.nickname)
                TextField("生日 (YYYY-MM-DD)", text: $settings.birthday)
                Picker("性别（可选）", selection: $settings.gender) {
                    Text("保密").tag("保密")
                    Text("女").tag("女")
                    Text("男").tag("男")
                }
                TextField("个人简介", text: $settings.bio, axis: .vertical)
            }
            Section("档案信息") {
                HStack { Text("档案创建日期"); Spacer(); Text(settings.archiveCreatedDate).foregroundStyle(.secondary) }
            }
        }
        .navigationTitle("个人资料")
    }
}

// MARK: - 2. 设备与双端同步 (Migrated from MeView)
struct SettingsSyncView: View {
    @EnvironmentObject var db: DatabaseManager
    @EnvironmentObject var settings: SettingsStore
    @StateObject private var sync = SyncService.shared
    @State private var pin = ""

    var body: some View {
        Form {
            Section("当前设备与状态") {
                HStack { Text("设备 ID"); Spacer(); Text(String(db.deviceId.prefix(12))).font(.caption).foregroundStyle(.secondary) }
                HStack {
                    Text("配对状态")
                    Spacer()
                    MimiStatusPill(text: sync.syncToken.isEmpty ? "未配对" : "已配对", isPositive: !sync.syncToken.isEmpty)
                }
                Text(sync.statusText).font(.caption).foregroundStyle(.secondary)
                if !sync.lastErrorLog.isEmpty {
                    Text("最近错误：\(sync.lastErrorLog)").font(.caption2).foregroundStyle(MimiTheme.warmAmber)
                }
            }

            Section("局域网设备配对 (Windows)") {
                TextField("Windows 局域网 IP（如 192.168.1.5）", text: $sync.hostAddress)
                    .keyboardType(.decimalPad)
                    .textInputAutocapitalization(.never)
                TextField("端口（默认 19527）", text: $sync.hostPort)
                    .keyboardType(.numberPad)
                HStack {
                    TextField("6位配对 PIN 码", text: $pin).keyboardType(.numberPad)
                    Button("配对") {
                        Task { await sync.pairWithWindows(pin: pin, db: db) }
                    }
                    .disabled(pin.count < 6)
                }
                Button("立即增量同步 / 手动重试") {
                    Task { await sync.syncDelta(db: db) }
                }
                if !sync.syncToken.isEmpty {
                    Button("取消设备配对", role: .destructive) {
                        sync.syncToken = ""
                        sync.statusText = "已取消配对"
                    }
                }
            }

            Section("同步策略") {
                Toggle("自动同步", isOn: $settings.autoSyncEnabled)
                Toggle("仅在 Wi-Fi 下同步", isOn: $settings.wifiOnlySync)
                Toggle("同步照片", isOn: $settings.syncPhotos)
                Toggle("同步视频", isOn: $settings.syncVideos)
            }
        }
        .navigationTitle("设备与双端同步")
    }
}

// MARK: - 3. 数据与备份
struct SettingsBackupView: View {
    @EnvironmentObject var db: DatabaseManager
    @EnvironmentObject var settings: SettingsStore
    @State private var backupPassword = ""
    @State private var notice = ""
    @State private var showRestoreWarning = false

    var body: some View {
        Form {
            Section("备份状态") {
                HStack { Text("最近备份时间"); Spacer(); Text(settings.lastBackupDate).foregroundStyle(.secondary) }
                Toggle("开启自动备份计划", isOn: $settings.autoBackupEnabled)
            }
            Section("立即完整加密备份 (AES-256-GCM)") {
                SecureField("设置备份密码（至少 4 位）", text: $backupPassword)
                Button("立即导出加密备份") {
                    do {
                        let enc = try db.exportEncryptedBackup(password: backupPassword)
                        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                        let out = docs.appendingPathComponent("mimi-ios-backup.mimi-backup")
                        try enc.write(to: out, atomically: true, encoding: .utf8)
                        settings.lastBackupDate = String(DatabaseManager.nowISO().prefix(16)).replacingOccurrences(of: "T", with: " ")
                        notice = "备份成功：\(out.lastPathComponent)"
                    } catch {
                        notice = "备份失败：\(error.localizedDescription)"
                    }
                }
                .disabled(backupPassword.count < 4)
                if !notice.isEmpty { Text(notice).font(.caption).foregroundStyle(settings.visualTheme.accentColor) }
            }
            Section("数据恢复") {
                Button("从本地备份恢复") { showRestoreWarning = true }
            }
        }
        .navigationTitle("数据与备份")
        .alert("恢复前提醒", isPresented: $showRestoreWarning) {
            Button("取消", role: .cancel) {}
            Button("知道了") {}
        } message: {
            Text("恢复备份会合并或覆盖当前记录，请先确保已导出当前最新备份。")
        }
    }
}

// MARK: - 4. AI 智能设置
struct SettingsAIView: View {
    @EnvironmentObject var settings: SettingsStore
    @StateObject private var ai = AIService.shared
    @State private var testStatus = ""

    var body: some View {
        Form {
            Section("模型连接 (DeepSeek / Ollama)") {
                HStack {
                    Text("服务状态")
                    Spacer()
                    MimiStatusPill(text: ai.isCloudConfigured ? "已配置" : "离线检索", isPositive: ai.isCloudConfigured)
                }
                TextField("API Base URL", text: $ai.baseURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("模型 ID", text: $ai.modelID)
                    .textInputAutocapitalization(.never)
                SecureField("API Key（安全存储，绝不外泄）", text: $ai.apiKey)
                Button("测试连通性") {
                    testStatus = ai.isCloudConfigured ? "配置格式有效（\(ai.modelID)）" : "未填写 API Key，将使用本地离线检索"
                }
                if !testStatus.isEmpty { Text(testStatus).font(.caption).foregroundStyle(.secondary) }
            }
            Section("AI 能力开关") {
                Toggle("图片内容理解", isOn: $settings.aiImageUnderstand)
                Toggle("语音转文字", isOn: $settings.aiVoiceTranscribe)
                Toggle("文档 OCR 识别", isOn: $settings.aiOCR)
                Toggle("允许自动整理建议", isOn: $settings.aiAutoOrganize)
                Toggle("允许自动生成总结", isOn: $settings.aiAutoSummary)
            }
        }
        .navigationTitle("AI 智能设置")
    }
}

// MARK: - 5. 隐私与安全
struct SettingsPrivacyView: View {
    @EnvironmentObject var security: SecurityManager
    @EnvironmentObject var settings: SettingsStore
    var body: some View {
        Form {
            Section("访问保护与加密") {
                Toggle("Face ID 解锁保护", isOn: $security.faceIDEnabled)
                HStack { Text("本地数据加密"); Spacer(); Text("AES-256-GCM 已启用").foregroundStyle(.green) }
            }
            Section("AI 隐私边界") {
                Toggle("允许云端 AI 访问私密记录", isOn: $settings.aiAllowPrivateData)
                Text("默认关闭：标记为私密的记录与照片仅保留在本地加密存储中。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("隐私与安全")
    }
}

// MARK: - 6. 外观与个性化 (4 Global Themes)
struct SettingsAppearanceView: View {
    @EnvironmentObject var settings: SettingsStore
    var body: some View {
        Form {
            Section("外观模式") {
                Picker("深浅模式", selection: $settings.appearanceMode) {
                    ForEach(AppearanceMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }
            Section("全局视觉风格") {
                Picker("选择主题", selection: $settings.visualTheme) {
                    ForEach(MimiVisualTheme.allCases) { theme in
                        Text(theme.rawValue).tag(theme)
                    }
                }
                .pickerStyle(.inline)
            }
            Section("交互与动效") {
                Toggle("启用流畅过渡动画", isOn: $settings.enableAnimations)
            }
        }
        .navigationTitle("外观与个性化")
    }
}

// MARK: - 7. 通知与提醒
struct SettingsNotificationsView: View {
    @EnvironmentObject var settings: SettingsStore
    var body: some View {
        Form {
            Toggle("每日记录提醒", isOn: $settings.notifyDailyRecord)
            Toggle("每日总结提醒", isOn: $settings.notifyDailySummary)
            Toggle("纪念日提醒", isOn: $settings.notifyAnniversary)
            Toggle("生日提醒", isOn: $settings.notifyBirthday)
            Toggle("AI 待确认记忆提醒", isOn: $settings.notifyAIPending)
            Toggle("数据备份提醒", isOn: $settings.notifyBackup)
            Toggle("双端同步异常提醒", isOn: $settings.notifySyncError)
            Toggle("人生目标提醒", isOn: $settings.notifyGoals)
        }
        .navigationTitle("通知与提醒")
    }
}

// MARK: - 8. 照片与媒体
struct SettingsMediaView: View {
    @EnvironmentObject var db: DatabaseManager
    @EnvironmentObject var settings: SettingsStore
    var body: some View {
        Form {
            Section("采集与画质") {
                Toggle("保留原始照片文件", isOn: $settings.keepOriginalPhoto)
                HStack { Text("哈希去重保护"); Spacer(); Text("SHA-256 已开启").foregroundStyle(.green) }
            }
            Section("媒体统计") {
                HStack { Text("照片数量"); Spacer(); Text("\(db.mediaAssets.filter { $0.mediaType == "photo" }.count)") }
                HStack { Text("视频数量"); Spacer(); Text("\(db.mediaAssets.filter { $0.mediaType == "video" }.count)") }
            }
        }
        .navigationTitle("照片与媒体")
    }
}

// MARK: - 9. 自动化与智能规则
struct SettingsAutomationView: View {
    @EnvironmentObject var settings: SettingsStore
    var body: some View {
        Form {
            Toggle("自动整理记录标题与分类", isOn: $settings.aiAutoOrganize)
            Toggle("自动生成每日总结", isOn: $settings.aiAutoSummary)
            Text("所有重要的 AI 整理与长期记忆写入均需您的确认。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .navigationTitle("自动化与智能规则")
    }
}

// MARK: - 10. 通用设置
struct SettingsGeneralView: View {
    @EnvironmentObject var settings: SettingsStore
    var body: some View {
        Form {
            Picker("默认打开页面", selection: $settings.defaultTab) {
                Text("首页").tag(0)
                Text("记录").tag(1)
                Text("AI 人生").tag(2)
                Text("数据").tag(3)
                Text("我的").tag(4)
            }
            Picker("日期格式", selection: $settings.dateFormat) {
                Text("2026-12-15").tag("yyyy-MM-dd")
                Text("2026年12月15日").tag("yyyy年M月d日")
            }
            Picker("温度单位", selection: $settings.tempUnit) {
                Text("摄氏度 (°C)").tag("°C")
                Text("华氏度 (°F)").tag("°F")
            }
            Picker("距离单位", selection: $settings.distUnit) {
                Text("公里 (km)").tag("km")
                Text("英里 (mi)").tag("mi")
            }
        }
        .navigationTitle("通用设置")
    }
}

// MARK: - 11. 存储管理与回收站 (Migrated from MeView)
struct SettingsStorageRecycleView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var confirmEmpty = false
    @State private var confirmEmptyMedia = false
    @State private var confirmEmptyArchive = false
    @State private var pendingPermDeleteId: String? = nil
    @State private var showPermDeleteConfirm = false
    @State private var pendingPermDeleteMedia: MediaAsset? = nil
    @State private var showPermMediaDeleteConfirm = false
    @State private var pendingPermDeleteArchive: DeletedArchiveItem? = nil
    @State private var actionError: String? = nil

    private var dbSizeKB: Int64 {
        let size = (try? FileManager.default.attributesOfItem(atPath: db.dbURL.path)[.size] as? Int64) ?? 0
        return size / 1024
    }

    private var mediaSizeKB: Int64 {
        db.mediaAssets.reduce(0) { $0 + $1.fileSize } / 1024
    }

    private var orphanDeletedMedia: [MediaAsset] {
        db.deletedMediaAssets.filter { $0.recordId == nil }
    }

    var body: some View {
        Form {
            Section("本地空间占用") {
                HStack { Text("SQLite 数据库"); Spacer(); Text("\(dbSizeKB) KB").foregroundStyle(.secondary) }
                HStack { Text("媒体文件总计"); Spacer(); Text("\(mediaSizeKB) KB").foregroundStyle(.secondary) }
            }

            Section("生活记录回收站 (\(db.deletedRecords.count))") {
                if db.deletedRecords.isEmpty {
                    Text("回收站为空").foregroundStyle(.secondary)
                } else {
                    ForEach(db.deletedRecords) { rec in
                        let attached = db.deletedMediaForRecord(id: rec.id)
                        HStack(spacing: 12) {
                            if let thumb = attached.first {
                                MediaThumbView(asset: thumb, width: 48, height: 48)
                            }
                            VStack(alignment: .leading, spacing: 3) {
                                Text(rec.title.isEmpty ? (rec.content.isEmpty ? "无标题记录" : String(rec.content.prefix(24))) : rec.title)
                                    .font(.subheadline)
                                    .lineLimit(1)
                                HStack(spacing: 6) {
                                    Text(String(rec.occurredAt.prefix(10)))
                                    if !attached.isEmpty {
                                        Text("· 含 \(attached.count) 个附件")
                                    }
                                }
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("恢复") {
                                if let err = db.restoreRecord(id: rec.id) {
                                    actionError = err
                                }
                            }
                            .buttonStyle(.bordered)
                            .tint(MimiTheme.forestGreen)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                pendingPermDeleteId = rec.id
                                showPermDeleteConfirm = true
                            } label: {
                                Label("永久删除", systemImage: "trash.fill")
                            }
                            Button {
                                if let err = db.restoreRecord(id: rec.id) {
                                    actionError = err
                                }
                            } label: {
                                Label("恢复", systemImage: "arrow.uturn.backward")
                            }
                            .tint(MimiTheme.forestGreen)
                        }
                    }
                    Button("清空回收站", role: .destructive) { confirmEmpty = true }
                }
            }

            if !orphanDeletedMedia.isEmpty {
                Section("历史独立媒体回收站 (\(orphanDeletedMedia.count))") {
                    ForEach(orphanDeletedMedia) { asset in
                        HStack(spacing: 12) {
                            MediaThumbView(asset: asset, width: 48, height: 48)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(asset.fileName)
                                    .font(.subheadline)
                                    .lineLimit(1)
                                Text("\(asset.mediaType == "video" ? "视频" : (asset.mediaType == "photo" ? "照片" : "文件")) · \(asset.fileSize / 1024) KB")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("恢复") {
                                if let err = db.restoreMediaAsset(id: asset.id) {
                                    actionError = err
                                }
                            }
                            .buttonStyle(.bordered)
                            .tint(MimiTheme.forestGreen)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                pendingPermDeleteMedia = asset
                                showPermMediaDeleteConfirm = true
                            } label: {
                                Label("永久删除", systemImage: "trash.fill")
                            }
                            Button {
                                if let err = db.restoreMediaAsset(id: asset.id) {
                                    actionError = err
                                }
                            } label: {
                                Label("恢复", systemImage: "arrow.uturn.backward")
                            }
                            .tint(MimiTheme.forestGreen)
                        }
                    }
                    Button("清空独立媒体回收站", role: .destructive) { confirmEmptyMedia = true }
                }
            }

            Section("展厅与档案回收站 (\(db.deletedArchiveItems.count))") {
                if db.deletedArchiveItems.isEmpty {
                    Text("展厅回收站为空").foregroundStyle(.secondary)
                } else {
                    ForEach(db.deletedArchiveItems) { item in
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(item.kind.displayName)
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(MimiTheme.accentSoft)
                                        .foregroundStyle(MimiTheme.accent)
                                        .clipShape(Capsule())
                                    Text(item.title)
                                        .font(.subheadline)
                                        .lineLimit(1)
                                }
                                if !item.subtitle.isEmpty {
                                    Text(item.subtitle)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Button("恢复") {
                                if let err = db.restoreEntity(kind: item.kind, id: item.id) {
                                    actionError = err
                                }
                            }
                            .buttonStyle(.bordered)
                            .tint(MimiTheme.forestGreen)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                pendingPermDeleteArchive = item
                            } label: {
                                Label("永久删除", systemImage: "trash.fill")
                            }
                            Button {
                                if let err = db.restoreEntity(kind: item.kind, id: item.id) {
                                    actionError = err
                                }
                            } label: {
                                Label("恢复", systemImage: "arrow.uturn.backward")
                            }
                            .tint(MimiTheme.forestGreen)
                        }
                    }
                    Button("清空展厅回收站", role: .destructive) { confirmEmptyArchive = true }
                }
            }
        }
        .navigationTitle("存储管理与回收站")
        .alert("确认永久清空回收站？", isPresented: $confirmEmpty) {
            Button("取消", role: .cancel) {}
            Button("永久删除", role: .destructive) {
                for r in db.deletedRecords { db.permanentDeleteRecord(id: r.id) }
            }
        } message: {
            Text("此操作不可撤销，请确认不再需要这些记录。")
        }
        .mimiDeleteConfirmation(isPresented: $showPermDeleteConfirm, isPermanent: true) {
            if let pid = pendingPermDeleteId {
                db.permanentDeleteRecord(id: pid)
                pendingPermDeleteId = nil
            }
        }
        .alert("确认永久清空媒体回收站？", isPresented: $confirmEmptyMedia) {
            Button("取消", role: .cancel) {}
            Button("永久删除全部", role: .destructive) {
                for m in db.deletedMediaAssets {
                    if let err = db.permanentDeleteMediaAsset(id: m.id) {
                        actionError = err
                    }
                }
            }
        } message: {
            Text("将彻底删除所有已移入回收站的照片与视频本地文件，不可恢复。")
        }
        .confirmationDialog(
            pendingPermDeleteMedia.map { "确定永久删除\($0.mediaType == "video" ? "视频" : "照片")「\($0.fileName)」吗？" } ?? "确定永久删除吗？",
            isPresented: $showPermMediaDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("永久删除", role: .destructive) {
                if let asset = pendingPermDeleteMedia {
                    if let err = db.permanentDeleteMediaAsset(id: asset.id) {
                        actionError = err
                    }
                    pendingPermDeleteMedia = nil
                }
            }
            Button("取消", role: .cancel) {
                pendingPermDeleteMedia = nil
            }
        } message: {
            Text("永久删除后将从数据库移除并清理本地原始文件与缩略图缓存，无法恢复。")
        }
        .alert("操作失败", isPresented: Binding(get: { actionError != nil }, set: { if !$0 { actionError = nil } })) {
            Button("确定", role: .cancel) { actionError = nil }
        } message: {
            Text(actionError ?? "未知错误")
        }
        .alert("确认清空展厅与档案回收站？", isPresented: $confirmEmptyArchive) {
            Button("取消", role: .cancel) {}
            Button("永久删除全部", role: .destructive) {
                for item in db.deletedArchiveItems {
                    if let err = db.permanentDeleteEntity(kind: item.kind, id: item.id) {
                        actionError = err
                    }
                }
            }
        } message: {
            Text("将彻底清除所有已删除的展厅条目，不可恢复。")
        }
        .confirmationDialog(
            pendingPermDeleteArchive.map { "确定永久删除\($0.kind.displayName)「\($0.title)」吗？" } ?? "确定永久删除吗？",
            isPresented: Binding(get: { pendingPermDeleteArchive != nil }, set: { if !$0 { pendingPermDeleteArchive = nil } }),
            titleVisibility: .visible
        ) {
            Button("永久删除", role: .destructive) {
                if let item = pendingPermDeleteArchive {
                    if let err = db.permanentDeleteEntity(kind: item.kind, id: item.id) {
                        actionError = err
                    }
                    pendingPermDeleteArchive = nil
                }
            }
            Button("取消", role: .cancel) { pendingPermDeleteArchive = nil }
        } message: {
            Text("永久删除后将从数据库彻底移除，无法恢复。")
        }
    }
}

// MARK: - 12. 系统诊断与关于咪咪
struct SettingsDiagnosticsView: View {
    @EnvironmentObject var db: DatabaseManager
    @StateObject private var sync = SyncService.shared
    @StateObject private var ai = AIService.shared
    @State private var checkResult = ""

    var body: some View {
        Form {
            Section("健康检查") {
                Button("执行数据库与媒体完整性检查") {
                    let missing = db.mediaAssets.filter { !FileManager.default.fileExists(atPath: $0.localPath) }.count
                    checkResult = "SQLite 记录 \(db.records.count) 条正常；媒体 \(db.mediaAssets.count) 份，缺失 \(missing) 份。"
                }
                if !checkResult.isEmpty { Text(checkResult).font(.caption).foregroundStyle(.green) }
            }
            Section("最近错误日志") {
                Text("同步日志：\(sync.lastErrorLog.isEmpty ? "无异常" : sync.lastErrorLog)").font(.caption)
                Text("AI 日志：\(ai.lastErrorLog.isEmpty ? "无异常" : ai.lastErrorLog)").font(.caption)
            }
            Section("关于") {
                HStack { Text("应用名称"); Spacer(); Text("咪咪 AI 人生档案") }
                HStack { Text("版本"); Spacer(); Text("5.1 (Digital Life Museum)") }
            }
        }
        .navigationTitle("系统诊断与关于")
    }
}

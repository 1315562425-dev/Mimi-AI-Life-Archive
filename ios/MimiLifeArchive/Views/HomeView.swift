import SwiftUI

struct HomeView: View {
    @EnvironmentObject var db: DatabaseManager
    @StateObject private var sync = SyncService.shared
    @Binding var selectedTab: Int

    @State private var cardConfigs: [HomeCardConfig] = HomeView.loadCardConfigs()
    @State private var showCustomize = false
    @State private var showQuickRecord = false
    @State private var quickTitle = ""
    @State private var quickContent = ""
    @State private var aiDailySummary = ""

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour < 12 { return "早安，记录今天的美好" }
        if hour < 18 { return "午安，此刻生活正在发生" }
        return "晚安，整理今日的温暖记忆"
    }

    private var formattedDate: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEEE"
        return f.string(from: Date())
    }

    private var todayStr: String {
        String(DatabaseManager.nowISO().prefix(10))
    }

    private var todayRecords: [LifeRecord] {
        db.records.filter { $0.occurredAt.hasPrefix(todayStr) }
    }

    private var recentEvents: [LifeRecord] {
        db.records.filter { !$0.isPrivate && ($0.recordType == "event" || $0.isFavorite) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 16) {
                    // Hero Header
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(formattedDate)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.secondary)
                            Text(greeting)
                                .font(.title2.bold())
                        }
                        Spacer()
                        Button {
                            withAnimation(.spring()) { showQuickRecord = true }
                        } label: {
                            Image(systemName: "plus")
                                .font(.headline)
                                .foregroundStyle(.white)
                                .frame(width: 40, height: 40)
                                .background(MimiTheme.accent)
                                .clipShape(Circle())
                        }
                    }
                    .padding(.top, 4)

                    // Customizable Cards
                    ForEach(cardConfigs.filter(\.visible)) { cfg in
                        cardView(for: cfg.id)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(MimiTheme.pageBackground)
            .navigationTitle("今日驾驶舱")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showCustomize = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                }
            }
            .sheet(isPresented: $showCustomize) {
                CustomizeHomeCardsSheet(configs: $cardConfigs) {
                    Self.saveCardConfigs(cardConfigs)
                }
            }
            .sheet(isPresented: $showQuickRecord) {
                NavigationStack {
                    Form {
                        TextField("标题（可选）", text: $quickTitle)
                        TextEditor(text: $quickContent)
                            .frame(minHeight: 120)
                    }
                    .navigationTitle("快速记录")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("取消") { showQuickRecord = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("保存") {
                                db.addRecord(type: .text, title: quickTitle, content: quickContent, location: LocationManager.shared.currentLocationName, latitude: LocationManager.shared.latitude, longitude: LocationManager.shared.longitude, category: "日常", mood: "")
                                quickTitle = ""; quickContent = ""
                                showQuickRecord = false
                            }
                            .disabled(quickContent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func cardView(for id: HomeCardID) -> some View {
        switch id {
        case .overview:
            VStack(spacing: 12) {
                MimiSectionHeader(title: "今日生活概览", systemImage: "sun.max.fill", actionTitle: "记录中心") {
                    selectedTab = 1
                }
                HStack(spacing: 12) {
                    MimiStatTile(title: "今日记录", value: "\(todayRecords.count)", systemImage: "doc.text.fill", tint: MimiTheme.accent)
                    MimiStatTile(title: "待办事项", value: "\(db.tasks.filter { $0.status != "done" }.count)", systemImage: "checkmark.circle.fill", tint: .blue)
                    MimiStatTile(title: "照片媒体", value: "\(db.mediaCount)", systemImage: "photo.fill", tint: MimiTheme.warmAmber)
                }
            }

        case .health:
            MimiCard {
                VStack(alignment: .leading, spacing: 12) {
                    MimiSectionHeader(title: "今日健康概况", systemImage: "heart.fill", actionTitle: "健康中心") {
                        selectedTab = 3
                    }
                    HStack {
                        HealthMetricPill(label: "体重", metric: db.healthMetrics.first { $0.metricType == "weight" }, defaultUnit: "kg")
                        Spacer()
                        HealthMetricPill(label: "睡眠", metric: db.healthMetrics.first { $0.metricType == "sleep" }, defaultUnit: "h")
                        Spacer()
                        HealthMetricPill(label: "运动", metric: db.healthMetrics.first { $0.metricType == "exercise" }, defaultUnit: "min")
                    }
                }
            }

        case .media:
            MimiCard {
                VStack(alignment: .leading, spacing: 12) {
                    MimiSectionHeader(title: "最近照片与视频", systemImage: "photo.on.rectangle.angled", actionTitle: "全部媒体") {
                        selectedTab = 3
                    }
                    if db.mediaAssets.isEmpty {
                        Text("暂无媒体附件，在「记录」页拍摄或导入照片后将在此展示。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(db.mediaAssets.prefix(8)) { asset in
                                    MediaThumbView(asset: asset)
                                }
                            }
                        }
                    }
                }
            }

        case .tasks:
            MimiCard {
                VStack(alignment: .leading, spacing: 10) {
                    MimiSectionHeader(title: "今日待办与提醒", systemImage: "checklist", actionTitle: "管理") {
                        selectedTab = 3
                    }
                    let pending = db.tasks.filter { $0.status != "done" }
                    if pending.isEmpty {
                        Text("今日暂无待办事项，保持轻松节奏。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(pending.prefix(4)) { task in
                            HStack {
                                Button {
                                    db.toggleTask(id: task.id, currentStatus: task.status)
                                } label: {
                                    Image(systemName: "circle")
                                        .foregroundStyle(MimiTheme.accent)
                                }
                                Text(task.title).font(.subheadline)
                                Spacer()
                            }
                        }
                    }
                }
            }

        case .aiSummary:
            MimiCard {
                VStack(alignment: .leading, spacing: 10) {
                    MimiSectionHeader(title: "AI 每日生活总结", systemImage: "sparkles", actionTitle: "AI 人生") {
                        selectedTab = 2
                    }
                    if aiDailySummary.isEmpty {
                        Text("点击下方按钮，基于本地真实记录生成今日总结（离线可用）。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Button("生成今日总结") {
                            Task {
                                aiDailySummary = await AIService.shared.generatePeriodSummary(period: "今日", db: db)
                            }
                        }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(MimiTheme.accent)
                    } else {
                        Text(aiDailySummary)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                    }
                }
            }

        case .recentRecords:
            MimiCard {
                VStack(alignment: .leading, spacing: 12) {
                    MimiSectionHeader(title: "最近生活记录", systemImage: "clock.arrow.circlepath", actionTitle: "时间线") {
                        selectedTab = 1
                    }
                    if db.records.isEmpty {
                        Text("还没有人生记录，点击右上角「+」开始记录。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(db.records.prefix(4)) { rec in
                            NavigationLink {
                                RecordDetailView(record: rec)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(rec.title.isEmpty ? "无标题记录" : rec.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                        Text(rec.content)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Text(String(rec.occurredAt.prefix(10)))
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                            if rec.id != db.records.prefix(4).last?.id { Divider() }
                        }
                    }
                }
            }

        case .events:
            MimiCard {
                VStack(alignment: .leading, spacing: 10) {
                    MimiSectionHeader(title: "近期重要事件", systemImage: "star.fill", actionTitle: "博物馆") {
                        selectedTab = 3
                    }
                    if recentEvents.isEmpty {
                        Text("收藏记录或标记为「事件」后将在此呈现。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(recentEvents.prefix(3)) { ev in
                            HStack {
                                Image(systemName: "sparkle")
                                    .foregroundStyle(MimiTheme.warmAmber)
                                Text(ev.title.isEmpty ? "重要时刻" : ev.title)
                                    .font(.subheadline)
                                Spacer()
                                Text(String(ev.occurredAt.prefix(10)))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

        case .systemStatus:
            MimiCard {
                VStack(alignment: .leading, spacing: 10) {
                    MimiSectionHeader(title: "本地数据与同步状态", systemImage: "externaldrive.fill.badge.checkmark", actionTitle: "设置") {
                        selectedTab = 4
                    }
                    HStack {
                        MimiStatusPill(text: "本地 SQLite 正常 (\(db.records.count)条)", isPositive: true)
                        Spacer()
                        MimiStatusPill(text: sync.syncToken.isEmpty ? "离线独立运行" : "已配对同步", isPositive: !sync.syncToken.isEmpty)
                    }
                    Text(sync.statusText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    static func loadCardConfigs() -> [HomeCardConfig] {
        if let data = UserDefaults.standard.data(forKey: "mimi_home_cards_v2"),
           let decoded = try? JSONDecoder().decode([HomeCardConfig].self, from: data),
           !decoded.isEmpty {
            return decoded
        }
        return HomeCardID.allCases.map { HomeCardConfig(id: $0, visible: true) }
    }

    static func saveCardConfigs(_ configs: [HomeCardConfig]) {
        if let data = try? JSONEncoder().encode(configs) {
            UserDefaults.standard.set(data, forKey: "mimi_home_cards_v2")
        }
    }
}

struct HealthMetricPill: View {
    let label: String
    let metric: HealthMetric?
    let defaultUnit: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(metric != nil ? "\(String(format: "%.1f", metric!.valueNum)) \(metric!.unit.isEmpty ? defaultUnit : metric!.unit)" : "--")
                .font(.headline.monospacedDigit())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct MediaThumbView: View {
    let asset: MediaAsset
    var body: some View {
        Group {
            if let uiImage = UIImage(contentsOfFile: asset.localPath) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Color(uiColor: .tertiarySystemFill)
                    Image(systemName: asset.mediaType == "video" ? "video.fill" : "doc.fill")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: 82, height: 82)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct CustomizeHomeCardsSheet: View {
    @Binding var configs: [HomeCardConfig]
    var onSave: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach($configs) { $item in
                    Toggle(item.id.title, isOn: $item.visible)
                }
                .onMove { from, to in
                    configs.move(fromOffsets: from, toOffset: to)
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("自定义首页卡片")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        onSave()
                        dismiss()
                    }
                }
            }
        }
    }
}

import SwiftUI

struct HomeView: View {
    @EnvironmentObject var db: DatabaseManager
    @StateObject private var sync = SyncService.shared
    @Binding var selectedTab: Int

    @State private var cardConfigs: [HomeCardConfig] = HomeView.loadCardConfigs()
    @State private var showCustomize = false
    @State private var showCoverPicker = false
    @State private var showQuickRecord = false
    @State private var quickTitle = ""
    @State private var quickContent = ""
    @State private var aiDailySummary = ""
    @State private var loadingAI = false

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour < 12 { return "早安，新的一天" }
        if hour < 18 { return "午安，此刻生活" }
        return "晚安，今日回响"
    }

    private var formattedDate: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月d日 · EEEE"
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
            ScrollView(showsIndicators: false) {
                VStack(spacing: MimiTheme.sectionSpacing) {
                    // Top Editorial Greeting & Toolbar
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(formattedDate)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .textCase(.uppercase)
                            Text(greeting)
                                .font(.system(size: 28, weight: .bold, design: .rounded))
                        }
                        Spacer()
                        HStack(spacing: 10) {
                            Button { showCustomize = true } label: {
                                Image(systemName: "slider.horizontal.3")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .frame(width: 38, height: 38)
                                    .background(MimiTheme.cardBackground)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(MimiPressStyle())

                            Button {
                                withAnimation(.spring()) { showQuickRecord = true }
                            } label: {
                                Image(systemName: "plus")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                    .frame(width: 38, height: 38)
                                    .background(MimiTheme.accent)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(MimiPressStyle())
                        }
                    }
                    .padding(.top, 8)

                    // Large Hero Visual Area
                    heroVisualCard

                    // Customizable Sections
                    ForEach(cardConfigs.filter(\.visible)) { cfg in
                        cardView(for: cfg.id)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 28)
            }
            .background(MimiTheme.pageBackground)
            .refreshable { db.reloadAll() }
            .navigationBarHidden(true)
            .sheet(isPresented: $showCustomize) {
                CustomizeHomeCardsSheet(configs: $cardConfigs) {
                    Self.saveCardConfigs(cardConfigs)
                }
            }
            .sheet(isPresented: $showCoverPicker) {
                DailyCoverPickerSheet()
            }
            .sheet(isPresented: $showQuickRecord) {
                quickRecordSheet
            }
        }
    }

    private var heroVisualCard: some View {
        let customPath = db.todayCover?.mediaPath ?? ""
        let customImg = !customPath.isEmpty ? UIImage(contentsOfFile: customPath) : nil
        let featuredPhoto = db.mediaAssets.first { $0.mediaType == "photo" && UIImage(contentsOfFile: $0.localPath) != nil }
        let latestRecord = db.records.first { !$0.isPrivate }
        let displayTitle = (db.todayCover?.customTitle.isEmpty == false ? db.todayCover!.customTitle : nil)
            ?? (latestRecord?.title.isEmpty == false ? latestRecord!.title : "记录每一刻真实的生活")

        return ZStack(alignment: .bottomLeading) {
            if let uiImg = customImg ?? (featuredPhoto != nil ? UIImage(contentsOfFile: featuredPhoto!.localPath) : nil) {
                Image(uiImage: uiImg)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 220)
                    .clipped()
                    .overlay(
                        LinearGradient(
                            colors: [.clear, Color.black.opacity(0.72)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            } else {
                LinearGradient(
                    colors: [MimiTheme.accent, Color(red: 0.07, green: 0.22, blue: 0.19)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .frame(height: 200)
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 72, weight: .ultraLight))
                        .foregroundStyle(.white.opacity(0.14))
                        .padding(20)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    HStack(spacing: 6) {
                        Image(systemName: "bookmark.fill").font(.caption2)
                        Text(customImg != nil || featuredPhoto != nil ? "今日精选封面" : "个人数字人生档案")
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(.white.opacity(0.85))
                    Spacer()
                    Button { showCoverPicker = true } label: {
                        Image(systemName: "photo.badge.plus")
                            .font(.caption)
                            .padding(6)
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                    }
                }

                Text(displayTitle)
                    .font(.title3.bold())
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Text(latestRecord?.content.isEmpty == false ? String(latestRecord!.content.prefix(54)) : "轻触右上角「+」，留下今天的第一段文字或照片。")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.82))
                    .lineLimit(2)
            }
            .padding(20)
        }
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: MimiTheme.heroCorner, style: .continuous))
        .shadow(color: Color.black.opacity(0.10), radius: 14, x: 0, y: 6)
        .onTapGesture {
            selectedTab = 1
        }
    }

    @ViewBuilder
    private func cardView(for id: HomeCardID) -> some View {
        switch id {
        case .overview:
            VStack(spacing: 12) {
                MimiSectionHeader(title: "今日生活摘要", systemImage: "chart.bar.fill", actionTitle: "记录") {
                    selectedTab = 1
                }
                HStack(spacing: 12) {
                    MimiStatTile(title: "今日记录", value: "\(todayRecords.count)", systemImage: "doc.text.fill", tint: MimiTheme.accent)
                    MimiStatTile(title: "待办事项", value: "\(db.tasks.filter { $0.status != "done" }.count)", systemImage: "checkmark.circle.fill", tint: MimiTheme.cobalt)
                    MimiStatTile(title: "照片媒体", value: "\(db.mediaCount)", systemImage: "photo.fill", tint: MimiTheme.warmAmber)
                }
            }

        case .media:
            VStack(alignment: .leading, spacing: 12) {
                MimiSectionHeader(title: "记忆画廊", subtitle: "横向浏览最近保存的照片与片段", systemImage: "photo.stack.fill", actionTitle: "博物馆") {
                    selectedTab = 3
                }
                if db.mediaAssets.isEmpty {
                    MimiCard {
                        MimiEmptyState(systemImage: "photo.on.rectangle.angled", title: "暂无照片记忆", subtitle: "在记录中心拍摄或导入照片后，将以优雅画廊形式呈现。", actionTitle: "去记录") {
                            selectedTab = 1
                        }
                    }
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(Array(db.mediaAssets.prefix(10).enumerated()), id: \.element.id) { idx, asset in
                                VStack(alignment: .leading, spacing: 6) {
                                    MediaThumbView(asset: asset, width: idx % 2 == 0 ? 150 : 118, height: 130)
                                    Text(String(asset.createdAt.prefix(10)))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }

        case .aiSummary:
            MimiCard(style: .tinted) {
                VStack(alignment: .leading, spacing: 10) {
                    MimiSectionHeader(title: "AI 每日寄语", systemImage: "quote.opening", actionTitle: "对话") {
                        selectedTab = 2
                    }
                    if loadingAI {
                        MimiLoadingView(message: "正在回顾今日记录...")
                    } else if aiDailySummary.isEmpty {
                        Text("“生活不是匆匆流逝的日程，而是值得被温柔整理与回望的记忆。”")
                            .font(.subheadline.italic())
                            .foregroundStyle(.primary)
                        MimiButton(title: "生成今日生活摘要", systemImage: "sparkles", variant: .secondary) {
                            Task {
                                loadingAI = true
                                aiDailySummary = await AIService.shared.generatePeriodSummary(period: "今日", db: db)
                                loadingAI = false
                            }
                        }
                    } else {
                        Text(aiDailySummary)
                            .font(.subheadline)
                            .lineSpacing(4)
                    }
                }
            }

        case .recentRecords:
            VStack(alignment: .leading, spacing: 12) {
                MimiSectionHeader(title: "最近人生片段", systemImage: "clock.arrow.circlepath", actionTitle: "全部") {
                    selectedTab = 1
                }
                if db.records.isEmpty {
                    MimiCard {
                        MimiEmptyState(systemImage: "square.and.pencil", title: "开启第一页人生档案", subtitle: "文字、照片、语音与地点都会安全保存在本地。", actionTitle: "写一条") {
                            showQuickRecord = true
                        }
                    }
                } else {
                    MimiCard(padding: 0) {
                        VStack(spacing: 0) {
                            ForEach(Array(db.records.prefix(4).enumerated()), id: \.element.id) { idx, rec in
                                NavigationLink {
                                    RecordDetailView(record: rec)
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: RecordType(rawValue: rec.recordType)?.systemImage ?? "doc.text")
                                            .font(.subheadline)
                                            .foregroundStyle(MimiTheme.accent)
                                            .frame(width: 34, height: 34)
                                            .background(MimiTheme.accentSoft)
                                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(rec.title.isEmpty ? "无标题片段" : rec.title)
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
                                    .padding(14)
                                }
                                if idx < min(db.records.count, 4) - 1 {
                                    Divider().padding(.leading, 60)
                                }
                            }
                        }
                    }
                }
            }

        case .health:
            MimiCard {
                VStack(alignment: .leading, spacing: 12) {
                    MimiSectionHeader(title: "今日健康状态", systemImage: "heart.fill", actionTitle: "健康中心") {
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

        case .tasks:
            MimiCard {
                VStack(alignment: .leading, spacing: 10) {
                    MimiSectionHeader(title: "今日待办与提醒", systemImage: "checklist", actionTitle: "管家") {
                        selectedTab = 3
                    }
                    let pending = db.tasks.filter { $0.status != "done" }
                    if pending.isEmpty {
                        Text("今日暂无待办事项，保持从容节奏。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(pending.prefix(4)) { task in
                            HStack(spacing: 10) {
                                Button {
                                    withAnimation(.spring()) { db.toggleTask(id: task.id, currentStatus: task.status) }
                                } label: {
                                    Image(systemName: "circle")
                                        .font(.title3)
                                        .foregroundStyle(MimiTheme.accent)
                                }
                                Text(task.title).font(.subheadline)
                                Spacer()
                            }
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
                                    .font(.subheadline.weight(.medium))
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
                    MimiSectionHeader(title: "本地档案与同步", systemImage: "externaldrive.fill.badge.checkmark", actionTitle: "我的") {
                        selectedTab = 4
                    }
                    HStack {
                        MimiStatusPill(text: "本地 SQLite 正常 (\(db.records.count)条)", isPositive: true)
                        Spacer()
                        MimiStatusPill(text: sync.syncToken.isEmpty ? "离线独立运行" : "已配对同步", isPositive: !sync.syncToken.isEmpty)
                    }
                }
            }
        }
    }

    private var quickRecordSheet: some View {
        NavigationStack {
            VStack(spacing: 16) {
                MimiInput(placeholder: "给这段记忆起个标题（可选）", text: $quickTitle, systemImage: "textformat")
                TextEditor(text: $quickContent)
                    .padding(10)
                    .background(MimiTheme.elevatedSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .frame(minHeight: 160)
                MimiButton(
                    title: "保存到本地档案",
                    systemImage: "checkmark.circle.fill",
                    isDisabled: quickContent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ) {
                    db.addRecord(
                        type: .text,
                        title: quickTitle,
                        content: quickContent,
                        location: LocationManager.shared.currentLocationName,
                        latitude: LocationManager.shared.latitude,
                        longitude: LocationManager.shared.longitude,
                        category: "日常",
                        mood: ""
                    )
                    quickTitle = ""; quickContent = ""
                    showQuickRecord = false
                }
                Spacer()
            }
            .padding(20)
            .navigationTitle("快速记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { showQuickRecord = false }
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
        if let data = JSONEncoder().encodeOrNil(configs) {
            UserDefaults.standard.set(data, forKey: "mimi_home_cards_v2")
        }
    }
}

private extension JSONEncoder {
    func encodeOrNil<T: Encodable>(_ value: T) -> Data? {
        try? encode(value)
    }
}

struct HealthMetricPill: View {
    let label: String
    let metric: HealthMetric?
    let defaultUnit: String
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(metric != nil ? "\(String(format: "%.1f", metric!.valueNum)) \(metric!.unit.isEmpty ? defaultUnit : metric!.unit)" : "--")
                .font(.headline.monospacedDigit())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct MediaThumbView: View {
    let asset: MediaAsset
    var width: CGFloat = 100
    var height: CGFloat = 100

    var body: some View {
        Group {
            if let uiImage = UIImage(contentsOfFile: asset.localPath) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    MimiTheme.elevatedSurface
                    Image(systemName: asset.mediaType == "video" ? "video.fill" : "doc.fill")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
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

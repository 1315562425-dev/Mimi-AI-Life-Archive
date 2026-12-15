import SwiftUI

struct HomeView: View {
    @EnvironmentObject var db: DatabaseManager
    @EnvironmentObject var settings: SettingsStore
    @Binding var selectedTab: Int

    @State private var cardConfigs: [HomeCardConfig] = HomeView.loadCardConfigs()
    @State private var showCustomize = false
    @State private var showCoverPicker = false
    @State private var showQuickRecord = false
    @State private var quickTitle = ""
    @State private var quickContent = ""
    @State private var aiDailySummary = ""
    @State private var loadingAI = false

    private var dayNumber: String {
        let f = DateFormatter(); f.dateFormat = "dd"
        return f.string(from: Date())
    }

    private var monthWeekday: String {
        let f = DateFormatter(); f.locale = Locale(identifier: "zh_CN"); f.dateFormat = "yyyy年M月 · EEEE"
        return f.string(from: Date())
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        let name = settings.nickname
        if hour < 12 { return "早安，\(name)" }
        if hour < 18 { return "午安，\(name)" }
        return "晚安，\(name)"
    }

    private var todayStr: String { String(DatabaseManager.nowISO().prefix(10)) }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 26) {
                    // Magazine Masthead: Oversized Date + Personalized Greeting
                    HStack(alignment: .top) {
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(dayNumber)
                                .font(.system(size: 52, weight: .bold, design: .serif))
                                .foregroundStyle(settings.visualTheme.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(monthWeekday)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Text(greeting)
                                    .font(.title2.bold())
                            }
                        }
                        Spacer()
                        HStack(spacing: 10) {
                            Button { showCustomize = true } label: {
                                Image(systemName: "slider.horizontal.3")
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                                    .frame(width: 36, height: 36)
                                    .background(settings.visualTheme.cardBackground)
                                    .clipShape(Circle())
                            }
                            Button { showQuickRecord = true } label: {
                                Image(systemName: "plus")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                    .frame(width: 36, height: 36)
                                    .background(settings.visualTheme.accentColor)
                                    .clipShape(Circle())
                            }
                        }
                    }
                    .padding(.top, 8)

                    // Full-Bleed Magazine Cover Story
                    magazineCoverView

                    // Customizable Magazine Sections (Varied Layouts, No Card Grid Spam)
                    ForEach(cardConfigs.filter(\.visible)) { cfg in
                        magazineSection(for: cfg.id)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .background(settings.visualTheme.pageBackground)
            .refreshable { db.reloadAll() }
            .navigationBarHidden(true)
            .sheet(isPresented: $showCustomize) {
                CustomizeHomeCardsSheet(configs: $cardConfigs) { Self.saveCardConfigs(cardConfigs) }
            }
            .sheet(isPresented: $showCoverPicker) { DailyCoverPickerSheet() }
            .sheet(isPresented: $showQuickRecord) { quickRecordSheet }
        }
    }

    private var magazineCoverView: some View {
        let customPath = db.todayCover?.mediaPath ?? ""
        let customImg = !customPath.isEmpty ? UIImage(contentsOfFile: customPath) : nil
        let featuredPhoto = db.mediaAssets.first { $0.mediaType == "photo" && UIImage(contentsOfFile: $0.localPath) != nil }
        let latestRecord = db.records.first { !$0.isPrivate }
        let coverTitle = (db.todayCover?.customTitle.isEmpty == false ? db.todayCover!.customTitle : nil)
            ?? (latestRecord?.title.isEmpty == false ? latestRecord!.title : "今日生活故事")

        return ZStack(alignment: .bottomLeading) {
            if let uiImg = customImg ?? (featuredPhoto != nil ? UIImage(contentsOfFile: featuredPhoto!.localPath) : nil) {
                Image(uiImage: uiImg)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 300)
                    .clipped()
                    .overlay(
                        LinearGradient(colors: [.clear, Color.black.opacity(0.78)], startPoint: .center, endPoint: .bottom)
                    )
            } else {
                LinearGradient(
                    colors: [settings.visualTheme.accentColor, Color.black.opacity(0.85)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .frame(height: 260)
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "book.closed.fill")
                        .font(.system(size: 84, weight: .ultraLight))
                        .foregroundStyle(.white.opacity(0.12))
                        .padding(24)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("ISSUE · \(todayStr)")
                        .font(.caption2.bold())
                        .tracking(1.6)
                        .foregroundStyle(.white.opacity(0.8))
                    Spacer()
                    Button { showCoverPicker = true } label: {
                        Label("更换封面", systemImage: "photo")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(.ultraThinMaterial)
                            .clipShape(Capsule())
                    }
                }
                Text(coverTitle)
                    .font(.system(size: 24, weight: .bold, design: .serif))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(latestRecord?.content.isEmpty == false ? String(latestRecord!.content.prefix(65)) : "点击右上角「+」，开启今天的生活篇章。")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(2)
            }
            .padding(22)
        }
        .clipShape(RoundedRectangle(cornerRadius: MimiTheme.heroCorner, style: .continuous))
        .shadow(color: Color.black.opacity(0.14), radius: 18, x: 0, y: 8)
        .onTapGesture { selectedTab = 1 }
    }

    @ViewBuilder
    private func magazineSection(for id: HomeCardID) -> some View {
        switch id {
        case .aiSummary:
            // Editorial Pull-Quote (No White Box)
            HStack(alignment: .top, spacing: 14) {
                Rectangle()
                    .fill(settings.visualTheme.accentColor)
                    .frame(width: 3)
                VStack(alignment: .leading, spacing: 8) {
                    Text("AI 每日寄语")
                        .font(.caption.bold())
                        .tracking(1.2)
                        .foregroundStyle(settings.visualTheme.accentColor)
                    if loadingAI {
                        MimiLoadingView(message: "正在回顾今日记录...")
                    } else if aiDailySummary.isEmpty {
                        Text("“每一段被认真留下的日常，都会在未来的某一天闪闪发光。”")
                            .font(.body.italic())
                            .lineSpacing(5)
                        Button("生成今日生活总结 →") {
                            Task {
                                loadingAI = true
                                aiDailySummary = await AIService.shared.generatePeriodSummary(period: "今日", db: db)
                                loadingAI = false
                            }
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(settings.visualTheme.accentColor)
                    } else {
                        Text(aiDailySummary)
                            .font(.subheadline)
                            .lineSpacing(5)
                    }
                }
            }
            .padding(.vertical, 4)

        case .media:
            VStack(alignment: .leading, spacing: 12) {
                MimiSectionHeader(title: "最近照片与视频", systemImage: "film", actionTitle: "博物馆") {
                    selectedTab = 1
                }
                if db.mediaAssets.isEmpty {
                    Text("暂无照片媒体，在「记录」页拍摄或导入后将在此呈现。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(Array(db.mediaAssets.prefix(10).enumerated()), id: \.element.id) { idx, asset in
                                VStack(alignment: .leading, spacing: 6) {
                                    MediaThumbView(asset: asset, width: idx % 2 == 0 ? 164 : 124, height: 145)
                                    Text(String(asset.createdAt.prefix(10)))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }

        case .recentRecords:
            // Borderless Editorial Feed with Hairline Dividers
            VStack(alignment: .leading, spacing: 12) {
                MimiSectionHeader(title: "人生动态时间线", systemImage: "text.alignleft", actionTitle: "全部") {
                    selectedTab = 1
                }
                if db.records.isEmpty {
                    MimiEmptyState(systemImage: "square.and.pencil", title: "还没有人生片段", subtitle: "写下今天的第一段文字或拍一张照片。", actionTitle: "写一条") {
                        showQuickRecord = true
                    }
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(db.records.prefix(5).enumerated()), id: \.element.id) { idx, rec in
                            NavigationLink {
                                RecordDetailView(record: rec)
                            } label: {
                                HStack(alignment: .top, spacing: 12) {
                                    Text(String(rec.occurredAt.dropFirst(5).prefix(5)))
                                        .font(.caption.monospacedDigit().weight(.semibold))
                                        .foregroundStyle(settings.visualTheme.accentColor)
                                        .frame(width: 44, alignment: .leading)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(rec.title.isEmpty ? rec.category : rec.title)
                                            .font(.headline)
                                            .foregroundStyle(.primary)
                                        Text(rec.content)
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(2)
                                    }
                                    Spacer()
                                }
                                .padding(.vertical, 12)
                            }
                            if idx < min(db.records.count, 5) - 1 { Divider() }
                        }
                    }
                }
            }

        case .events:
            let mmdd = String(todayStr.dropFirst(5))
            let onThisDay = db.records.filter { !$0.isPrivate && $0.occurredAt.dropFirst(5).hasPrefix(mmdd) && !$0.occurredAt.hasPrefix(todayStr) }
            VStack(alignment: .leading, spacing: 12) {
                MimiSectionHeader(title: "往年今日与纪念日", systemImage: "calendar.badge.clock")
                if let nextAnn = db.anniversaries.first {
                    MimiCard(style: .tinted, padding: 14) {
                        HStack {
                            Label(nextAnn.title, systemImage: "gift.fill").font(.subheadline.bold())
                            Spacer()
                            Text("还有 \(nextAnn.daysRemaining) 天").font(.caption.bold()).foregroundStyle(settings.visualTheme.accentColor)
                        }
                    }
                }
                if onThisDay.isEmpty && db.anniversaries.isEmpty {
                    Text("往年今日暂无记录，时间会为你积累这份回忆。").font(.caption).foregroundStyle(.secondary)
                } else {
                    ForEach(onThisDay.prefix(2)) { r in
                        NavigationLink { RecordDetailView(record: r) } label: {
                            HStack {
                                Text("\(String(r.occurredAt.prefix(4)))年").font(.caption.bold()).foregroundStyle(settings.visualTheme.accentColor)
                                Text(r.title.isEmpty ? r.content : r.title).font(.subheadline).foregroundStyle(.primary).lineLimit(1)
                                Spacer()
                            }
                        }
                    }
                }
            }

        case .tasks:
            let pending = db.tasks.filter { $0.status != "done" }
            VStack(alignment: .leading, spacing: 10) {
                MimiSectionHeader(title: "今日待办与目标", systemImage: "checkmark.circle", actionTitle: "展厅") {
                    selectedTab = 3
                }
                if pending.isEmpty {
                    Text("今日暂无待办事项。").font(.subheadline).foregroundStyle(.secondary)
                } else {
                    ForEach(pending.prefix(4)) { task in
                        HStack(spacing: 10) {
                            Button {
                                withAnimation(.spring()) { db.toggleTask(id: task.id, currentStatus: task.status) }
                            } label: {
                                Image(systemName: "circle").font(.title3).foregroundStyle(settings.visualTheme.accentColor)
                            }
                            Text(task.title).font(.subheadline)
                            Spacer()
                        }
                    }
                }
            }

        case .health:
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("健康生活摘要").font(.subheadline.bold())
                    Text("体重、睡眠与运动实时记录").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                HealthMetricPill(label: "体重", metric: db.healthMetrics.first { $0.metricType == "weight" }, defaultUnit: "kg")
            }
            .padding(.vertical, 6)

        case .overview, .systemStatus:
            HStack {
                Text("今日记录 \(db.records.filter { $0.occurredAt.hasPrefix(todayStr) }.count) 条 · 累计 \(db.records.count) 条 · 媒体 \(db.mediaCount) 份")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                MimiStatusPill(text: "本地 SQLite", isPositive: true)
            }
        }
    }

    private var quickRecordSheet: some View {
        NavigationStack {
            VStack(spacing: 16) {
                MimiInput(placeholder: "标题（可选）", text: $quickTitle, systemImage: "textformat")
                TextEditor(text: $quickContent)
                    .padding(10)
                    .background(settings.visualTheme.elevatedSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .frame(minHeight: 160)
                MimiButton(
                    title: "保存到人生档案",
                    systemImage: "checkmark.circle.fill",
                    isDisabled: quickContent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ) {
                    db.addRecord(
                        type: .text, title: quickTitle, content: quickContent,
                        location: LocationManager.shared.currentLocationName,
                        latitude: LocationManager.shared.latitude, longitude: LocationManager.shared.longitude,
                        category: "日常", mood: ""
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
                ToolbarItem(placement: .cancellationAction) { Button("取消") { showQuickRecord = false } }
            }
        }
    }

    static func loadCardConfigs() -> [HomeCardConfig] {
        if let data = UserDefaults.standard.data(forKey: "mimi_home_cards_v5"),
           let decoded = try? JSONDecoder().decode([HomeCardConfig].self, from: data),
           !decoded.isEmpty {
            return decoded
        }
        let defaultOrder: [HomeCardID] = [.aiSummary, .media, .recentRecords, .events, .tasks, .health, .overview]
        return defaultOrder.map { HomeCardConfig(id: $0, visible: true) }
    }

    static func saveCardConfigs(_ configs: [HomeCardConfig]) {
        if let data = try? JSONEncoder().encode(configs) {
            UserDefaults.standard.set(data, forKey: "mimi_home_cards_v5")
        }
    }
}

struct HealthMetricPill: View {
    let label: String
    let metric: HealthMetric?
    let defaultUnit: String
    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text(metric != nil ? "\(String(format: "%.1f", metric!.valueNum)) \(metric!.unit.isEmpty ? defaultUnit : metric!.unit)" : "--")
                .font(.headline.monospacedDigit())
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
    }
}

struct MediaThumbView: View {
    @ObservedObject private var settings = SettingsStore.shared
    let asset: MediaAsset
    var width: CGFloat = 100
    var height: CGFloat = 100

    var body: some View {
        Group {
            if let uiImage = UIImage(contentsOfFile: asset.localPath) {
                Image(uiImage: uiImage).resizable().scaledToFill()
            } else {
                ZStack {
                    settings.visualTheme.elevatedSurface
                    Image(systemName: asset.mediaType == "video" ? "video.fill" : "doc.fill")
                        .font(.title3).foregroundStyle(.secondary)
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
                ForEach($configs) { $item in Toggle(item.id.title, isOn: $item.visible) }
                    .onMove { from, to in configs.move(fromOffsets: from, toOffset: to) }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("自定义杂志板块")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { onSave(); dismiss() }
                }
            }
        }
    }
}

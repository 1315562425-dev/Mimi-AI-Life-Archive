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
                VStack(alignment: .leading, spacing: 16) {
                    // Safe-Area Aware Editorial Masthead
                    HStack(alignment: .center) {
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(dayNumber)
                                .font(.system(size: 48, weight: .bold, design: .rounded))
                                .foregroundStyle(settings.visualTheme.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(monthWeekday)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Text(greeting)
                                    .font(.title2.bold())
                                    .tracking(-0.5)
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
                                    .shadow(color: MimiTheme.cardShadow, radius: 6, x: 0, y: 2)
                            }
                            Button { showQuickRecord = true } label: {
                                Image(systemName: "plus")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                    .frame(width: 36, height: 36)
                                    .background(settings.visualTheme.accentColor)
                                    .clipShape(Circle())
                                    .shadow(color: settings.visualTheme.accentColor.opacity(0.25), radius: 8, x: 0, y: 3)
                            }
                        }
                    }
                    .padding(.top, 8)

                    // Magazine Cover Banner (Safe-Area Respected + Top-Right Frosted '+' Button)
                    magazineCoverView

                    // Customizable Pure-White Soft UI Cards
                    ForEach(cardConfigs.filter(\.visible)) { cfg in
                        magazineSection(for: cfg.id)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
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
                    .frame(height: 250)
                    .clipped()
            } else {
                LinearGradient(
                    colors: [Color(red: 22/255, green: 59/255, blue: 45/255), Color(red: 44/255, green: 94/255, blue: 74/255)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .frame(height: 230)
            }

            // Smooth dark gradient scrim at bottom
            LinearGradient(
                colors: [.clear, Color.black.opacity(0.68)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 8) {
                // Top row inside banner: Issue badge + Frosted translucent '+' button
                HStack {
                    Button { showCoverPicker = true } label: {
                        Label("更换封面", systemImage: "photo")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(.ultraThinMaterial)
                            .clipShape(Capsule())
                    }
                    Spacer()
                    Button { showQuickRecord = true } label: {
                        Image(systemName: "plus")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                    }
                }
                Spacer()
                Text("ISSUE · \(todayStr)")
                    .font(.caption2.bold())
                    .tracking(1.4)
                    .foregroundStyle(.white.opacity(0.8))
                Text(coverTitle)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(latestRecord?.content.isEmpty == false ? String(latestRecord!.content.prefix(60)) : "点击右上角「+」，开启今天的生活篇章。")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(2)
            }
            .padding(18)
        }
        .frame(height: 230)
        .clipShape(RoundedRectangle(cornerRadius: MimiTheme.cardCorner, style: .continuous))
        .shadow(color: MimiTheme.cardShadow, radius: 14, x: 0, y: 6)
        .onTapGesture { selectedTab = 1 }
    }

    @ViewBuilder
    private func magazineSection(for id: HomeCardID) -> some View {
        switch id {
        case .aiSummary:
            // Pure White Card + Left 3px Green Line + Pale Gold "AI 灵感" Badge + #EBF2EE Micro Button
            MimiCard(padding: 18) {
                HStack(alignment: .top, spacing: 14) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(settings.visualTheme.accentColor)
                        .frame(width: 3)

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("AI 每日寄语")
                                .font(.subheadline.bold())
                            Spacer()
                            Text("AI 灵感")
                                .font(.caption2.bold())
                                .foregroundStyle(MimiTheme.warmAmber)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(MimiTheme.warmAmber.opacity(0.14))
                                .clipShape(Capsule())
                        }

                        if loadingAI {
                            MimiLoadingView(message: "正在回顾今日记录...")
                        } else if aiDailySummary.isEmpty {
                            Text("“每一段被认真留下的日常，都会在未来的某一天闪闪发光。”")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineSpacing(4)
                            Button {
                                Task {
                                    loadingAI = true
                                    aiDailySummary = await AIService.shared.generatePeriodSummary(period: "今日", db: db)
                                    loadingAI = false
                                }
                            } label: {
                                Text("生成今日生活总结 →")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(settings.visualTheme.accentColor)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(settings.visualTheme.softAccentBackground)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(MimiPressStyle())
                        } else {
                            Text(aiDailySummary)
                                .font(.subheadline)
                                .lineSpacing(5)
                        }
                    }
                }
            }

        case .media:
            MimiCard(padding: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    MimiSectionHeader(title: "最近照片与视频", systemImage: "film", actionTitle: "博物馆") {
                        selectedTab = 1
                    }
                    if db.mediaAssets.isEmpty {
                        MimiEmptyState(systemImage: "photo.on.rectangle.angled", title: "暂无照片与视频", subtitle: "拍摄或导入照片后，将以柔和画廊卡片呈现。", actionTitle: "去记录") {
                            selectedTab = 1
                        }
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(Array(db.mediaAssets.prefix(10).enumerated()), id: \.element.id) { idx, asset in
                                    VStack(alignment: .leading, spacing: 6) {
                                        MediaThumbView(asset: asset, width: idx % 2 == 0 ? 150 : 118, height: 130)
                                        Text(String(asset.createdAt.prefix(10)))
                                            .font(.caption2.weight(.medium))
                                            .foregroundStyle(.secondary)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(Color(uiColor: .tertiarySystemFill))
                                            .clipShape(Capsule())
                                    }
                                }
                            }
                        }
                    }
                }
            }

        case .recentRecords:
            MimiCard(padding: 18) {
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
                                                .font(.subheadline.bold())
                                                .foregroundStyle(.primary)
                                            Text(rec.content)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(2)
                                        }
                                        Spacer()
                                    }
                                    .padding(.vertical, 10)
                                }
                                if idx < min(db.records.count, 5) - 1 { Divider() }
                            }
                        }
                    }
                }
            }

        case .events:
            let mmdd = String(todayStr.dropFirst(5))
            let onThisDay = db.records.filter { !$0.isPrivate && $0.occurredAt.dropFirst(5).hasPrefix(mmdd) && !$0.occurredAt.hasPrefix(todayStr) }
            MimiCard(padding: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    MimiSectionHeader(title: "往年今日与纪念日", systemImage: "calendar.badge.clock")
                    if let nextAnn = db.anniversaries.first {
                        HStack {
                            Label(nextAnn.title, systemImage: "gift.fill")
                                .font(.subheadline.bold())
                                .foregroundStyle(MimiTheme.warmAmber)
                            Spacer()
                            Text("还有 \(nextAnn.daysRemaining) 天")
                                .font(.caption.bold())
                                .foregroundStyle(settings.visualTheme.accentColor)
                        }
                        .padding(10)
                        .background(settings.visualTheme.softAccentBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    if onThisDay.isEmpty && db.anniversaries.isEmpty {
                        Text("往年今日暂无记录，时间会为你积累这份回忆。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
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
            }

        case .tasks:
            let pending = db.tasks.filter { $0.status != "done" }
            MimiCard(padding: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    MimiSectionHeader(title: "今日待办与目标", systemImage: "checkmark.circle", actionTitle: "展厅") {
                        selectedTab = 3
                    }
                    if pending.isEmpty {
                        Text("今日暂无待办事项，保持从容节奏。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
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
            }

        case .health:
            MimiCard(padding: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("健康生活摘要").font(.subheadline.bold())
                        Text("体重、睡眠与运动实时记录").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    HealthMetricPill(label: "体重", metric: db.healthMetrics.first { $0.metricType == "weight" }, defaultUnit: "kg")
                }
            }

        case .overview, .systemStatus:
            MimiCard(padding: 16) {
                HStack {
                    Text("今日记录 \(db.records.filter { $0.occurredAt.hasPrefix(todayStr) }.count) 条 · 累计 \(db.records.count) 条 · 媒体 \(db.mediaCount) 份")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    MimiStatusPill(text: "本地 SQLite", isPositive: true)
                }
            }
        }
    }

    private var quickRecordSheet: some View {
        NavigationStack {
            VStack(spacing: 16) {
                MimiInput(placeholder: "标题（可选）", text: $quickTitle, systemImage: "textformat")
                TextEditor(text: $quickContent)
                    .padding(10)
                    .background(settings.visualTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(MimiTheme.cardBorder, lineWidth: 1))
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
            .background(settings.visualTheme.pageBackground)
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

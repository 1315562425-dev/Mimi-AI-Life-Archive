import SwiftUI

struct HomeView: View {
    @EnvironmentObject var db: DatabaseManager
    @EnvironmentObject var settings: SettingsStore
    @Binding var selectedTab: Int

    @State private var showCoverPicker = false
    @State private var showCoverActionMenu = false
    @State private var showCoverFullscreen = false
    @State private var showRemoveCoverConfirm = false
    @State private var coverError: String? = nil
    @State private var selectedTimelineRecord: LifeRecord? = nil
    @State private var showTimelineDetail = false
    @State private var showQuickRecord = false
    @State private var quickTitle = ""
    @State private var quickContent = ""
    @State private var aiDailySummary = ""
    @State private var loadingAI = false
    @State private var activeSwipeId: String? = nil
    @State private var pendingDeleteId: String? = nil
    @State private var showDeleteConfirm = false

    private var dateSubtitle: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月d日 · EEEE"
        return f.string(from: Date())
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour < 12 { return "早上好，今天也值得记录" }
        if hour < 18 { return "下午好，记录此刻生活" }
        return "晚上好，整理今日温暖记忆"
    }

    private var todayStr: String { String(DatabaseManager.nowISO().prefix(10)) }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    // 1. Top Header: Date + Greeting + Avatar Badge + Amber '+' Button
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(dateSubtitle)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            Text(greeting)
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .tracking(-0.4)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                        Spacer()
                        HStack(spacing: 10) {
                            Button { selectedTab = 4 } label: {
                                ZStack {
                                    Circle()
                                        .stroke(settings.visualTheme.accentColor.opacity(0.35), lineWidth: 1.5)
                                        .frame(width: 36, height: 36)
                                    Circle()
                                        .fill(settings.visualTheme.softAccentBackground)
                                        .frame(width: 32, height: 32)
                                    Text(String(settings.nickname.prefix(1)))
                                        .font(.caption.bold())
                                        .foregroundStyle(settings.visualTheme.accentColor)
                                }
                            }
                            .buttonStyle(MimiPressStyle())

                            Button { showQuickRecord = true } label: {
                                Image(systemName: "plus")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                    .frame(width: 36, height: 36)
                                    .background(MimiTheme.warmAmber)
                                    .clipShape(Circle())
                                    .shadow(color: MimiTheme.warmAmber.opacity(0.28), radius: 8, x: 0, y: 3)
                            }
                            .buttonStyle(MimiPressStyle())
                        }
                    }
                    .padding(.top, 8)

                    // 2. 今日生活封面 (White Frame Card + Photo + Top-Right Pill + Bottom Caption)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("今日生活封面")
                            .font(.subheadline.bold())
                        todayCoverCard
                    }

                    // 3. AI 今日寄语 (White Card + 3pt Left Forest Green Bar + Soft Green Action Pill)
                    MimiCard(padding: 18) {
                        HStack(alignment: .top, spacing: 12) {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(settings.visualTheme.accentColor)
                                .frame(width: 3)

                            VStack(alignment: .leading, spacing: 10) {
                                HStack(spacing: 6) {
                                    Image(systemName: "sparkles")
                                        .font(.caption.bold())
                                        .foregroundStyle(MimiTheme.warmAmber)
                                    Text("AI 今日寄语")
                                        .font(.subheadline.bold())
                                }
                                if loadingAI {
                                    MimiLoadingView(message: "正在整理今日生活变化...")
                                } else if aiDailySummary.isEmpty {
                                    Text("“每一段被认真留下的日常，都会在未来的某一天闪闪发光。”")
                                        .font(.subheadline)
                                        .foregroundStyle(.primary)
                                        .lineSpacing(4)
                                } else {
                                    Text(aiDailySummary)
                                        .font(.subheadline)
                                        .lineSpacing(4)
                                }
                                Button {
                                    Task {
                                        loadingAI = true
                                        aiDailySummary = await AIService.shared.generatePeriodSummary(period: "今日", db: db)
                                        loadingAI = false
                                    }
                                } label: {
                                    Label("看看我的生活变化 →", systemImage: "sparkles")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(settings.visualTheme.accentColor)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(settings.visualTheme.softAccentBackground)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(MimiPressStyle())
                            }
                        }
                    }

                    // 4. 人生动态时间线 (Vertical Dotted Spine + Real Records + Real Thumbnails)
                    VStack(alignment: .leading, spacing: 12) {
                        MimiSectionHeader(title: "人生动态时间线", actionTitle: "全部") {
                            selectedTab = 1
                        }
                        if db.records.isEmpty {
                            MimiCard {
                                MimiEmptyState(systemImage: "square.and.pencil", title: "还没有人生动态", subtitle: "点击右上角琥珀色「+」按钮，记录今天的第一段日常。", actionTitle: "写一条") {
                                    showQuickRecord = true
                                }
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(Array(db.records.prefix(4).enumerated()), id: \.element.id) { idx, rec in
                                    SwipeToDeleteCard(id: rec.id, activeSwipeId: $activeSwipeId, cornerRadius: 12) {
                                        pendingDeleteId = rec.id
                                        showDeleteConfirm = true
                                    } onTap: {
                                        selectedTimelineRecord = rec
                                        showTimelineDetail = true
                                    } content: {
                                        HStack(alignment: .top, spacing: 12) {
                                            VStack(spacing: 4) {
                                                Circle()
                                                    .fill(settings.visualTheme.accentColor)
                                                    .frame(width: 8, height: 8)
                                                    .padding(.top, 5)
                                                if idx < min(db.records.count, 4) - 1 {
                                                    Rectangle()
                                                        .fill(settings.visualTheme.accentColor.opacity(0.22))
                                                        .frame(width: 1.5, height: 30)
                                                }
                                            }
                                            Text(String(rec.occurredAt.dropFirst(11).prefix(5)))
                                                .font(.caption.monospacedDigit().weight(.medium))
                                                .foregroundStyle(.secondary)
                                                .frame(width: 42, alignment: .leading)
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(rec.title.isEmpty ? rec.content : rec.title)
                                                    .font(.subheadline.weight(.medium))
                                                    .foregroundStyle(.primary)
                                                    .lineLimit(1)
                                                if idx == min(db.records.count, 4) - 1 && !db.mediaAssets.isEmpty {
                                                    HStack(spacing: 8) {
                                                        ForEach(db.mediaAssets.prefix(3)) { asset in
                                                            MediaThumbView(asset: asset, width: 52, height: 52)
                                                        }
                                                    }
                                                    .padding(.top, 4)
                                                }
                                            }
                                            Spacer()
                                        }
                                        .padding(.vertical, 6)
                                        .padding(.horizontal, 4)
                                        .background(settings.visualTheme.pageBackground)
                                        .contentShape(Rectangle())
                                    }
                                }
                            }
                            .animation(.spring(), value: db.records.count)
                        }
                    }

                    // 5. 往年今日与纪念日 (Warm Cream Banner)
                    let mmdd = String(todayStr.dropFirst(5))
                    let onThisDay = db.records.filter { !$0.isPrivate && $0.occurredAt.dropFirst(5).hasPrefix(mmdd) && !$0.occurredAt.hasPrefix(todayStr) }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("往年今日与纪念日")
                            .font(.subheadline.bold())
                        HStack(spacing: 10) {
                            Image(systemName: "gift.circle.fill")
                                .font(.title3)
                                .foregroundStyle(MimiTheme.warmAmber)
                            if let nextAnn = db.anniversaries.first {
                                Text("\(nextAnn.title) · 还有 \(nextAnn.daysRemaining) 天")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(MimiTheme.bodyInk)
                            } else if let past = onThisDay.first {
                                Text("\(String(past.occurredAt.prefix(4)))年今日：\(past.title.isEmpty ? past.content : past.title)")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(MimiTheme.bodyInk)
                                    .lineLimit(1)
                            } else {
                                Text("往年今日暂无记录，时间会为你积累这份回忆")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .padding(12)
                        .background(MimiTheme.warmAmberSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    // 6. 今日待办与目标
                    let pending = db.tasks.filter { $0.status != "done" }
                    VStack(alignment: .leading, spacing: 10) {
                        MimiSectionHeader(title: "今日待办与目标", actionTitle: "展厅") {
                            selectedTab = 3
                        }
                        if pending.isEmpty {
                            Text("今日暂无待办事项")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            MimiCard(padding: 14) {
                                VStack(spacing: 10) {
                                    ForEach(pending.prefix(3)) { task in
                                        HStack(spacing: 10) {
                                            Button {
                                                withAnimation(.spring()) { db.toggleTask(id: task.id, currentStatus: task.status) }
                                            } label: {
                                                Image(systemName: "circle")
                                                    .font(.body)
                                                    .foregroundStyle(settings.visualTheme.accentColor)
                                            }
                                            Text(task.title).font(.subheadline)
                                            Spacer()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
            .background(settings.visualTheme.pageBackground)
            .refreshable { db.reloadAll() }
            .navigationBarHidden(true)
            .navigationDestination(isPresented: $showTimelineDetail) {
                if let rec = selectedTimelineRecord {
                    RecordDetailView(record: rec)
                }
            }
            .sheet(isPresented: $showCoverPicker) { DailyCoverPickerSheet() }
            .sheet(isPresented: $showQuickRecord) { RecordEditorView() }
            .mimiDeleteConfirmation(isPresented: $showDeleteConfirm, isPermanent: false) {
                if let id = pendingDeleteId {
                    db.softDeleteRecord(id: id)
                    pendingDeleteId = nil
                }
            }
            .onAppear {
                let args = ProcessInfo.processInfo.arguments
                if args.contains("--screenshot-detail-demo"), let first = db.records.first {
                    selectedTimelineRecord = first
                    showTimelineDetail = true
                } else if args.contains("--screenshot-editor-demo") {
                    showQuickRecord = true
                }
            }
        }
    }

    private var todayCoverCard: some View {
        let customPath = db.todayCover?.mediaPath ?? ""
        let isHidden = (customPath == "__none__")
        let customImg = (!customPath.isEmpty && !isHidden) ? UIImage(contentsOfFile: customPath) : nil
        let featuredPhoto = isHidden ? nil : db.mediaAssets.first { $0.mediaType == "photo" && UIImage(contentsOfFile: $0.localPath) != nil }
        let displayImg = customImg ?? (featuredPhoto != nil ? UIImage(contentsOfFile: featuredPhoto!.localPath) : nil)
        let coverAsset: MediaAsset? = {
            if !customPath.isEmpty && !isHidden {
                if let existing = db.mediaAssets.first(where: { $0.localPath == customPath }) {
                    return existing
                }
                if customImg != nil {
                    return MediaAsset(id: "today-cover", recordId: nil, mediaType: "photo", fileName: URL(fileURLWithPath: customPath).lastPathComponent, fileSize: 0, sha256: "", localPath: customPath, createdAt: DatabaseManager.nowISO())
                }
            }
            return featuredPhoto
        }()
        let latestRecord = db.records.first { !$0.isPrivate }
        let caption = (db.todayCover?.customTitle.isEmpty == false ? db.todayCover!.customTitle : nil)
            ?? (isHidden ? "已移除今日置顶封面 · 点击卡片可重新选择" : nil)
            ?? (latestRecord.map { "\(String($0.occurredAt.prefix(10))) · \($0.locationName.isEmpty ? $0.category : $0.locationName) · \($0.title.isEmpty ? "日常片段" : $0.title)" })
            ?? "点击卡片挑选你的今日照片记忆"

        return Button {
            showCoverActionMenu = true
        } label: {
            MimiCard(padding: 10) {
                VStack(alignment: .leading, spacing: 10) {
                    ZStack(alignment: .topTrailing) {
                        if let uiImg = displayImg {
                            Image(uiImage: uiImg)
                                .resizable()
                                .scaledToFill()
                                .frame(height: 170)
                                .frame(maxWidth: .infinity)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        } else {
                            LinearGradient(
                                colors: [Color(red: 22/255, green: 59/255, blue: 45/255), Color(red: 44/255, green: 94/255, blue: 74/255)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            .frame(height: 155)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay {
                                VStack(spacing: 6) {
                                    Image(systemName: "photo.on.rectangle.angled")
                                        .font(.title2)
                                        .foregroundStyle(.white.opacity(0.85))
                                    Text("暂无本地封面照片")
                                        .font(.caption)
                                        .foregroundStyle(.white.opacity(0.8))
                                }
                            }
                        }

                        HStack(spacing: 4) {
                            Text("置顶生活封面")
                            Image(systemName: "ellipsis")
                        }
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(MimiTheme.titleInk)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(MimiTheme.warmAmberSoft.opacity(0.95))
                        .clipShape(Capsule())
                        .padding(10)
                    }

                    Text(caption)
                        .font(.subheadline.italic())
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 6)
                        .padding(.bottom, 4)
                        .lineLimit(1)
                }
            }
        }
        .buttonStyle(.plain)
        .confirmationDialog("置顶生活封面", isPresented: $showCoverActionMenu, titleVisibility: .visible) {
            Button("更换封面") {
                showCoverPicker = true
            }
            if coverAsset != nil || displayImg != nil {
                Button("查看大图") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                        showCoverFullscreen = true
                    }
                }
            }
            if displayImg != nil || db.todayCover != nil {
                Button("移除置顶封面", role: .destructive) {
                    showRemoveCoverConfirm = true
                }
            }
            Button("取消", role: .cancel) {}
        }
        .fullScreenCover(isPresented: $showCoverFullscreen) {
            if let asset = coverAsset {
                FullscreenMediaGalleryViewer(assets: [asset], currentIndex: 0)
            }
        }
        .confirmationDialog("确定移除今日置顶封面吗？", isPresented: $showRemoveCoverConfirm, titleVisibility: .visible) {
            Button("仅移除置顶封面", role: .destructive) {
                if featuredPhoto != nil && db.todayCover == nil {
                    db.saveTodayCover(mediaPath: "__none__", customTitle: "", hidePrivate: true)
                } else if let err = db.clearTodayCover() {
                    coverError = err
                } else if db.mediaAssets.contains(where: { $0.mediaType == "photo" && UIImage(contentsOfFile: $0.localPath) != nil }) {
                    db.saveTodayCover(mediaPath: "__none__", customTitle: "", hidePrivate: true)
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("只会取消今日首页的封面展示，不会删除原有生活记录或照片文件。")
        }
        .alert("操作失败", isPresented: Binding(get: { coverError != nil }, set: { if !$0 { coverError = nil } })) {
            Button("确定", role: .cancel) { coverError = nil }
        } message: {
            Text(coverError ?? "未知错误")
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
        .frame(maxWidth: width == .infinity ? .infinity : width)
        .frame(width: width == .infinity ? nil : width, height: height)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

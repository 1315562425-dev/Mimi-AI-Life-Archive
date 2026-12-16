import SwiftUI
import PhotosUI
import AVFoundation
import UniformTypeIdentifiers
import MapKit

enum RecordsDisplayMode: String, CaseIterable, Identifiable {
    case timeline = "时间线"
    case waterfall = "瀑布流"
    case calendar = "日历"
    case map = "地图"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .timeline: return "clock"
        case .waterfall: return "photo"
        case .calendar: return "calendar"
        case .map: return "map"
        }
    }
}

struct RecordsView: View {
    @EnvironmentObject var db: DatabaseManager
    @StateObject private var locMgr = LocationManager.shared

    @State private var displayMode: RecordsDisplayMode = .timeline
    @State private var onlyFavorites = false
    @State private var selectedDatePrefix = ""
    @State private var searchText = ""

    @State private var showComposer = false
    @State private var selectedType: RecordType = .text
    @State private var title = ""
    @State private var content = ""
    @State private var location = ""
    @State private var category = "日常"
    @State private var mood = ""
    @State private var isPrivate = false
    @State private var passphrase = ""
    @State private var showCamera = false
    @State private var showDocPicker = false
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var fullscreenAsset: MediaAsset?
    @State private var mediaNotice = ""
    @State private var activeSwipeId: String? = nil
    @State private var pendingDeleteId: String? = nil
    @State private var showDeleteConfirm = false
    @State private var pendingMediaAsset: MediaAsset? = nil
    @State private var showMediaDeleteConfirm = false
    @State private var mediaDeleteError: String? = nil
    @State private var mediaToast: String? = nil
    @State private var draftAttachmentIds: [String] = []
    @State private var isProcessingMediaAction = false
    @State private var selectedRecordForDetail: LifeRecord? = nil
    @State private var showRecordDetail = false
    @State private var audioRecorder: AVAudioRecorder?
    @State private var isRecording = false

    @State private var mapRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 30.2741, longitude: 120.1551),
        span: MKCoordinateSpan(latitudeDelta: 0.5, longitudeDelta: 0.5)
    )

    var filtered: [LifeRecord] {
        db.records.filter { rec in
            if onlyFavorites && !rec.isFavorite { return false }
            if !selectedDatePrefix.isEmpty && !rec.occurredAt.hasPrefix(selectedDatePrefix) { return false }
            if searchText.isEmpty { return true }
            return rec.title.localizedCaseInsensitiveContains(searchText) ||
                   rec.content.localizedCaseInsensitiveContains(searchText) ||
                   rec.locationName.localizedCaseInsensitiveContains(searchText) ||
                   rec.category.localizedCaseInsensitiveContains(searchText)
        }
    }

    var mapRecords: [LifeRecord] {
        filtered.filter { $0.latitude != nil && $0.longitude != nil }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomTrailing) {
                VStack(spacing: 12) {
                    // Merged Header: Large Title "我的记录" + 36x36 Pure White Circular Green Star Button
                    HStack(alignment: .center) {
                        Text("我的记录")
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .tracking(-0.5)
                        Spacer()
                        Button {
                            withAnimation(.spring()) { onlyFavorites.toggle() }
                        } label: {
                            Image(systemName: onlyFavorites ? "star.fill" : "star.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(onlyFavorites ? MimiTheme.warmAmber : MimiTheme.forestGreen)
                                .frame(width: 36, height: 36)
                                .background(MimiTheme.cardBackground)
                                .clipShape(Circle())
                                .shadow(color: MimiTheme.cardShadow, radius: 6, x: 0, y: 2)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                    // Inline Search Bar with Mic Icon
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        TextField("搜索标题、正文、地点、分类...", text: $searchText)
                            .font(.subheadline)
                        Image(systemName: "mic")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color(uiColor: .tertiarySystemFill))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .padding(.horizontal, 16)

                    // Lightweight 4-Mode Capsule Switcher with Icons
                    HStack(spacing: 4) {
                        ForEach(RecordsDisplayMode.allCases) { mode in
                            let active = displayMode == mode
                            Button {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                                    displayMode = mode
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: mode.icon)
                                        .font(.caption2.weight(.semibold))
                                    Text(mode.rawValue)
                                        .font(.caption.weight(active ? .bold : .medium))
                                }
                                .foregroundStyle(active ? MimiTheme.accent : .secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(active ? MimiTheme.cardBackground : Color.clear)
                                .clipShape(Capsule())
                                .shadow(color: active ? MimiTheme.cardShadow : .clear, radius: 4, x: 0, y: 2)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(4)
                    .background(Color(uiColor: .tertiarySystemFill).opacity(0.6))
                    .clipShape(Capsule())
                    .padding(.horizontal, 16)

                    Group {
                        switch displayMode {
                        case .timeline: editorialTimeline
                        case .waterfall: waterfallView
                        case .calendar: calendarView
                        case .map: mapView
                        }
                    }
                }
                .background(MimiTheme.pageBackground)

                // Floating Deep Forest Green '+' Button with Warm Gold Ring
                Button {
                    locMgr.requestCurrentLocation()
                    showComposer = true
                } label: {
                    Image(systemName: "plus")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 54, height: 54)
                        .background(MimiTheme.forestGreen)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(MimiTheme.warmAmber.opacity(0.7), lineWidth: 1.5))
                        .shadow(color: MimiTheme.forestGreen.opacity(0.32), radius: 12, x: 0, y: 6)
                }
                .buttonStyle(MimiPressStyle())
                .padding(.trailing, 20)
                .padding(.bottom, 18)
            }
            .navigationBarHidden(true)
            .navigationDestination(isPresented: $showRecordDetail) {
                if let rec = selectedRecordForDetail {
                    RecordDetailView(record: rec)
                }
            }
            .sheet(isPresented: $showComposer) {
                RecordEditorView()
            }
            .fullScreenCover(item: $fullscreenAsset) { asset in
                let idx = db.mediaAssets.firstIndex(where: { $0.id == asset.id }) ?? 0
                FullscreenMediaGalleryViewer(assets: db.mediaAssets, currentIndex: idx)
            }
            .refreshable {
                db.loadRecords()
                db.loadMediaAssets()
            }
            .mimiDeleteConfirmation(isPresented: $showDeleteConfirm, isPermanent: false) {
                if let id = pendingDeleteId {
                    db.softDeleteRecord(id: id)
                    pendingDeleteId = nil
                }
            }
            .confirmationDialog(
                pendingMediaAsset.map { "确定删除\($0.mediaType == "video" ? "视频" : "照片")「\($0.fileName)」吗？" } ?? "确定删除该媒体吗？",
                isPresented: $showMediaDeleteConfirm,
                titleVisibility: .visible
            ) {
                if let target = pendingMediaAsset,
                   let linkedRecord = target.recordId.flatMap({ rid in db.records.first(where: { $0.id == rid }) }) {
                    Button("删除整条生活记录（含全部附件）", role: .destructive) {
                        guard !isProcessingMediaAction else { return }
                        isProcessingMediaAction = true
                        defer { isProcessingMediaAction = false }
                        if let err = db.softDeleteRecord(id: linkedRecord.id) {
                            mediaDeleteError = err
                        } else {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            withAnimation(.spring()) { pendingMediaAsset = nil }
                            showToast("整条记录及附件已移入回收站")
                        }
                    }
                    Button("仅移除此附件（保留文字）", role: .destructive) {
                        guard !isProcessingMediaAction else { return }
                        isProcessingMediaAction = true
                        defer { isProcessingMediaAction = false }
                        if let err = db.softDeleteMediaAsset(id: target.id) {
                            mediaDeleteError = err
                        } else {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            withAnimation(.spring()) { pendingMediaAsset = nil }
                            showToast("已仅移除该附件，可在回收站恢复")
                        }
                    }
                } else {
                    Button("移入回收站", role: .destructive) {
                        guard !isProcessingMediaAction, let target = pendingMediaAsset else { return }
                        isProcessingMediaAction = true
                        defer { isProcessingMediaAction = false }
                        if let err = db.softDeleteMediaAsset(id: target.id) {
                            mediaDeleteError = err
                        } else {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            withAnimation(.spring()) { pendingMediaAsset = nil }
                            showToast("已移入回收站，可在设置中恢复")
                        }
                    }
                }
                Button("取消", role: .cancel) {
                    pendingMediaAsset = nil
                }
            } message: {
                if let target = pendingMediaAsset,
                   let linkedRecord = target.recordId.flatMap({ rid in db.records.first(where: { $0.id == rid }) }) {
                    Text("该媒体属于生活记录「\(linkedRecord.title.isEmpty ? "生活片段" : linkedRecord.title)」，建议删除整条记录以保持图文一致。")
                } else {
                    Text("删除后将移入「设置 → 存储管理与回收站」，可随时恢复。")
                }
            }
            .alert("删除媒体失败", isPresented: Binding(get: { mediaDeleteError != nil }, set: { if !$0 { mediaDeleteError = nil } })) {
                Button("确定", role: .cancel) { mediaDeleteError = nil }
            } message: {
                Text(mediaDeleteError ?? "未知错误")
            }
            .overlay(alignment: .bottom) {
                if let toast = mediaToast {
                    Text(toast)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Color.black.opacity(0.78))
                        .clipShape(Capsule())
                        .padding(.bottom, 84)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .onAppear {
                if ProcessInfo.processInfo.arguments.contains("--screenshot-swipe-demo") {
                    activeSwipeId = db.records.first?.id
                }
            }
        }
    }

    private var editorialTimeline: some View {
        let groupedByMonth = Dictionary(grouping: filtered) { String($0.occurredAt.prefix(7)) }
        let sortedMonths = groupedByMonth.keys.sorted(by: >)

        return ScrollView(showsIndicators: false) {
            if filtered.isEmpty {
                MimiCard {
                    VStack(spacing: 14) {
                        MimiEmptyState(systemImage: "square.and.pencil", title: "博物馆展厅暂无展品", subtitle: "轻触下方按钮，留下此刻的想法、照片或语音。", actionTitle: "写一条") {
                            selectedType = .text
                            showComposer = true
                        }
                        HStack(spacing: 10) {
                            Button {
                                selectedType = .photo
                                showComposer = true
                            } label: {
                                Label("随手拍", systemImage: "camera")
                                    .font(.caption.weight(.medium))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(MimiTheme.accentSoft)
                                    .foregroundStyle(MimiTheme.accent)
                                    .clipShape(Capsule())
                            }
                            Button {
                                selectedType = .inspiration
                                showComposer = true
                            } label: {
                                Label("记想法", systemImage: "lightbulb")
                                    .font(.caption.weight(.medium))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(MimiTheme.accentSoft)
                                    .foregroundStyle(MimiTheme.accent)
                                    .clipShape(Capsule())
                            }
                            Button {
                                selectedType = .voice
                                showComposer = true
                            } label: {
                                Label("录语音", systemImage: "mic")
                                    .font(.caption.weight(.medium))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(MimiTheme.accentSoft)
                                    .foregroundStyle(MimiTheme.accent)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }
                .padding(16)
            } else {
                LazyVStack(alignment: .leading, spacing: 20) {
                    ForEach(sortedMonths, id: \.self) { ym in
                        // Year & Month Chapter Cover
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(ym.prefix(4))
                                    .font(.caption.bold())
                                    .foregroundStyle(MimiTheme.accent)
                                Text("· \(ym.dropFirst(5))月 记忆长廊")
                                    .font(.title3.bold().monospacedDigit())
                                Spacer()
                                Text("\(groupedByMonth[ym]?.count ?? 0) 篇")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.top, 4)

                            ForEach(groupedByMonth[ym] ?? []) { rec in
                                SwipeToDeleteCard(id: rec.id, activeSwipeId: $activeSwipeId) {
                                    pendingDeleteId = rec.id
                                    showDeleteConfirm = true
                                } onTap: {
                                    selectedRecordForDetail = rec
                                    showRecordDetail = true
                                } content: {
                                    HStack(alignment: .top, spacing: 14) {
                                        VStack(spacing: 4) {
                                            Circle()
                                                .fill(MimiTheme.accent)
                                                .frame(width: 9, height: 9)
                                                .padding(.top, 6)
                                            Rectangle()
                                                .fill(MimiTheme.accent.opacity(0.18))
                                                .frame(width: 2)
                                        }

                                        MimiCard(padding: 16) {
                                            VStack(alignment: .leading, spacing: 8) {
                                                HStack {
                                                    Label(RecordType(rawValue: rec.recordType)?.displayName ?? rec.recordType, systemImage: RecordType(rawValue: rec.recordType)?.systemImage ?? "doc.text")
                                                        .font(.caption.weight(.semibold))
                                                        .foregroundStyle(MimiTheme.accent)
                                                    Spacer()
                                                    if rec.isFavorite {
                                                        Image(systemName: "star.fill")
                                                            .font(.caption)
                                                            .foregroundStyle(MimiTheme.warmAmber)
                                                    }
                                                    Text(String(rec.occurredAt.prefix(16)).replacingOccurrences(of: "T", with: " "))
                                                        .font(.caption2)
                                                        .foregroundStyle(.tertiary)
                                                }

                                                if !rec.title.isEmpty {
                                                    Text(rec.title)
                                                        .font(.headline)
                                                        .foregroundStyle(.primary)
                                                }
                                                Text(rec.content)
                                                    .font(.subheadline)
                                                    .foregroundStyle(.secondary)
                                                    .lineLimit(3)
                                                    .multilineTextAlignment(.leading)

                                                HStack(spacing: 8) {
                                                    Text(rec.category)
                                                        .font(.caption2.weight(.medium))
                                                        .padding(.horizontal, 8)
                                                        .padding(.vertical, 3)
                                                        .background(MimiTheme.accentSoft)
                                                        .foregroundStyle(MimiTheme.accent)
                                                        .clipShape(Capsule())
                                                    if !rec.locationName.isEmpty {
                                                        Label(rec.locationName, systemImage: "mappin")
                                                            .font(.caption2)
                                                            .foregroundStyle(.secondary)
                                                    }
                                                }
                                            }
                                        }
                                        .contentShape(Rectangle())
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 90)
            }
        }
    }

    private var waterfallView: some View {
        let leftPhotos = db.mediaAssets.enumerated().filter { $0.offset % 2 == 0 }.map(\.element)
        let rightPhotos = db.mediaAssets.enumerated().filter { $0.offset % 2 == 1 }.map(\.element)

        return ScrollView(showsIndicators: false) {
            if db.mediaAssets.isEmpty && filtered.isEmpty {
                MimiEmptyState(systemImage: "photo.on.rectangle.angled", title: "瀑布流画廊暂无内容", subtitle: "拍摄或导入照片后，将以自然比例瀑布流呈现。")
                    .padding(.top, 40)
            } else {
                HStack(alignment: .top, spacing: 12) {
                    LazyVStack(spacing: 12) {
                        ForEach(Array(leftPhotos.enumerated()), id: \.element.id) { idx, asset in
                            waterfallMediaCard(asset: asset, height: idx % 2 == 0 ? 190 : 145)
                        }
                        ForEach(filtered.enumerated().filter { $0.offset % 2 == 0 }.map(\.element)) { rec in
                            waterfallTextCard(rec: rec)
                        }
                    }
                    LazyVStack(spacing: 12) {
                        ForEach(Array(rightPhotos.enumerated()), id: \.element.id) { idx, asset in
                            waterfallMediaCard(asset: asset, height: idx % 2 == 0 ? 150 : 210)
                        }
                        ForEach(filtered.enumerated().filter { $0.offset % 2 == 1 }.map(\.element)) { rec in
                            waterfallTextCard(rec: rec)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 90)
            }
        }
    }

    private func showToast(_ text: String) {
        withAnimation(.easeInOut(duration: 0.2)) {
            mediaToast = text
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            withAnimation(.easeInOut(duration: 0.2)) {
                if mediaToast == text { mediaToast = nil }
            }
        }
    }

    private func openFullscreenPreview(_ asset: MediaAsset, delayed: Bool = false) {
        if delayed {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                fullscreenAsset = asset
            }
        } else {
            fullscreenAsset = asset
        }
    }

    private func waterfallMediaCard(asset: MediaAsset, height: CGFloat) -> some View {
        Button {
            openFullscreenPreview(asset)
        } label: {
            ZStack(alignment: .bottomLeading) {
                MediaThumbView(asset: asset, width: .infinity, height: height)

                HStack {
                    if asset.mediaType == "video" {
                        Label("视频", systemImage: "play.fill")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.55))
                            .clipShape(Capsule())
                    }
                    Text(String(asset.createdAt.prefix(10)))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.55))
                        .clipShape(Capsule())
                }
                .padding(8)
            }
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            Menu {
                Button {
                    openFullscreenPreview(asset, delayed: true)
                } label: {
                    Label("查看大图", systemImage: "eye")
                }
                Button(role: .destructive) {
                    pendingMediaAsset = asset
                    showMediaDeleteConfirm = true
                } label: {
                    Label("删除媒体", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.caption.bold())
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(Color.black.opacity(0.48))
                    .clipShape(Circle())
                    .frame(width: 44, height: 44, alignment: .topTrailing)
                    .padding(6)
                    .contentShape(Rectangle())
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: MimiTheme.cardShadow, radius: 10, x: 0, y: 4)
        .contextMenu {
            Button {
                openFullscreenPreview(asset, delayed: true)
            } label: {
                Label("查看大图", systemImage: "eye")
            }
            Button(role: .destructive) {
                pendingMediaAsset = asset
                showMediaDeleteConfirm = true
            } label: {
                Label("删除媒体", systemImage: "trash")
            }
        }
    }

    private func waterfallTextCard(rec: LifeRecord) -> some View {
        NavigationLink {
            RecordDetailView(record: rec)
        } label: {
            MimiCard(padding: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(rec.title.isEmpty ? rec.category : rec.title)
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)
                    Text(rec.content)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(4)
                    Text(String(rec.occurredAt.prefix(10)))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .buttonStyle(MimiPressStyle())
    }

    private var calendarView: some View {
        let now = Date()
        let cal = Calendar.current
        let ymPrefix = String(DatabaseManager.nowISO().prefix(7))
        let daysInMonth = cal.range(of: .day, in: .month, for: now)?.count ?? 30
        let recordDays = Set(db.records.filter { $0.occurredAt.hasPrefix(ymPrefix) }.compactMap { Int($0.occurredAt.dropFirst(8).prefix(2)) })

        return VStack(spacing: 12) {
            MimiCard(padding: 14) {
                VStack(spacing: 12) {
                    HStack {
                        Text("本月记录日历 · \(ymPrefix)")
                            .font(.headline)
                        Spacer()
                        if !selectedDatePrefix.isEmpty {
                            Button("查看全部") { selectedDatePrefix = "" }
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(MimiTheme.accent)
                        }
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 8) {
                        ForEach(1...daysInMonth, id: \.self) { day in
                            let dayStr = String(format: "%@-%02d", ymPrefix, day)
                            let hasRec = recordDays.contains(day)
                            let isSel = selectedDatePrefix == dayStr
                            Button {
                                withAnimation(.spring()) { selectedDatePrefix = isSel ? "" : dayStr }
                            } label: {
                                VStack(spacing: 3) {
                                    Text("\(day)")
                                        .font(.subheadline.weight(isSel ? .bold : .regular))
                                    Circle()
                                        .fill(hasRec ? MimiTheme.accent : Color.clear)
                                        .frame(width: 5, height: 5)
                                }
                                .frame(maxWidth: .infinity, minHeight: 36)
                                .background(isSel ? MimiTheme.accentSoft : Color.clear)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                            .foregroundStyle(.primary)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)

            editorialTimeline
        }
    }

    private var mapView: some View {
        VStack(spacing: 12) {
            Map(coordinateRegion: $mapRegion, annotationItems: mapRecords) { rec in
                MapMarker(
                    coordinate: CLLocationCoordinate2D(latitude: rec.latitude ?? 0, longitude: rec.longitude ?? 0),
                    tint: MimiTheme.accent
                )
            }
            .frame(height: 280)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .padding(.horizontal, 16)
            .padding(.top, 6)

            if mapRecords.isEmpty {
                Text("带有定位坐标的记录将自动出现在人生地图上。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            editorialTimeline
        }
    }

    private var composerSheet: some View {
        NavigationStack {
            Form {
                Picker("记录类型", selection: $selectedType) {
                    ForEach(RecordType.allCases) { t in
                        Label(t.displayName, systemImage: t.systemImage).tag(t)
                    }
                }
                TextField("标题", text: $title)
                TextEditor(text: $content).frame(minHeight: 110)

                Section("时间、地点与标签") {
                    HStack {
                        TextField("地点", text: $location)
                        Button("定位") {
                            locMgr.requestCurrentLocation()
                            if !locMgr.currentLocationName.isEmpty { location = locMgr.currentLocationName }
                        }
                    }
                    TextField("分类", text: $category)
                    TextField("心情", text: $mood)
                }

                Section("原生多媒体采集") {
                    PhotosPicker(selection: $selectedPhoto, matching: .any(of: [.images, .videos])) {
                        Label("从相册选择照片/视频", systemImage: "photo.on.rectangle")
                    }
                    .onChange(of: selectedPhoto) { item in
                        Task {
                            guard let item = item else { return }
                            let isVideo = item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) })
                            let ext = item.supportedContentTypes.first?.preferredFilenameExtension ?? (isVideo ? "mov" : "jpg")
                            do {
                                guard let data = try await item.loadTransferable(type: Data.self) else {
                                    mediaNotice = "无法读取所选媒体数据"
                                    return
                                }
                                let mediaType = isVideo ? "video" : "photo"
                                let name = "\(UUID().uuidString).\(ext)"
                                let dest = db.mediaDir.appendingPathComponent(name)
                                try data.write(to: dest, options: .atomic)
                                if let saved = db.saveMediaAsset(mediaType: mediaType, fileName: name, data: data, localPath: dest.path) {
                                    if !draftAttachmentIds.contains(saved.id) {
                                        draftAttachmentIds.append(saved.id)
                                    }
                                    mediaNotice = "已保存相册\(isVideo ? "视频" : "照片") (\(data.count / 1024) KB)"
                                } else {
                                    try? FileManager.default.removeItem(at: dest)
                                    mediaNotice = "数据库保存失败，未写入记录"
                                }
                            } catch {
                                mediaNotice = "保存失败：\(error.localizedDescription)"
                            }
                        }
                    }
                    Button { showCamera = true } label: {
                        Label("原生相机拍照", systemImage: "camera")
                    }
                    Button { toggleVoiceRecording() } label: {
                        Label(isRecording ? "停止语音录制" : "开始语音录制", systemImage: isRecording ? "stop.circle.fill" : "mic.fill")
                    }
                    Button { showDocPicker = true } label: {
                        Label("导入本地文件/PDF", systemImage: "doc")
                    }
                    if !mediaNotice.isEmpty {
                        Text(mediaNotice).font(.caption).foregroundStyle(.green)
                    }
                }

                Section("隐私保护") {
                    Toggle("设为私密加密记录", isOn: $isPrivate)
                    if isPrivate { SecureField("设置解锁密码", text: $passphrase) }
                }
            }
            .navigationTitle("新增生活记录")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        for aid in draftAttachmentIds {
                            _ = db.permanentDeleteMediaAsset(id: aid)
                        }
                        draftAttachmentIds.removeAll()
                        mediaNotice = ""
                        showComposer = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let finalLoc = location.isEmpty ? locMgr.currentLocationName : location
                        db.addRecord(
                            type: selectedType, title: title, content: content, location: finalLoc,
                            latitude: locMgr.latitude, longitude: locMgr.longitude,
                            category: category, mood: mood, isPrivate: isPrivate, passphrase: passphrase,
                            attachmentIds: draftAttachmentIds
                        )
                        title = ""; content = ""; location = ""; mood = ""; passphrase = ""; mediaNotice = ""
                        draftAttachmentIds.removeAll()
                        showComposer = false
                    }
                    .disabled(content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .sheet(isPresented: $showCamera) {
                CameraPicker { image in
                    if let data = image.jpegData(compressionQuality: 0.85) {
                        let name = "\(UUID().uuidString).jpg"
                        let dest = db.mediaDir.appendingPathComponent(name)
                        do {
                            try data.write(to: dest, options: .atomic)
                            if let saved = db.saveMediaAsset(mediaType: "photo", fileName: name, data: data, localPath: dest.path) {
                                if !draftAttachmentIds.contains(saved.id) {
                                    draftAttachmentIds.append(saved.id)
                                }
                                mediaNotice = "已保存相机照片 (\(data.count / 1024) KB)"
                            } else {
                                try? FileManager.default.removeItem(at: dest)
                                mediaNotice = "数据库保存失败"
                            }
                        } catch {
                            mediaNotice = "相机照片写入失败：\(error.localizedDescription)"
                        }
                    }
                }
            }
            .sheet(isPresented: $showDocPicker) {
                DocumentFilePicker { url in
                    if url.startAccessingSecurityScopedResource() {
                        defer { url.stopAccessingSecurityScopedResource() }
                        do {
                            let data = try Data(contentsOf: url)
                            let dest = db.mediaDir.appendingPathComponent("\(UUID().uuidString)_\(url.lastPathComponent)")
                            try data.write(to: dest, options: .atomic)
                            if let saved = db.saveMediaAsset(mediaType: "file", fileName: url.lastPathComponent, data: data, localPath: dest.path) {
                                if !draftAttachmentIds.contains(saved.id) {
                                    draftAttachmentIds.append(saved.id)
                                }
                                mediaNotice = "已导入文件：\(url.lastPathComponent)"
                            } else {
                                try? FileManager.default.removeItem(at: dest)
                                mediaNotice = "数据库保存失败"
                            }
                        } catch {
                            mediaNotice = "文件导入失败：\(error.localizedDescription)"
                        }
                    }
                }
            }
        }
    }

    private func toggleVoiceRecording() {
        if isRecording {
            audioRecorder?.stop()
            isRecording = false
            mediaNotice = "语音录音已保存至本地媒体库"
        } else {
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playAndRecord, mode: .default)
            try? session.setActive(true)
            let url = db.mediaDir.appendingPathComponent("\(UUID().uuidString).m4a")
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44100,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
            ]
            audioRecorder = try? AVAudioRecorder(url: url, settings: settings)
            audioRecorder?.record()
            isRecording = true
        }
    }
}

struct RecordDetailView: View {
    @EnvironmentObject var db: DatabaseManager
    @EnvironmentObject var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss
    let record: LifeRecord

    @State private var showEditor = false
    @State private var galleryIndex = 0
    @State private var fullscreenAsset: MediaAsset? = nil
    @State private var unlockPass = ""
    @State private var unlockedContent: String?
    @State private var unlockError = ""
    @State private var annotations: [AIAnnotation] = []
    @State private var organizing = false
    @State private var showDetailDeleteConfirm = false

    private var currentRecord: LifeRecord {
        db.records.first(where: { $0.id == record.id }) ?? record
    }

    private var boundMedia: [MediaAsset] {
        db.mediaForRecord(id: currentRecord.id)
    }

    private var visualMedia: [MediaAsset] {
        boundMedia.filter { $0.mediaType == "photo" || $0.mediaType == "video" }
    }

    private var audioMedia: [MediaAsset] {
        boundMedia.filter { $0.mediaType == "audio" }
    }

    private var parsedTags: [String] {
        guard let data = currentRecord.tagsJson.data(using: .utf8),
              let arr = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return arr.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private var editorialDateString: String {
        let iso = ISO8601DateFormatter()
        let date = iso.date(from: currentRecord.occurredAt) ?? Date()
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月d日 · EEEE"
        return f.string(from: date)
    }

    private var timeString: String {
        let raw = String(currentRecord.occurredAt.dropFirst(11).prefix(5))
        return raw.isEmpty ? "00:00" : raw
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                // 1. 头部影像画廊（有照片/视频才展示，保留原始比例不裁切主体）
                if !visualMedia.isEmpty {
                    ZStack(alignment: .topTrailing) {
                        TabView(selection: $galleryIndex) {
                            ForEach(Array(visualMedia.enumerated()), id: \.element.id) { idx, asset in
                                Button {
                                    fullscreenAsset = asset
                                } label: {
                                    ZStack {
                                        MimiTheme.elevatedSurface.opacity(0.45)
                                        if asset.mediaType == "video" {
                                            ZStack {
                                                MediaThumbView(asset: asset, width: .infinity, height: 300)
                                                Image(systemName: "play.circle.fill")
                                                    .font(.system(size: 46))
                                                    .foregroundStyle(.white.opacity(0.92))
                                                    .shadow(radius: 8)
                                            }
                                        } else if let img = UIImage(contentsOfFile: asset.localPath) {
                                            Image(uiImage: img)
                                                .resizable()
                                                .scaledToFit()
                                                .frame(maxWidth: .infinity, maxHeight: 360)
                                        } else {
                                            MediaThumbView(asset: asset, width: .infinity, height: 240)
                                        }
                                    }
                                    .frame(maxWidth: .infinity)
                                    .frame(minHeight: 220, maxHeight: 360)
                                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .tag(idx)
                            }
                        }
                        .tabViewStyle(.page(indexDisplayMode: .never))
                        .frame(height: 320)

                        Text("\(min(galleryIndex + 1, visualMedia.count)) / \(visualMedia.count)")
                            .font(.caption2.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.black.opacity(0.55))
                            .clipShape(Capsule())
                            .padding(12)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(MimiTheme.cardBorder, lineWidth: 1))
                }

                // 2. 杂志排版：衬线体日期 + 元信息胶囊
                VStack(alignment: .leading, spacing: 10) {
                    Text(editorialDateString)
                        .font(.system(.subheadline, design: .serif).weight(.medium))
                        .foregroundStyle(MimiTheme.mutedInk)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            Label(timeString, systemImage: "clock")
                                .font(.caption.monospacedDigit().weight(.medium))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(MimiTheme.elevatedSurface)
                                .foregroundStyle(MimiTheme.bodyInk)
                                .clipShape(Capsule())

                            if !currentRecord.locationName.isEmpty {
                                Label(currentRecord.locationName, systemImage: "mappin.and.ellipse")
                                    .font(.caption.weight(.medium))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(MimiTheme.elevatedSurface)
                                    .foregroundStyle(MimiTheme.bodyInk)
                                    .clipShape(Capsule())
                            }

                            Text(currentRecord.category)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(MimiTheme.accentSoft)
                                .foregroundStyle(MimiTheme.accent)
                                .clipShape(Capsule())

                            if !currentRecord.mood.isEmpty {
                                Text(currentRecord.mood)
                                    .font(.caption.weight(.medium))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(MimiTheme.warmAmberSoft)
                                    .foregroundStyle(MimiTheme.warmAmber)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }

                // 3. 标题与正文（24pt Semibold + 16pt Regular, lineSpacing 7, 长按可复制）
                VStack(alignment: .leading, spacing: 14) {
                    if !currentRecord.title.isEmpty {
                        Text(currentRecord.title)
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(MimiTheme.titleInk)
                            .textSelection(.enabled)
                    }

                    Text(unlockedContent ?? currentRecord.content)
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(MimiTheme.bodyInk)
                        .lineSpacing(7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }

                // 4. 嵌入式语音播放卡片
                if !audioMedia.isEmpty {
                    VStack(spacing: 10) {
                        ForEach(audioMedia) { audio in
                            RecordAudioPlayerCard(asset: audio)
                        }
                    }
                }

                // 5. 私密记录解锁卡
                if currentRecord.isPrivate && unlockedContent == nil, let payload = currentRecord.encryptedPayload {
                    MimiCard(style: .tinted) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("私密记录已加密")
                                .font(.headline)
                                .foregroundStyle(MimiTheme.titleInk)
                            MimiInput(placeholder: "输入解锁密码", text: $unlockPass, systemImage: "lock", isSecure: true)
                            MimiButton(title: "解密查看", systemImage: "lock.open") {
                                if let plain = try? SecurityManager.decrypt(payload: payload, password: unlockPass) {
                                    unlockedContent = plain
                                    unlockError = ""
                                } else {
                                    unlockError = "密码错误"
                                }
                            }
                            if !unlockError.isEmpty {
                                Text(unlockError).font(.caption).foregroundStyle(.red)
                            }
                        }
                    }
                }

                // 6. AI 记忆线索脚注（仅当存在真实提取的数据时展示；未整理时保留轻量入口）
                if !annotations.isEmpty || !parsedTags.isEmpty {
                    MimiCard(style: .tinted, padding: 16) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 6) {
                                Image(systemName: "sparkles")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(MimiTheme.warmAmber)
                                Text("AI 整理的记忆线索")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(MimiTheme.titleInk)
                            }

                            if let latest = annotations.first {
                                if !latest.summary.isEmpty {
                                    Text(latest.summary)
                                        .font(.caption)
                                        .foregroundStyle(MimiTheme.bodyInk)
                                        .lineSpacing(4)
                                }
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        if !currentRecord.locationName.isEmpty {
                                            Label(currentRecord.locationName, systemImage: "mappin")
                                                .font(.caption2)
                                                .padding(.horizontal, 9)
                                                .padding(.vertical, 4)
                                                .background(MimiTheme.cardBackground)
                                                .foregroundStyle(MimiTheme.bodyInk)
                                                .clipShape(Capsule())
                                        }
                                        if !latest.suggestedCategory.isEmpty {
                                            Label(latest.suggestedCategory, systemImage: "tag")
                                                .font(.caption2)
                                                .padding(.horizontal, 9)
                                                .padding(.vertical, 4)
                                                .background(MimiTheme.cardBackground)
                                                .foregroundStyle(MimiTheme.accent)
                                                .clipShape(Capsule())
                                        }
                                        ForEach(parsedTags, id: \.self) { tag in
                                            Text("#\(tag)")
                                                .font(.caption2)
                                                .padding(.horizontal, 9)
                                                .padding(.vertical, 4)
                                                .background(MimiTheme.cardBackground)
                                                .foregroundStyle(MimiTheme.bodyInk)
                                                .clipShape(Capsule())
                                        }
                                    }
                                }
                            }
                        }
                    }
                } else if !currentRecord.isPrivate {
                    Button {
                        Task {
                            organizing = true
                            await AIService.shared.organizeRecord(currentRecord, db: db)
                            annotations = db.annotationsForRecord(id: currentRecord.id)
                            organizing = false
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if organizing {
                                ProgressView().controlSize(.small)
                            } else {
                                Image(systemName: "sparkles")
                                    .foregroundStyle(MimiTheme.warmAmber)
                            }
                            Text(organizing ? "正在提取记忆线索..." : "使用 AI 提取记忆线索（不覆盖原文）")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(MimiTheme.bodyInk)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(MimiTheme.mutedInk)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(MimiTheme.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(MimiTheme.cardBorder, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(organizing)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 40)
        }
        .background(MimiTheme.pageBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    db.toggleFavorite(id: currentRecord.id, current: currentRecord.isFavorite)
                } label: {
                    Image(systemName: currentRecord.isFavorite ? "star.fill" : "star")
                        .foregroundStyle(currentRecord.isFavorite ? MimiTheme.warmAmber : MimiTheme.bodyInk)
                }

                Menu {
                    if !currentRecord.isPrivate {
                        Button {
                            showEditor = true
                        } label: {
                            Label("编辑记录", systemImage: "pencil")
                        }
                    }
                    Button(role: .destructive) {
                        showDetailDeleteConfirm = true
                    } label: {
                        Label("删除记录", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(MimiTheme.bodyInk)
                        .frame(width: 32, height: 32)
                }
            }
        }
        .sheet(isPresented: $showEditor) {
            RecordEditorView(editingRecord: currentRecord)
        }
        .fullScreenCover(item: $fullscreenAsset) { asset in
            let idx = visualMedia.firstIndex(where: { $0.id == asset.id }) ?? 0
            FullscreenMediaGalleryViewer(assets: visualMedia, currentIndex: idx)
        }
        .mimiDeleteConfirmation(isPresented: $showDetailDeleteConfirm, isPermanent: false) {
            _ = db.softDeleteRecord(id: currentRecord.id)
            dismiss()
        }
        .onAppear {
            annotations = db.annotationsForRecord(id: currentRecord.id)
        }
    }
}

struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage { parent.onImage(img) }
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}

struct DocumentFilePicker: UIViewControllerRepresentable {
    var onPick: (URL) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.item])
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    class Coordinator: NSObject, UIDocumentPickerDelegate {
        let parent: DocumentFilePicker
        init(_ parent: DocumentFilePicker) { self.parent = parent }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            if let url = urls.first { parent.onPick(url) }
            parent.dismiss()
        }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { parent.dismiss() }
    }
}

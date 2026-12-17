import SwiftUI
import MapKit
import AVFoundation
import AVKit
import Photos

// MARK: - 11. 每日开屏封面选择器
struct DailyCoverPickerSheet: View {
    @EnvironmentObject var db: DatabaseManager
    @Environment(\.dismiss) private var dismiss
    @State private var customTitle = ""
    @State private var selectedPath = ""
    @State private var hidePrivate = true

    var photos: [MediaAsset] {
        db.mediaAssets.filter { $0.mediaType == "photo" && UIImage(contentsOfFile: $0.localPath) != nil }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("封面标题") {
                    TextField("自定义今日封面标题", text: $customTitle)
                    Toggle("自动隐藏私密照片", isOn: $hidePrivate)
                }
                Section("从本地照片库选择封面 (\(photos.count))") {
                    if photos.isEmpty {
                        Text("暂无本地照片，将使用默认主题封面。").foregroundStyle(.secondary)
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8)], spacing: 8) {
                            ForEach(photos) { p in
                                MediaThumbView(asset: p, width: 84, height: 84)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14)
                                            .stroke(selectedPath == p.localPath ? MimiTheme.accent : Color.clear, lineWidth: 3)
                                    )
                                    .onTapGesture { selectedPath = p.localPath }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                if db.todayCover != nil {
                    Section {
                        Button("移除当前置顶封面", role: .destructive) {
                            db.saveTodayCover(mediaPath: "__none__", customTitle: "", hidePrivate: true)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("每日开屏封面")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        db.saveTodayCover(mediaPath: selectedPath, customTitle: customTitle, hidePrivate: hidePrivate)
                        dismiss()
                    }
                }
            }
            .onAppear {
                customTitle = db.todayCover?.customTitle ?? ""
                let existingPath = db.todayCover?.mediaPath ?? ""
                selectedPath = existingPath == "__none__" ? "" : existingPath
                hidePrivate = db.todayCover?.hidePrivate ?? true
            }
        }
    }
}

// MARK: - 12. 人生年度颁奖
struct AnnualAwardsView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var year = Calendar.current.component(.year, from: Date())
    @State private var annualStory = ""
    @State private var generating = false

    private var yearRecords: [LifeRecord] {
        db.records.filter { !$0.isPrivate && $0.occurredAt.hasPrefix("\(year)") }
    }

    private var topLocation: String {
        let locs = yearRecords.map(\.locationName).filter { !$0.isEmpty }
        let grouped = Dictionary(grouping: locs, by: { $0 })
        return grouped.max(by: { $0.value.count < $1.value.count })?.key ?? "暂未标记地点"
    }

    private var busiestMonth: String {
        let months = yearRecords.map { String($0.occurredAt.dropFirst(5).prefix(2)) }
        let grouped = Dictionary(grouping: months, by: { $0 })
        if let m = grouped.max(by: { $0.value.count < $1.value.count })?.key {
            return "\(m)月"
        }
        return "--"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: MimiTheme.sectionSpacing) {
                MimiCard(style: .tinted) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "trophy.fill").font(.title2).foregroundStyle(MimiTheme.warmAmber)
                            Text("\(year) 年度人生颁奖典礼").font(.title3.bold())
                        }
                        Text("全部统计均来自本地 SQLite 真实数据。").font(.caption).foregroundStyle(.secondary)
                    }
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    MimiStatTile(title: "年度记录总数", value: "\(yearRecords.count)", systemImage: "doc.text.fill", tint: MimiTheme.accent)
                    MimiStatTile(title: "最常出现地点", value: topLocation, systemImage: "mappin.circle.fill", tint: MimiTheme.cobalt)
                    MimiStatTile(title: "最多记录月份", value: busiestMonth, systemImage: "calendar", tint: MimiTheme.warmAmber)
                    MimiStatTile(title: "已完成目标", value: "\(db.goals.filter { $0.progressPct >= 100 }.count)", systemImage: "checkmark.seal.fill", tint: .green)
                }

                MimiCard {
                    VStack(alignment: .leading, spacing: 10) {
                        MimiSectionHeader(title: "AI 年度故事", systemImage: "sparkles")
                        MimiButton(title: generating ? "正在撰写..." : "生成 \(year) 年度总结故事", variant: .secondary, isDisabled: generating) {
                            Task {
                                generating = true
                                annualStory = await AIService.shared.generatePeriodSummary(period: "\(year)年度", db: db)
                                generating = false
                            }
                        }
                        if !annualStory.isEmpty {
                            Text(annualStory).font(.subheadline).lineSpacing(4)
                        }
                    }
                }
            }
            .padding(18)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("人生年度颁奖")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 13. 记忆地图动画与足迹回放
struct MemoryMapView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var replayIndex: Int = 0
    @State private var isReplaying = false
    @State private var region = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 30.2741, longitude: 120.1551),
        span: MKCoordinateSpan(latitudeDelta: 4.0, longitudeDelta: 4.0)
    )

    private var geoRecords: [LifeRecord] {
        db.records.filter { !$0.isPrivate && $0.latitude != nil && $0.longitude != nil }.reversed()
    }

    var body: some View {
        VStack(spacing: 14) {
            Map(coordinateRegion: $region, annotationItems: geoRecords) { rec in
                MapMarker(
                    coordinate: CLLocationCoordinate2D(latitude: rec.latitude ?? 0, longitude: rec.longitude ?? 0),
                    tint: MimiTheme.accent
                )
            }
            .frame(height: 360)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(.horizontal, 16)

            MimiCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("足迹回放 (\(geoRecords.count) 个坐标点)").font(.headline)
                        Spacer()
                        Button(isReplaying ? "回放中..." : "开始足迹回放") {
                            startReplay()
                        }
                        .disabled(geoRecords.isEmpty || isReplaying)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(MimiTheme.accent)
                    }
                    if !geoRecords.isEmpty && replayIndex < geoRecords.count {
                        let cur = geoRecords[replayIndex]
                        Text("[\(String(cur.occurredAt.prefix(10)))] \(cur.locationName) · \(cur.title)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else if geoRecords.isEmpty {
                        Text("记录时开启定位授权即可在地图上点亮足迹。").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 16)
            Spacer()
        }
        .padding(.top, 10)
        .background(MimiTheme.pageBackground)
        .navigationTitle("记忆地图")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func startReplay() {
        guard !geoRecords.isEmpty else { return }
        isReplaying = true
        replayIndex = 0
        Task {
            for idx in geoRecords.indices {
                replayIndex = idx
                let r = geoRecords[idx]
                withAnimation(.easeInOut(duration: 0.8)) {
                    region.center = CLLocationCoordinate2D(latitude: r.latitude ?? 0, longitude: r.longitude ?? 0)
                    region.span = MKCoordinateSpan(latitudeDelta: 0.3, longitudeDelta: 0.3)
                }
                try? await Task.sleep(nanoseconds: 1_200_000_000)
            }
            isReplaying = false
        }
    }
}

// MARK: - 14. 人生照片电影 (真实 MP4 合成)
struct PhotoMovieView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var exporting = false
    @State private var exportedURL: URL?
    @State private var statusMessage = ""

    private var photos: [UIImage] {
        db.mediaAssets
            .filter { $0.mediaType == "photo" }
            .compactMap { UIImage(contentsOfFile: $0.localPath) }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: MimiTheme.sectionSpacing) {
                MimiCard(style: .tinted) {
                    VStack(alignment: .leading, spacing: 10) {
                        MimiSectionHeader(title: "人生照片电影工坊", subtitle: "将本地真实照片合成为 MP4 回忆短片", systemImage: "film.fill")
                        Text("当前可用本地照片：\(photos.count) 张")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        MimiButton(title: exporting ? "正在合成 MP4..." : "生成照片电影 (MP4)", systemImage: "video.badge.plus", isDisabled: exporting || photos.isEmpty) {
                            Task { await exportSlideshowMovie() }
                        }
                        if !statusMessage.isEmpty {
                            Text(statusMessage).font(.caption).foregroundStyle(MimiTheme.accent)
                        }
                    }
                }

                if let url = exportedURL {
                    MimiCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("回忆电影预览").font(.headline)
                            VideoPlayer(player: AVPlayer(url: url))
                                .frame(height: 260)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                    }
                }
            }
            .padding(18)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("人生照片电影")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func exportSlideshowMovie() async {
        guard !photos.isEmpty else {
            statusMessage = "暂无照片可合成视频。"
            return
        }
        exporting = true
        let outURL = db.mediaDir.appendingPathComponent("mimi-movie-\(Int(Date().timeIntervalSince1970)).mp4")
        let size = CGSize(width: 720, height: 1280)

        do {
            let writer = try AVAssetWriter(outputURL: outURL, fileType: .mp4)
            let settings: [String: Any] = [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: Int(size.width),
                AVVideoHeightKey: Int(size.height)
            ]
            let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
            let adaptor = AVAssetWriterInputPixelBufferAdaptor(
                assetWriterInput: input,
                sourcePixelBufferAttributes: [
                    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
                    kCVPixelBufferWidthKey as String: Int(size.width),
                    kCVPixelBufferHeightKey as String: Int(size.height)
                ]
            )
            writer.add(input)
            writer.startWriting()
            writer.startSession(atSourceTime: .zero)

            for (idx, img) in photos.prefix(12).enumerated() {
                while !input.isReadyForMoreMediaData {
                    try? await Task.sleep(nanoseconds: 20_000_000)
                }
                if let buf = pixelBuffer(from: img, size: size) {
                    let pts = CMTime(value: CMTimeValue(idx * 2), timescale: 1)
                    adaptor.append(buf, withPresentationTime: pts)
                }
            }
            input.markAsFinished()
            await writer.finishWriting()

            if writer.status == .completed {
                exportedURL = outURL
                if let data = try? Data(contentsOf: outURL) {
                    db.saveMediaAsset(mediaType: "video", fileName: outURL.lastPathComponent, data: data, localPath: outURL.path)
                }
                statusMessage = "照片电影已合成并保存：\(outURL.lastPathComponent)"
            } else {
                statusMessage = "合成失败：\(writer.error?.localizedDescription ?? "未知错误")"
            }
        } catch {
            statusMessage = "合成失败：\(error.localizedDescription)"
        }
        exporting = false
    }

    private func pixelBuffer(from image: UIImage, size: CGSize) -> CVPixelBuffer? {
        var pb: CVPixelBuffer?
        let attrs = [kCVPixelBufferCGImageCompatibilityKey: true, kCVPixelBufferCGBitmapContextCompatibilityKey: true] as CFDictionary
        CVPixelBufferCreate(kCFAllocatorDefault, Int(size.width), Int(size.height), kCVPixelFormatType_32ARGB, attrs, &pb)
        guard let buffer = pb else { return nil }
        CVPixelBufferLockBaseAddress(buffer, [])
        if let ctx = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: Int(size.width),
            height: Int(size.height),
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
        ), let cg = image.cgImage {
            ctx.setFillColor(UIColor.black.cgColor)
            ctx.fill(CGRect(origin: .zero, size: size))
            let ratio = min(size.width / CGFloat(cg.width), size.height / CGFloat(cg.height))
            let w = CGFloat(cg.width) * ratio
            let h = CGFloat(cg.height) * ratio
            ctx.draw(cg, in: CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h))
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])
        return buffer
    }
}

// MARK: - 15. 个人数字展厅
struct DigitalExhibitionView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var showCreate = false
    @State private var title = ""
    @State private var subtitle = ""
    @State private var theme = "我的成长"
    @State private var pendingDeleteEx: DigitalExhibition? = nil

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: MimiTheme.sectionSpacing) {
                MimiButton(title: "新建个人主题展厅", systemImage: "plus.rectangle.on.folder") {
                    showCreate = true
                }

                if db.exhibitions.isEmpty {
                    MimiCard { MimiEmptyState(systemImage: "photo.artframe", title: "暂无自定义展厅", subtitle: "创建童年、家庭、旅行或年度记忆专题展厅。") }
                } else {
                    ForEach(db.exhibitions) { ex in
                        MimiCard {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(ex.theme).font(.caption.bold()).foregroundStyle(MimiTheme.accent)
                                    Text(ex.title).font(.title3.bold())
                                    if !ex.subtitle.isEmpty {
                                        Text(ex.subtitle).font(.subheadline).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Menu {
                                    Button(role: .destructive) { pendingDeleteEx = ex } label: {
                                        Label("删除展厅", systemImage: "trash")
                                    }
                                } label: {
                                    Image(systemName: "ellipsis.circle")
                                        .foregroundStyle(.secondary)
                                        .frame(width: 32, height: 32)
                                }
                            }
                        }
                    }
                }
            }
            .padding(18)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("个人数字展厅")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            pendingDeleteEx.map { "确定删除数字展厅「\($0.title)」吗？" } ?? "确定删除吗？",
            isPresented: Binding(get: { pendingDeleteEx != nil }, set: { if !$0 { pendingDeleteEx = nil } }),
            titleVisibility: .visible
        ) {
            Button("移入回收站", role: .destructive) {
                if let ex = pendingDeleteEx {
                    _ = db.softDeleteEntity(kind: .exhibition, id: ex.id)
                    pendingDeleteEx = nil
                }
            }
            Button("取消", role: .cancel) { pendingDeleteEx = nil }
        }
        .sheet(isPresented: $showCreate) {
            NavigationStack {
                Form {
                    TextField("展厅标题", text: $title)
                    TextField("副标题描述", text: $subtitle)
                    Picker("展厅主题", selection: $theme) {
                        Text("我的童年").tag("我的童年")
                        Text("我的家庭").tag("我的家庭")
                        Text("我的旅行").tag("我的旅行")
                        Text("我的成长").tag("我的成长")
                        Text("年度记忆").tag("年度记忆")
                    }
                }
                .navigationTitle("创建数字展厅")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("取消") { showCreate = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("创建") {
                            let cover = db.mediaAssets.first(where: { $0.mediaType == "photo" })?.localPath ?? ""
                            db.addExhibition(title: title, subtitle: subtitle, theme: theme, coverPath: cover, itemIds: [])
                            title = ""; subtitle = ""
                            showCreate = false
                        }
                        .disabled(title.isEmpty)
                    }
                }
            }
        }
    }
}

// MARK: - 沉浸式照片/视频全屏连续浏览器 (支持左右滑动、缩放与删除)
struct FullscreenMediaGalleryViewer: View {
    @EnvironmentObject private var db: DatabaseManager
    @Environment(\.dismiss) private var dismiss

    @State private var viewerAssets: [MediaAsset]
    @State var currentIndex: Int
    @State private var scale: CGFloat = 1.0
    @State private var showDeleteConfirm = false
    @State private var deleteError: String? = nil
    @State private var toastMessage: String? = nil
    @State private var isDeleting = false

    init(assets: [MediaAsset], currentIndex: Int) {
        _viewerAssets = State(initialValue: assets)
        _currentIndex = State(initialValue: min(max(0, currentIndex), max(0, assets.count - 1)))
    }

    private var currentAsset: MediaAsset? {
        guard !viewerAssets.isEmpty, currentIndex >= 0, currentIndex < viewerAssets.count else { return nil }
        return viewerAssets[currentIndex]
    }

    private var linkedRecord: LifeRecord? {
        guard let rid = currentAsset?.recordId else { return nil }
        return db.records.first { $0.id == rid }
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            if viewerAssets.isEmpty {
                ProgressView().tint(.white)
            } else {
                TabView(selection: $currentIndex) {
                    ForEach(Array(viewerAssets.enumerated()), id: \.element.id) { idx, asset in
                        ZStack(alignment: .bottomLeading) {
                            if asset.mediaType == "video" {
                                VideoPlayer(player: AVPlayer(url: URL(fileURLWithPath: asset.localPath)))
                            } else if let img = UIImage(contentsOfFile: asset.localPath) {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFit()
                                    .scaleEffect(scale)
                                    .gesture(
                                        MagnificationGesture()
                                            .onChanged { v in scale = max(1.0, min(v, 4.0)) }
                                            .onEnded { _ in withAnimation(.spring()) { scale = 1.0 } }
                                    )
                            } else {
                                VStack(spacing: 10) {
                                    Image(systemName: "photo.badge.exclamationmark")
                                        .font(.largeTitle)
                                        .foregroundStyle(.white.opacity(0.6))
                                    Text("本地媒体文件不存在")
                                        .font(.caption)
                                        .foregroundStyle(.white.opacity(0.6))
                                }
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text(asset.fileName).font(.subheadline.bold()).foregroundStyle(.white)
                                Text("\(String(asset.createdAt.prefix(16)).replacingOccurrences(of: "T", with: " ")) · \(asset.fileSize / 1024) KB")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.75))
                            }
                            .padding(20)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(LinearGradient(colors: [.clear, Color.black.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                        }
                        .tag(idx)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .automatic))
            }

            HStack(spacing: 12) {
                if currentAsset != nil {
                    Button {
                        showDeleteConfirm = true
                    } label: {
                        Image(systemName: "trash.circle.fill")
                            .font(.title)
                            .foregroundStyle(.white.opacity(0.9), Color.red.opacity(0.85))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                }

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title)
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
            }
            .padding(.top, 16)
            .padding(.trailing, 16)

            if let toast = toastMessage {
                VStack {
                    Spacer()
                    Text(toast)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Color.black.opacity(0.78))
                        .clipShape(Capsule())
                        .padding(.bottom, 70)
                }
                .frame(maxWidth: .infinity)
                .transition(.opacity)
            }
        }
        .confirmationDialog(
            currentAsset.map { "确定删除\($0.mediaType == "video" ? "视频" : "照片")「\($0.fileName)」吗？" } ?? "确定删除该媒体吗？",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            if let rec = linkedRecord {
                Button("删除整条生活记录（含全部附件）", role: .destructive) {
                    guard !isDeleting else { return }
                    isDeleting = true
                    defer { isDeleting = false }
                    if let err = db.softDeleteRecord(id: rec.id) {
                        deleteError = err
                    } else {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        withAnimation(.spring()) {
                            viewerAssets.removeAll { $0.recordId == rec.id }
                            if viewerAssets.isEmpty {
                                dismiss()
                            } else if currentIndex >= viewerAssets.count {
                                currentIndex = viewerAssets.count - 1
                            }
                        }
                        showViewerToast("已将整条记录移入回收站")
                    }
                }
                Button("仅移除此附件（保留文字）", role: .destructive) {
                    deleteOnlyCurrentAsset()
                }
            } else {
                Button("移入回收站", role: .destructive) {
                    deleteOnlyCurrentAsset()
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text(linkedRecord != nil ? "该媒体关联了生活记录「\(linkedRecord?.title.isEmpty == false ? linkedRecord!.title : "生活片段")」，建议整条移入回收站以保持图文完整。" : "删除后将移入「设置 → 存储管理与回收站」，可随时恢复。")
        }
        .alert("删除失败", isPresented: Binding(get: { deleteError != nil }, set: { if !$0 { deleteError = nil } })) {
            Button("确定", role: .cancel) { deleteError = nil }
        } message: {
            Text(deleteError ?? "未知错误")
        }
    }

    private func deleteOnlyCurrentAsset() {
        guard !isDeleting, let target = currentAsset else { return }
        isDeleting = true
        defer { isDeleting = false }
        if let err = db.softDeleteMediaAsset(id: target.id) {
            deleteError = err
        } else {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            withAnimation(.spring()) {
                viewerAssets.removeAll { $0.id == target.id }
                if viewerAssets.isEmpty {
                    dismiss()
                } else if currentIndex >= viewerAssets.count {
                    currentIndex = viewerAssets.count - 1
                }
            }
            showViewerToast("已移入回收站")
        }
    }

    private func showViewerToast(_ text: String) {
        toastMessage = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            withAnimation { if toastMessage == text { toastMessage = nil } }
        }
    }
}

struct FullscreenMediaViewer: View {
    let asset: MediaAsset
    var body: some View {
        FullscreenMediaGalleryViewer(assets: [asset], currentIndex: 0)
    }
}

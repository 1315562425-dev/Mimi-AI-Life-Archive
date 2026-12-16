import SwiftUI
import PhotosUI
import AVFoundation
import UniformTypeIdentifiers

// MARK: - 无干扰白纸书写新建/编辑页 (RecordEditorView)
struct RecordEditorView: View {
    @EnvironmentObject var db: DatabaseManager
    @EnvironmentObject var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    let editingRecord: LifeRecord?

    @StateObject private var locMgr = LocationManager.shared
    @FocusState private var focusedField: Field?
    private enum Field { case title, body }

    @State private var title: String = ""
    @State private var content: String = ""
    @State private var occurredDate: Date = Date()
    @State private var location: String = ""
    @State private var category: String = "日常"
    @State private var mood: String = ""
    @State private var selectedType: RecordType = .text
    @State private var isPrivate: Bool = false
    @State private var passphrase: String = ""

    @State private var attachedAssets: [MediaAsset] = []
    @State private var newlyCreatedAssetIds: [String] = []
    @State private var removedExistingAssetIds: [String] = []

    @State private var selectedPhoto: PhotosPickerItem?
    @State private var showCamera = false
    @State private var showDocPicker = false
    @State private var showDatePickerSheet = false
    @State private var showLocationSheet = false
    @State private var showCategorySheet = false
    @State private var showDiscardConfirm = false

    @State private var audioRecorder: AVAudioRecorder?
    @State private var activeRecordingURL: URL?
    @State private var isRecording = false

    @State private var aiWorking = false
    @State private var statusBanner: String? = nil
    @State private var isSaving = false

    init(editingRecord: LifeRecord? = nil) {
        self.editingRecord = editingRecord
    }

    private var visualMedia: [MediaAsset] {
        attachedAssets.filter { $0.mediaType == "photo" || $0.mediaType == "video" || $0.mediaType == "file" }
    }

    private var audioMedia: [MediaAsset] {
        attachedAssets.filter { $0.mediaType == "audio" }
    }

    private var canSave: Bool {
        let hasText = !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                      !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return (hasText || !attachedAssets.isEmpty) && !isSaving
    }

    private var hasUnsavedChanges: Bool {
        if let rec = editingRecord {
            return title != rec.title ||
                   content != rec.content ||
                   location != rec.locationName ||
                   category != rec.category ||
                   mood != rec.mood ||
                   !newlyCreatedAssetIds.isEmpty ||
                   !removedExistingAssetIds.isEmpty
        }
        return !title.isEmpty || !content.isEmpty || !attachedAssets.isEmpty || !location.isEmpty
    }

    private var formattedDatePill: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy/MM/dd HH:mm"
        return f.string(from: occurredDate)
    }

    var body: some View {
        ZStack {
            MimiTheme.pageBackground.ignoresSafeArea()

            VStack(spacing: 0) {
                topActionBar

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        // 无边框白纸标题
                        TextField("给这一刻起个标题（选填）...", text: $title, axis: .vertical)
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(MimiTheme.titleInk)
                            .focused($focusedField, equals: .title)
                            .submitLabel(.next)
                            .onSubmit { focusedField = .body }

                        // 无边框白纸正文画布
                        ZStack(alignment: .topLeading) {
                            if content.isEmpty {
                                Text("写下此刻的想法、日常或心情...")
                                    .font(.system(size: 16))
                                    .foregroundStyle(MimiTheme.mutedInk)
                                    .padding(.top, 8)
                                    .padding(.leading, 4)
                                    .allowsHitTesting(false)
                            }
                            TextEditor(text: $content)
                                .font(.system(size: 16))
                                .foregroundStyle(MimiTheme.bodyInk)
                                .lineSpacing(6)
                                .scrollContentBackground(.hidden)
                                .frame(minHeight: 190)
                                .focused($focusedField, equals: .body)
                        }

                        // 轻量状态提示
                        if let statusBanner {
                            Text(statusBanner)
                                .font(.caption)
                                .foregroundStyle(MimiTheme.accent)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(MimiTheme.accentSoft)
                                .clipShape(Capsule())
                        }

                        // 元数据轻胶囊（地点 / 分类 / 心情 / 私密）
                        if !location.isEmpty || category != "日常" || !mood.isEmpty || isPrivate {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    Label(category, systemImage: "tag")
                                        .font(.caption.weight(.medium))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(MimiTheme.elevatedSurface)
                                        .foregroundStyle(MimiTheme.accent)
                                        .clipShape(Capsule())
                                    if !location.isEmpty {
                                        Label(location, systemImage: "mappin.and.ellipse")
                                            .font(.caption)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(MimiTheme.elevatedSurface)
                                            .foregroundStyle(MimiTheme.bodyInk)
                                            .clipShape(Capsule())
                                    }
                                    if !mood.isEmpty {
                                        Label(mood, systemImage: "face.smiling")
                                            .font(.caption)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(MimiTheme.warmAmberSoft)
                                            .foregroundStyle(MimiTheme.warmAmber)
                                            .clipShape(Capsule())
                                    }
                                    if isPrivate {
                                        Label("私密加密", systemImage: "lock.fill")
                                            .font(.caption)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(MimiTheme.elevatedSurface)
                                            .foregroundStyle(MimiTheme.bodyInk)
                                            .clipShape(Capsule())
                                    }
                                }
                            }
                        }

                        // 内联照片/视频缩略图网格
                        if !visualMedia.isEmpty {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 10)], spacing: 10) {
                                ForEach(visualMedia) { asset in
                                    ZStack(alignment: .topTrailing) {
                                        MediaThumbView(asset: asset, width: 88, height: 88)
                                        Button {
                                            removeAttachment(asset)
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .font(.subheadline)
                                                .foregroundStyle(.white, Color.black.opacity(0.65))
                                                .frame(width: 28, height: 28)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                        .padding(2)
                                    }
                                }

                                PhotosPicker(selection: $selectedPhoto, matching: .any(of: [.images, .videos])) {
                                    VStack(spacing: 4) {
                                        Image(systemName: "plus")
                                            .font(.title3.weight(.medium))
                                        Text("继续添加")
                                            .font(.caption2)
                                    }
                                    .foregroundStyle(MimiTheme.mutedInk)
                                    .frame(width: 88, height: 88)
                                    .background(MimiTheme.elevatedSurface.opacity(0.5))
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(MimiTheme.mutedInk.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                                    )
                                }
                            }
                            .padding(.top, 4)
                        }

                        // 内联语音胶囊预览
                        if !audioMedia.isEmpty {
                            VStack(spacing: 8) {
                                ForEach(audioMedia) { audio in
                                    HStack(spacing: 10) {
                                        RecordAudioPlayerCard(asset: audio, compact: true)
                                        Button {
                                            removeAttachment(audio)
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .foregroundStyle(MimiTheme.mutedInk)
                                                .frame(width: 32, height: 32)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 100)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            floatingAccessoryBar
        }
        .onAppear {
            loadInitialData()
        }
        .onChange(of: selectedPhoto) { item in
            Task { await handleSelectedPhoto(item) }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { image in
                saveCameraImage(image)
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showDocPicker) {
            DocumentFilePicker { url in
                importDocument(url)
            }
        }
        .sheet(isPresented: $showDatePickerSheet) {
            datePickerSheet
        }
        .sheet(isPresented: $showLocationSheet) {
            locationSheet
        }
        .sheet(isPresented: $showCategorySheet) {
            categorySheet
        }
        .confirmationDialog("放弃未保存的内容吗？", isPresented: $showDiscardConfirm, titleVisibility: .visible) {
            Button("放弃修改", role: .destructive) {
                cleanupUnsavedDrafts()
                dismiss()
            }
            Button("继续编辑", role: .cancel) {}
        }
    }

    // MARK: - 极简顶部操作栏
    private var topActionBar: some View {
        HStack {
            Button("取消") {
                if hasUnsavedChanges {
                    showDiscardConfirm = true
                } else {
                    dismiss()
                }
            }
            .font(.subheadline)
            .foregroundStyle(MimiTheme.bodyInk)
            .frame(minWidth: 48, alignment: .leading)

            Spacer()

            Button {
                showDatePickerSheet = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "calendar")
                        .font(.caption2)
                    Text(formattedDatePill)
                        .font(.caption.monospacedDigit().weight(.medium))
                }
                .foregroundStyle(MimiTheme.bodyInk)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(MimiTheme.elevatedSurface)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                saveRecord()
            } label: {
                Text(isSaving ? "保存中" : "保存")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 7)
                    .background(MimiTheme.forestGreen)
                    .clipShape(Capsule())
                    .opacity(canSave ? 1.0 : 0.42)
            }
            .disabled(!canSave)
            .frame(minWidth: 48, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(MimiTheme.pageBackground)
    }

    // MARK: - 键盘上方悬浮毛玻璃工具栏
    private var floatingAccessoryBar: some View {
        HStack(spacing: 6) {
            PhotosPicker(selection: $selectedPhoto, matching: .any(of: [.images, .videos])) {
                accessoryIcon("photo.on.rectangle")
            }

            Button { openCameraWithPermission() } label: {
                accessoryIcon("camera")
            }

            Button { toggleVoiceRecording() } label: {
                Image(systemName: isRecording ? "stop.circle.fill" : "mic")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(isRecording ? .red : MimiTheme.bodyInk)
                    .frame(width: 38, height: 38)
            }

            Button { showLocationSheet = true } label: {
                accessoryIcon("mappin.and.ellipse", active: !location.isEmpty)
            }

            Button { showCategorySheet = true } label: {
                accessoryIcon("tag", active: category != "日常" || !mood.isEmpty || isPrivate)
            }

            Button { runAIDraftAssist() } label: {
                if aiWorking {
                    ProgressView().frame(width: 38, height: 38)
                } else {
                    accessoryIcon("sparkles", active: false)
                }
            }
            .disabled(aiWorking || content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            Spacer()

            Button {
                focusedField = nil
            } label: {
                accessoryIcon("keyboard.chevron.compact.down")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial)
        .background(MimiTheme.cardBackground.opacity(0.75))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(MimiTheme.cardBorder, lineWidth: 1))
        .shadow(color: MimiTheme.cardShadow, radius: 10, x: 0, y: 4)
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
    }

    private func accessoryIcon(_ name: String, active: Bool = false) -> some View {
        Image(systemName: name)
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(active ? MimiTheme.accent : MimiTheme.bodyInk)
            .frame(width: 38, height: 38)
            .contentShape(Rectangle())
    }

    // MARK: - Sub-sheets
    private var datePickerSheet: some View {
        NavigationStack {
            VStack {
                DatePicker("选择日期与时间", selection: $occurredDate, displayedComponents: [.date, .hourAndMinute])
                    .datePickerStyle(.graphical)
                    .padding()
                Spacer()
            }
            .navigationTitle("记录时间")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { showDatePickerSheet = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var locationSheet: some View {
        NavigationStack {
            Form {
                Section("地点标注") {
                    TextField("输入地点名称", text: $location)
                    if !locMgr.currentLocationName.isEmpty {
                        Button("使用当前位置：\(locMgr.currentLocationName)") {
                            location = locMgr.currentLocationName
                        }
                    } else {
                        Button("获取当前位置") { locMgr.requestCurrentLocation() }
                    }
                    if !location.isEmpty {
                        Button("清除地点", role: .destructive) { location = "" }
                    }
                }
            }
            .navigationTitle("地点")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { showLocationSheet = false }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private var categorySheet: some View {
        NavigationStack {
            Form {
                Section("记录类型与展厅分类") {
                    Picker("类型", selection: $selectedType) {
                        ForEach(RecordType.allCases) { t in Text(t.displayName).tag(t) }
                    }
                    TextField("分类（如：日常、旅行、家庭、工作）", text: $category)
                    TextField("此刻心情（可选）", text: $mood)
                }
                if editingRecord == nil {
                    Section("隐私保护") {
                        Toggle("设为私密加密记录", isOn: $isPrivate)
                        if isPrivate {
                            SecureField("设置解锁密码", text: $passphrase)
                        }
                    }
                }
                Section("其他附件") {
                    Button {
                        showCategorySheet = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            showDocPicker = true
                        }
                    } label: {
                        Label("导入本地文件 / PDF", systemImage: "doc")
                    }
                }
            }
            .navigationTitle("标签与分类")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { showCategorySheet = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    // MARK: - Actions & Persistence
    private func loadInitialData() {
        if let rec = editingRecord {
            title = rec.title
            content = rec.content
            location = rec.locationName
            category = rec.category
            mood = rec.mood
            selectedType = RecordType(rawValue: rec.recordType) ?? .text
            isPrivate = rec.isPrivate
            occurredDate = ISO8601DateFormatter().date(from: rec.occurredAt) ?? Date()
            attachedAssets = db.mediaForRecord(id: rec.id)
        }
    }

    private func saveRecord() {
        guard canSave else { return }
        isSaving = true
        defer { isSaving = false }

        let finalLoc = location.isEmpty ? locMgr.currentLocationName : location
        let finalContent = content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !attachedAssets.isEmpty
            ? (title.isEmpty ? "媒体记忆记录" : title)
            : content

        for removedId in removedExistingAssetIds {
            _ = db.softDeleteMediaAsset(id: removedId)
        }

        if let rec = editingRecord {
            db.updateRecord(
                id: rec.id,
                title: title,
                content: finalContent,
                location: finalLoc,
                category: category,
                mood: mood,
                occurredAt: occurredDate,
                attachmentIds: newlyCreatedAssetIds
            )
        } else {
            db.addRecord(
                type: selectedType,
                title: title,
                content: finalContent,
                location: finalLoc,
                latitude: locMgr.latitude,
                longitude: locMgr.longitude,
                category: category,
                mood: mood,
                isPrivate: isPrivate,
                passphrase: passphrase,
                occurredAt: occurredDate,
                attachmentIds: newlyCreatedAssetIds
            )
        }
        dismiss()
    }

    private func removeAttachment(_ asset: MediaAsset) {
        withAnimation(.spring()) {
            attachedAssets.removeAll { $0.id == asset.id }
        }
        if newlyCreatedAssetIds.contains(asset.id) {
            newlyCreatedAssetIds.removeAll { $0 == asset.id }
            _ = db.permanentDeleteMediaAsset(id: asset.id)
        } else {
            removedExistingAssetIds.append(asset.id)
        }
    }

    private func cleanupUnsavedDrafts() {
        for aid in newlyCreatedAssetIds {
            _ = db.permanentDeleteMediaAsset(id: aid)
        }
        newlyCreatedAssetIds.removeAll()
    }

    private func handleSelectedPhoto(_ item: PhotosPickerItem?) async {
        guard let item = item else { return }
        let isVideo = item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) })
        let ext = item.supportedContentTypes.first?.preferredFilenameExtension ?? (isVideo ? "mov" : "jpg")
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                statusBanner = "无法读取所选媒体数据"
                return
            }
            let mediaType = isVideo ? "video" : "photo"
            let name = "\(UUID().uuidString).\(ext)"
            let dest = db.mediaDir.appendingPathComponent(name)
            try data.write(to: dest, options: .atomic)
            if let saved = db.saveMediaAsset(mediaType: mediaType, fileName: name, data: data, localPath: dest.path) {
                if !attachedAssets.contains(where: { $0.id == saved.id }) {
                    attachedAssets.append(saved)
                }
                if !newlyCreatedAssetIds.contains(saved.id) {
                    newlyCreatedAssetIds.append(saved.id)
                }
                statusBanner = "已添加\(isVideo ? "视频" : "照片") (\(data.count / 1024) KB)"
            } else {
                try? FileManager.default.removeItem(at: dest)
                statusBanner = "数据库保存失败"
            }
        } catch {
            statusBanner = "导入失败：\(error.localizedDescription)"
        }
    }

    private func saveCameraImage(_ image: UIImage) {
        guard let data = image.jpegData(compressionQuality: 0.85) else { return }
        let name = "\(UUID().uuidString).jpg"
        let dest = db.mediaDir.appendingPathComponent(name)
        do {
            try data.write(to: dest, options: .atomic)
            if let saved = db.saveMediaAsset(mediaType: "photo", fileName: name, data: data, localPath: dest.path) {
                attachedAssets.append(saved)
                newlyCreatedAssetIds.append(saved.id)
                statusBanner = "已保存相机照片"
            } else {
                try? FileManager.default.removeItem(at: dest)
            }
        } catch {
            statusBanner = "写入相机照片失败：\(error.localizedDescription)"
        }
    }

    private func importDocument(_ url: URL) {
        if url.startAccessingSecurityScopedResource() {
            defer { url.stopAccessingSecurityScopedResource() }
            do {
                let data = try Data(contentsOf: url)
                let dest = db.mediaDir.appendingPathComponent("\(UUID().uuidString)_\(url.lastPathComponent)")
                try data.write(to: dest, options: .atomic)
                if let saved = db.saveMediaAsset(mediaType: "file", fileName: url.lastPathComponent, data: data, localPath: dest.path) {
                    attachedAssets.append(saved)
                    newlyCreatedAssetIds.append(saved.id)
                    statusBanner = "已导入：\(url.lastPathComponent)"
                } else {
                    try? FileManager.default.removeItem(at: dest)
                }
            } catch {
                statusBanner = "文件导入失败：\(error.localizedDescription)"
            }
        }
    }

    private func openCameraWithPermission() {
        focusedField = nil
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            // 模拟器或无相机设备时安全回退到相册或提示
            showCamera = true
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showCamera = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    if granted {
                        showCamera = true
                    } else {
                        statusBanner = "未获得相机权限，请在系统设置中开启"
                    }
                }
            }
        case .denied, .restricted:
            statusBanner = "相机权限已关闭，请在「设置 → 隐私与安全性 → 相机」中开启"
        @unknown default:
            statusBanner = "当前设备无法访问相机"
        }
    }

    private func toggleVoiceRecording() {
        focusedField = nil
        if isRecording {
            audioRecorder?.stop()
            isRecording = false
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            if let url = activeRecordingURL, let data = try? Data(contentsOf: url), !data.isEmpty {
                if let saved = db.saveMediaAsset(mediaType: "audio", fileName: url.lastPathComponent, data: data, localPath: url.path) {
                    attachedAssets.append(saved)
                    newlyCreatedAssetIds.append(saved.id)
                    statusBanner = "语音录音已添加 (\(max(1, data.count / 1024)) KB)"
                }
            } else {
                statusBanner = "未录到有效语音数据"
            }
            activeRecordingURL = nil
            return
        }

        let session = AVAudioSession.sharedInstance()
        switch session.recordPermission {
        case .granted:
            startAudioRecording(session: session)
        case .undetermined:
            session.requestRecordPermission { granted in
                Task { @MainActor in
                    if granted {
                        startAudioRecording(session: session)
                    } else {
                        statusBanner = "未获得麦克风权限，请在系统设置中开启"
                    }
                }
            }
        case .denied:
            statusBanner = "麦克风权限已关闭，请在「设置 → 隐私与安全性 → 麦克风」中开启"
        @unknown default:
            statusBanner = "当前设备无法访问麦克风"
        }
    }

    private func startAudioRecording(session: AVAudioSession) {
        do {
            try FileManager.default.createDirectory(at: db.mediaDir, withIntermediateDirectories: true)
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)
            let url = db.mediaDir.appendingPathComponent("\(UUID().uuidString).m4a")
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44100,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
            ]
            let recorder = try AVAudioRecorder(url: url, settings: settings)
            guard recorder.prepareToRecord(), recorder.record() else {
                statusBanner = "启动录音器失败，请重试"
                return
            }
            audioRecorder = recorder
            activeRecordingURL = url
            isRecording = true
            statusBanner = "正在录制语音..."
        } catch {
            isRecording = false
            statusBanner = "录音初始化失败：\(error.localizedDescription)"
        }
    }

    private func runAIDraftAssist() {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        aiWorking = true
        Task {
            let suggestion = await AIService.shared.suggestDraftTitle(content: trimmed)
            await MainActor.run {
                aiWorking = false
                if let cleanTitle = suggestion, !cleanTitle.isEmpty {
                    if title.isEmpty {
                        title = cleanTitle
                        statusBanner = "已填入 AI 建议标题"
                    } else {
                        statusBanner = "AI 建议：\(cleanTitle)"
                    }
                } else {
                    statusBanner = "AI 未配置或暂不可用"
                }
            }
        }
    }
}

// MARK: - 嵌入式语音播放卡片 (RecordAudioPlayerCard)
struct RecordAudioPlayerCard: View {
    let asset: MediaAsset
    var compact: Bool = false

    @State private var player: AVAudioPlayer?
    @State private var isPlaying = false
    @State private var currentTime: TimeInterval = 0
    @State private var duration: TimeInterval = 0
    @State private var timer: Timer?

    var body: some View {
        HStack(spacing: 12) {
            Button {
                togglePlayback()
            } label: {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(MimiTheme.forestGreen)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(compact ? "语音备忘" : asset.fileName)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(MimiTheme.titleInk)
                        .lineLimit(1)
                    Spacer()
                    Text("\(formatTime(currentTime)) / \(formatTime(duration))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(MimiTheme.mutedInk)
                }

                GeometryReader { geo in
                    let pct = duration > 0 ? min(1, max(0, currentTime / duration)) : 0
                    ZStack(alignment: .leading) {
                        Capsule().fill(MimiTheme.elevatedSurface).frame(height: 4)
                        Capsule().fill(MimiTheme.forestGreen).frame(width: geo.size.width * pct, height: 4)
                    }
                }
                .frame(height: 4)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(MimiTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(MimiTheme.cardBorder, lineWidth: 1))
        .onAppear { prepareAudio() }
        .onDisappear { stopPlayback() }
    }

    private func prepareAudio() {
        let url = URL(fileURLWithPath: asset.localPath)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        if let p = try? AVAudioPlayer(contentsOf: url) {
            p.prepareToPlay()
            player = p
            duration = p.duration
        }
    }

    private func togglePlayback() {
        if player == nil { prepareAudio() }
        guard let p = player else { return }
        if isPlaying {
            p.pause()
            isPlaying = false
            timer?.invalidate()
        } else {
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try? AVAudioSession.sharedInstance().setActive(true)
            p.play()
            isPlaying = true
            timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { _ in
                currentTime = p.currentTime
                if !p.isPlaying {
                    isPlaying = false
                    currentTime = 0
                    timer?.invalidate()
                }
            }
        }
    }

    private func stopPlayback() {
        timer?.invalidate()
        player?.stop()
        isPlaying = false
    }

    private func formatTime(_ sec: TimeInterval) -> String {
        let s = max(0, Int(sec.rounded()))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }
}

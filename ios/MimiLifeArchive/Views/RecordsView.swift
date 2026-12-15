import SwiftUI
import PhotosUI
import AVFoundation
import UniformTypeIdentifiers
import MapKit

enum RecordsDisplayMode: String, CaseIterable, Identifiable {
    case timeline = "时间线"
    case calendar = "日历"
    case map = "地图"
    var id: String { rawValue }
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
    @State private var mediaNotice = ""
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
            VStack(spacing: 0) {
                Picker("浏览方式", selection: $displayMode) {
                    ForEach(RecordsDisplayMode.allCases) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)

                if displayMode == .timeline {
                    timelineList
                } else if displayMode == .calendar {
                    calendarView
                } else {
                    mapView
                }
            }
            .background(MimiTheme.pageBackground)
            .searchable(text: $searchText, prompt: "搜索标题、正文、地点、分类...")
            .navigationTitle("记录中心")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        withAnimation { onlyFavorites.toggle() }
                    } label: {
                        Image(systemName: onlyFavorites ? "star.fill" : "star")
                            .foregroundStyle(onlyFavorites ? MimiTheme.warmAmber : .primary)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        locMgr.requestCurrentLocation()
                        showComposer = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(MimiTheme.accent)
                    }
                }
            }
            .sheet(isPresented: $showComposer) {
                composerSheet
            }
        }
    }

    private var timelineList: some View {
        List {
            if filtered.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "tray")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                    Text("暂无符合条件的记录")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
                .listRowBackground(Color.clear)
            } else {
                ForEach(filtered) { rec in
                    NavigationLink {
                        RecordDetailView(record: rec)
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: RecordType(rawValue: rec.recordType)?.systemImage ?? "doc.text")
                                .font(.body)
                                .foregroundStyle(MimiTheme.accent)
                                .frame(width: 32, height: 32)
                                .background(MimiTheme.accentSoft)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(rec.title.isEmpty ? "无标题" : rec.title)
                                        .font(.headline)
                                    if rec.isFavorite {
                                        Image(systemName: "star.fill")
                                            .font(.caption)
                                            .foregroundStyle(MimiTheme.warmAmber)
                                    }
                                    Spacer()
                                    Text(rec.category)
                                        .font(.caption)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(Color(uiColor: .tertiarySystemFill))
                                        .clipShape(Capsule())
                                }
                                Text(rec.content)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                                HStack(spacing: 8) {
                                    Text(String(rec.occurredAt.prefix(16)).replacingOccurrences(of: "T", with: " "))
                                    if !rec.locationName.isEmpty {
                                        Label(rec.locationName, systemImage: "mappin")
                                    }
                                }
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            db.softDeleteRecord(id: rec.id)
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                        Button {
                            db.toggleFavorite(id: rec.id, current: rec.isFavorite)
                        } label: {
                            Label(rec.isFavorite ? "取消收藏" : "收藏", systemImage: "star")
                        }
                        .tint(.orange)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private var calendarView: some View {
        let now = Date()
        let cal = Calendar.current
        let ymPrefix = String(DatabaseManager.nowISO().prefix(7))
        let daysInMonth = cal.range(of: .day, in: .month, for: now)?.count ?? 30
        let recordDays = Set(db.records.filter { $0.occurredAt.hasPrefix(ymPrefix) }.compactMap { Int($0.occurredAt.dropFirst(8).prefix(2)) })

        return VStack(spacing: 12) {
            HStack {
                Text("本月 (\(ymPrefix))")
                    .font(.headline)
                Spacer()
                if !selectedDatePrefix.isEmpty {
                    Button("查看全部") { selectedDatePrefix = "" }
                        .font(.subheadline)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 8) {
                ForEach(1...daysInMonth, id: \.self) { day in
                    let dayStr = String(format: "%@-%02d", ymPrefix, day)
                    let hasRec = recordDays.contains(day)
                    let isSel = selectedDatePrefix == dayStr
                    Button {
                        selectedDatePrefix = isSel ? "" : dayStr
                    } label: {
                        VStack(spacing: 3) {
                            Text("\(day)")
                                .font(.subheadline.weight(isSel ? .bold : .regular))
                            Circle()
                                .fill(hasRec ? MimiTheme.accent : Color.clear)
                                .frame(width: 5, height: 5)
                        }
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(isSel ? MimiTheme.accentSoft : MimiTheme.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .foregroundStyle(.primary)
                }
            }
            .padding(.horizontal, 16)

            timelineList
        }
    }

    private var mapView: some View {
        VStack {
            Map(coordinateRegion: $mapRegion, annotationItems: mapRecords) { rec in
                MapMarker(
                    coordinate: CLLocationCoordinate2D(latitude: rec.latitude ?? 0, longitude: rec.longitude ?? 0),
                    tint: MimiTheme.accent
                )
            }
            .frame(height: 300)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.horizontal, 16)

            if mapRecords.isEmpty {
                Text("带有定位坐标的记录将显示在人生地图上。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding()
            }
            timelineList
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
                            if !locMgr.currentLocationName.isEmpty {
                                location = locMgr.currentLocationName
                            }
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
                            if let data = try? await item?.loadTransferable(type: Data.self) {
                                let name = "\(UUID().uuidString).dat"
                                let dest = db.mediaDir.appendingPathComponent(name)
                                try? data.write(to: dest)
                                db.saveMediaAsset(mediaType: "photo", fileName: name, data: data, localPath: dest.path)
                                mediaNotice = "已保存相册媒体 (\(data.count / 1024) KB)"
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
                    if isPrivate {
                        SecureField("设置解锁密码", text: $passphrase)
                    }
                }
            }
            .navigationTitle("新增生活记录")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { showComposer = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let finalLoc = location.isEmpty ? locMgr.currentLocationName : location
                        db.addRecord(
                            type: selectedType,
                            title: title,
                            content: content,
                            location: finalLoc,
                            latitude: locMgr.latitude,
                            longitude: locMgr.longitude,
                            category: category,
                            mood: mood,
                            isPrivate: isPrivate,
                            passphrase: passphrase
                        )
                        title = ""; content = ""; location = ""; mood = ""; passphrase = ""; mediaNotice = ""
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
                        try? data.write(to: dest)
                        db.saveMediaAsset(mediaType: "photo", fileName: name, data: data, localPath: dest.path)
                        mediaNotice = "已保存相机照片 (\(data.count / 1024) KB)"
                    }
                }
            }
            .sheet(isPresented: $showDocPicker) {
                DocumentFilePicker { url in
                    if url.startAccessingSecurityScopedResource() {
                        defer { url.stopAccessingSecurityScopedResource() }
                        if let data = try? Data(contentsOf: url) {
                            let dest = db.mediaDir.appendingPathComponent("\(UUID().uuidString)_\(url.lastPathComponent)")
                            try? data.write(to: dest)
                            db.saveMediaAsset(mediaType: "file", fileName: url.lastPathComponent, data: data, localPath: dest.path)
                            mediaNotice = "已导入文件：\(url.lastPathComponent)"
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
    @Environment(\.dismiss) private var dismiss
    let record: LifeRecord

    @State private var isEditing = false
    @State private var editTitle = ""
    @State private var editContent = ""
    @State private var editLocation = ""
    @State private var editCategory = ""
    @State private var editMood = ""
    @State private var unlockPass = ""
    @State private var unlockedContent: String?
    @State private var unlockError = ""
    @State private var annotations: [AIAnnotation] = []
    @State private var organizing = false

    var body: some View {
        Form {
            if isEditing {
                TextField("标题", text: $editTitle)
                TextEditor(text: $editContent).frame(minHeight: 140)
                TextField("地点", text: $editLocation)
                TextField("分类", text: $editCategory)
                TextField("心情", text: $editMood)
                Button("保存新版本") {
                    db.updateRecord(id: record.id, title: editTitle, content: editContent, location: editLocation, category: editCategory, mood: editMood)
                    isEditing = false
                    dismiss()
                }
            } else {
                Section("记录详情 · v\(record.version)") {
                    Text(record.title.isEmpty ? "无标题" : record.title).font(.headline)
                    Text(unlockedContent ?? record.content)
                    Text("时间：\(record.occurredAt)").font(.caption).foregroundStyle(.secondary)
                    if !record.locationName.isEmpty {
                        Label(record.locationName, systemImage: "mappin.and.ellipse").font(.caption).foregroundStyle(.secondary)
                    }
                    Text("分类：\(record.category)  心情：\(record.mood)").font(.caption).foregroundStyle(.secondary)
                }

                if record.isPrivate && unlockedContent == nil, let payload = record.encryptedPayload {
                    Section("私密记录解锁") {
                        SecureField("输入解锁密码", text: $unlockPass)
                        Button("解密查看") {
                            if let plain = try? SecurityManager.decrypt(payload: payload, password: unlockPass) {
                                unlockedContent = plain
                                unlockError = ""
                            } else {
                                unlockError = "密码错误"
                            }
                        }
                        if !unlockError.isEmpty {
                            Text(unlockError).foregroundStyle(.red).font(.caption)
                        }
                    }
                }

                if !record.isPrivate {
                    Section("AI 自动整理（独立保存，不覆盖原文）") {
                        Button(organizing ? "正在分析..." : "生成标题、摘要与分类建议") {
                            Task {
                                organizing = true
                                await AIService.shared.organizeRecord(record, db: db)
                                annotations = db.annotationsForRecord(id: record.id)
                                organizing = false
                            }
                        }
                        .disabled(organizing)

                        ForEach(annotations) { ann in
                            VStack(alignment: .leading, spacing: 6) {
                                Text("建议标题：\(ann.generatedTitle)").font(.subheadline.bold())
                                Text("摘要：\(ann.summary)").font(.caption)
                                Text("建议分类：\(ann.suggestedCategory) · 模型：\(ann.modelName)").font(.caption2).foregroundStyle(.secondary)
                                Button("确认应用到档案") {
                                    db.updateRecord(id: record.id, title: ann.generatedTitle, content: record.content, location: record.locationName, category: ann.suggestedCategory, mood: record.mood)
                                    dismiss()
                                }
                                .font(.caption.weight(.semibold))
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                Section("操作") {
                    Button(record.isFavorite ? "取消收藏" : "加入收藏") {
                        db.toggleFavorite(id: record.id, current: record.isFavorite)
                    }
                    if !record.isPrivate {
                        Button("编辑记录") {
                            editTitle = record.title
                            editContent = record.content
                            editLocation = record.locationName
                            editCategory = record.category
                            editMood = record.mood
                            isEditing = true
                        }
                    }
                    Button("移入回收站", role: .destructive) {
                        db.softDeleteRecord(id: record.id)
                        dismiss()
                    }
                }
            }
        }
        .navigationTitle("记录详情")
        .onAppear {
            annotations = db.annotationsForRecord(id: record.id)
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

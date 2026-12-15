import SwiftUI
import PhotosUI
import AVFoundation
import UniformTypeIdentifiers

struct RecordsView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var selectedType: RecordType = .text
    @State private var title = ""
    @State private var content = ""
    @State private var location = ""
    @State private var category = "日常"
    @State private var mood = ""
    @State private var isPrivate = false
    @State private var passphrase = ""
    @State private var searchText = ""
    @State private var showComposer = false
    @State private var showCamera = false
    @State private var showDocPicker = false
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var mediaNotice = ""

    @State private var audioRecorder: AVAudioRecorder?
    @State private var isRecording = false

    var filtered: [LifeRecord] {
        if searchText.isEmpty { return db.records }
        return db.records.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.content.localizedCaseInsensitiveContains(searchText) ||
            $0.locationName.localizedCaseInsensitiveContains(searchText) ||
            $0.category.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(filtered) { rec in
                    NavigationLink {
                        RecordDetailView(record: rec)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(rec.isFavorite ? "★ \(rec.title)" : (rec.title.isEmpty ? "无标题" : rec.title))
                                    .font(.headline)
                                Spacer()
                                Text(rec.category)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Text(rec.content)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(3)
                            HStack {
                                Text(String(rec.occurredAt.prefix(10)))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                if !rec.locationName.isEmpty {
                                    Text("· \(rec.locationName)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text("v\(rec.version)")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                        }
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
            .searchable(text: $searchText, prompt: "搜索标题、内容、地点、分类...")
            .navigationTitle("全能记录中心")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showComposer = true } label: { Image(systemName: "plus.circle.fill") }
                }
            }
            .sheet(isPresented: $showComposer) {
                NavigationStack {
                    Form {
                        Picker("记录类型", selection: $selectedType) {
                            ForEach(RecordType.allCases) { t in Text(t.displayName).tag(t) }
                        }
                        TextField("标题", text: $title)
                        TextEditor(text: $content).frame(minHeight: 100)
                        TextField("地点", text: $location)
                        TextField("分类", text: $category)
                        TextField("心情", text: $mood)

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
                            Button {
                                showCamera = true
                            } label: {
                                Label("原生相机拍照", systemImage: "camera")
                            }
                            Button {
                                toggleVoiceRecording()
                            } label: {
                                Label(isRecording ? "停止语音录制" : "开始语音录制", systemImage: isRecording ? "stop.circle.fill" : "mic.fill")
                            }
                            Button {
                                showDocPicker = true
                            } label: {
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
                                db.addRecord(type: selectedType, title: title, content: content, location: location, category: category, mood: mood, isPrivate: isPrivate, passphrase: passphrase)
                                title = ""; content = ""; location = ""; mood = ""; passphrase = ""; mediaNotice = ""
                                showComposer = false
                            }
                            .disabled(content.isEmpty)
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
                        Text("地点：\(record.locationName)").font(.caption).foregroundStyle(.secondary)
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

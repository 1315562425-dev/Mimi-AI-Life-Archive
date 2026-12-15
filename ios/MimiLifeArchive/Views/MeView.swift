import SwiftUI

struct MeView: View {
    @EnvironmentObject var db: DatabaseManager
    @EnvironmentObject var security: SecurityManager
    @StateObject private var sync = SyncService.shared
    @AppStorage("mimi_color_scheme") private var colorSchemePref: String = "system"

    @State private var pin = ""
    @State private var backupPassword = ""
    @State private var backupNotice = ""

    var body: some View {
        NavigationStack {
            List {
                Section("局域网双端同步 (iPhone ↔ Windows)") {
                    TextField("Windows 局域网 IP", text: $sync.hostAddress)
                    TextField("端口", text: $sync.hostPort)
                    HStack {
                        TextField("6位配对 PIN 码", text: $pin).keyboardType(.numberPad)
                        Button("配对") {
                            Task { await sync.pairWithWindows(pin: pin, db: db) }
                        }
                        .disabled(pin.count < 6)
                    }
                    Button("立即增量同步") {
                        Task { await sync.syncDelta(db: db) }
                    }
                    Text("状态：\(sync.statusText)").font(.caption).foregroundStyle(.secondary)
                }

                Section("安全与外观") {
                    Toggle("Face ID 解锁保护", isOn: $security.faceIDEnabled)
                    Picker("外观模式", selection: $colorSchemePref) {
                        Text("跟随系统").tag("system")
                        Text("浅色模式").tag("light")
                        Text("深色模式").tag("dark")
                    }
                }

                Section("加密备份与恢复") {
                    SecureField("设置备份密码", text: $backupPassword)
                    Button("生成加密备份文件") {
                        do {
                            let enc = try db.exportEncryptedBackup(password: backupPassword)
                            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                            let out = docs.appendingPathComponent("mimi-ios-backup.mimi-backup")
                            try enc.write(to: out, atomically: true, encoding: .utf8)
                            backupNotice = "已保存至：\(out.lastPathComponent)"
                        } catch {
                            backupNotice = "备份失败：\(error.localizedDescription)"
                        }
                    }
                    .disabled(backupPassword.count < 4)
                    if !backupNotice.isEmpty {
                        Text(backupNotice).font(.caption).foregroundStyle(.secondary)
                    }
                }

                Section("回收站 (\(db.deletedRecords.count))") {
                    ForEach(db.deletedRecords) { rec in
                        HStack {
                            Text(rec.title.isEmpty ? "无标题记录" : rec.title)
                            Spacer()
                            Button("恢复") { db.restoreRecord(id: rec.id) }
                        }
                    }
                }
            }
            .navigationTitle("我的与系统")
        }
    }
}

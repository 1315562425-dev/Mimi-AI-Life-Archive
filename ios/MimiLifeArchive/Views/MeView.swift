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
                Section("局域网双端同步（按需连接，不阻塞启动）") {
                    HStack {
                        Text("连接状态")
                        Spacer()
                        MimiStatusPill(text: sync.syncToken.isEmpty ? "未配对" : "已配对", isPositive: !sync.syncToken.isEmpty)
                    }
                    TextField("Windows 局域网 IP（如 192.168.1.5）", text: $sync.hostAddress)
                        .keyboardType(.decimalPad)
                        .textInputAutocapitalization(.never)
                    TextField("端口（默认 19527）", text: $sync.hostPort)
                        .keyboardType(.numberPad)
                    HStack {
                        TextField("6位配对 PIN 码", text: $pin).keyboardType(.numberPad)
                        Button("配对") {
                            Task { await sync.pairWithWindows(pin: pin, db: db) }
                        }
                        .disabled(pin.count < 6)
                    }
                    Button("立即增量同步 / 手动重试") {
                        Task { await sync.syncDelta(db: db) }
                    }
                    Text(sync.statusText).font(.caption).foregroundStyle(.secondary)
                    if !sync.lastErrorLog.isEmpty {
                        Text("错误详情：\(sync.lastErrorLog)")
                            .font(.caption2)
                            .foregroundStyle(MimiTheme.warmAmber)
                    }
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
                    SecureField("设置备份密码（至少4位）", text: $backupPassword)
                    Button("生成 AES-256-GCM 加密备份") {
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
                    if db.deletedRecords.isEmpty {
                        Text("回收站为空").foregroundStyle(.secondary)
                    } else {
                        ForEach(db.deletedRecords) { rec in
                            HStack {
                                Text(rec.title.isEmpty ? "无标题记录" : rec.title)
                                Spacer()
                                Button("恢复") { db.restoreRecord(id: rec.id) }
                                    .buttonStyle(.bordered)
                                Button("彻底删除", role: .destructive) { db.permanentDeleteRecord(id: rec.id) }
                                    .font(.caption)
                            }
                        }
                    }
                }
            }
            .navigationTitle("我的")
        }
    }
}

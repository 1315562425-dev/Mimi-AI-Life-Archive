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
            ScrollView(showsIndicators: false) {
                VStack(spacing: MimiTheme.sectionSpacing) {
                    // Profile Showcase Banner
                    MimiCard(style: .tinted) {
                        HStack(spacing: 16) {
                            ZStack {
                                Circle()
                                    .fill(MimiTheme.accent)
                                    .frame(width: 62, height: 62)
                                Text("咪")
                                    .font(.title.bold())
                                    .foregroundStyle(.white)
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text("咪咪 AI 人生档案")
                                    .font(.title3.bold())
                                Text("本地优先 · \(db.records.count) 条记录 · \(db.mediaCount) 份媒体")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                MimiStatusPill(text: security.faceIDEnabled ? "Face ID 已保护" : "本地安全存储", isPositive: true)
                                    .padding(.top, 2)
                            }
                            Spacer()
                        }
                    }

                    // LAN Sync Card
                    MimiCard {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                MimiSectionHeader(title: "局域网双端同步", subtitle: "连接 Windows 桌面端", systemImage: "arrow.triangle.2.circlepath")
                                MimiStatusPill(text: sync.syncToken.isEmpty ? "未配对" : "已配对", isPositive: !sync.syncToken.isEmpty)
                            }

                            MimiInput(placeholder: "Windows 局域网 IP (如 192.168.1.5)", text: $sync.hostAddress, systemImage: "network")
                            MimiInput(placeholder: "端口 (默认 19527)", text: $sync.hostPort, systemImage: "number")
                            HStack(spacing: 10) {
                                MimiInput(placeholder: "6位配对 PIN 码", text: $pin, systemImage: "key")
                                MimiButton(title: "配对", isDisabled: pin.count < 6) {
                                    Task { await sync.pairWithWindows(pin: pin, db: db) }
                                }
                                .frame(width: 90)
                            }

                            MimiButton(title: "立即增量同步 / 手动重试", systemImage: "arrow.clockwise", variant: .secondary) {
                                Task { await sync.syncDelta(db: db) }
                            }

                            Text(sync.statusText)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            if !sync.lastErrorLog.isEmpty {
                                Text("错误详情：\(sync.lastErrorLog)")
                                    .font(.caption2)
                                    .foregroundStyle(MimiTheme.warmAmber)
                            }
                        }
                    }

                    // Security & Appearance Card
                    MimiCard {
                        VStack(alignment: .leading, spacing: 14) {
                            MimiSectionHeader(title: "安全与外观", systemImage: "lock.shield.fill")
                            Toggle("Face ID 解锁保护", isOn: $security.faceIDEnabled)
                                .tint(MimiTheme.accent)
                            Divider()
                            VStack(alignment: .leading, spacing: 8) {
                                Text("主题外观").font(.subheadline.weight(.medium))
                                Picker("外观模式", selection: $colorSchemePref) {
                                    Text("跟随系统").tag("system")
                                    Text("浅色").tag("light")
                                    Text("深色").tag("dark")
                                }
                                .pickerStyle(.segmented)
                            }
                        }
                    }

                    // Encrypted Backup Card
                    MimiCard {
                        VStack(alignment: .leading, spacing: 12) {
                            MimiSectionHeader(title: "加密备份", subtitle: "AES-256-GCM 离线导出", systemImage: "externaldrive.badge.timemachine")
                            MimiInput(placeholder: "设置备份密码 (至少4位)", text: $backupPassword, systemImage: "lock", isSecure: true)
                            MimiButton(title: "生成加密备份文件", systemImage: "square.and.arrow.up", variant: .secondary, isDisabled: backupPassword.count < 4) {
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
                            if !backupNotice.isEmpty {
                                Text(backupNotice).font(.caption).foregroundStyle(MimiTheme.accent)
                            }
                        }
                    }

                    // Recycle Bin Card
                    MimiCard {
                        VStack(alignment: .leading, spacing: 12) {
                            MimiSectionHeader(title: "回收站 (\(db.deletedRecords.count))", systemImage: "trash")
                            if db.deletedRecords.isEmpty {
                                Text("回收站为空").font(.subheadline).foregroundStyle(.secondary)
                            } else {
                                ForEach(db.deletedRecords) { rec in
                                    HStack {
                                        Text(rec.title.isEmpty ? "无标题记录" : rec.title)
                                            .font(.subheadline)
                                        Spacer()
                                        Button("恢复") { db.restoreRecord(id: rec.id) }
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(MimiTheme.accent)
                                        Button("彻底删除") { db.permanentDeleteRecord(id: rec.id) }
                                            .font(.caption)
                                            .foregroundStyle(.red)
                                    }
                                    if rec.id != db.deletedRecords.last?.id { Divider() }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(MimiTheme.pageBackground)
            .navigationTitle("我的")
        }
    }
}

import SwiftUI

struct MeView: View {
    @EnvironmentObject var db: DatabaseManager
    @EnvironmentObject var settings: SettingsStore
    @Binding var selectedTab: Int

    private var photoCount: Int {
        db.mediaAssets.filter { $0.mediaType == "photo" }.count
    }

    private var videoCount: Int {
        db.mediaAssets.filter { $0.mediaType == "video" }.count
    }

    private var favoriteRecords: [LifeRecord] {
        db.records.filter { $0.isFavorite }
    }

    private var milestones: [LifeRecord] {
        db.records.filter { !$0.isPrivate && ($0.recordType == "event" || $0.isFavorite) }
    }

    private var archiveDays: Int {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        guard let start = f.date(from: settings.archiveCreatedDate) else { return 1 }
        return max(1, (Calendar.current.dateComponents([.day], from: start, to: Date()).day ?? 0) + 1)
    }

    private var achievements: [(title: String, desc: String, unlocked: Bool)] {
        [
            ("初启档案", "创建第 1 条人生记录", !db.records.isEmpty),
            ("记忆收藏家", "累计收藏 5 条重要记忆", favoriteRecords.count >= 5),
            ("光影留痕", "保存第 1 张照片或视频", db.mediaCount >= 1),
            ("时间守望者", "封存 1 封未来时间胶囊", !db.timeCapsules.isEmpty),
            ("习惯养成", "完成习惯连续打卡", db.habits.contains { $0.bestStreak >= 3 })
        ]
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: MimiTheme.sectionSpacing) {
                    // 1. Personal Digital Space Hero
                    MimiCard(style: .tinted, padding: 22) {
                        VStack(spacing: 16) {
                            HStack(spacing: 16) {
                                ZStack {
                                    Circle()
                                        .fill(settings.visualTheme.accentColor)
                                        .frame(width: 68, height: 68)
                                    Text(String(settings.nickname.prefix(1)))
                                        .font(.title.bold())
                                        .foregroundStyle(.white)
                                }
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(settings.nickname)
                                        .font(.title2.bold())
                                    Text(settings.bio)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                    Text("建档于 \(settings.archiveCreatedDate) · 已陪伴 \(archiveDays) 天")
                                        .font(.caption2.weight(.medium))
                                        .foregroundStyle(settings.visualTheme.accentColor)
                                }
                                Spacer()
                            }

                            Divider().opacity(0.4)

                            HStack {
                                spaceMetric(value: "\(db.records.count)", label: "总记录")
                                Spacer()
                                spaceMetric(value: "\(photoCount)", label: "照片")
                                Spacer()
                                spaceMetric(value: "\(videoCount)", label: "视频")
                                Spacer()
                                spaceMetric(value: "\(archiveDays)", label: "人生天数")
                            }
                        }
                    }

                    // 2. Settings Center Entry (All System Config Migrated Here)
                    NavigationLink {
                        SettingsCenterView()
                    } label: {
                        MimiCard(padding: 16) {
                            HStack(spacing: 12) {
                                Image(systemName: "gearshape.fill")
                                    .font(.title3)
                                    .foregroundStyle(settings.visualTheme.accentColor)
                                    .frame(width: 36, height: 36)
                                    .background(settings.visualTheme.accentColor.opacity(0.14))
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("设置中心")
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                    Text("个人资料 · 双端同步 · 备份 · AI · 隐私 · 主题 · 存储")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                    .buttonStyle(MimiPressStyle())

                    // 3. Life Milestones
                    VStack(alignment: .leading, spacing: 12) {
                        MimiSectionHeader(title: "人生里程碑", systemImage: "flag.fill", actionTitle: "记录") {
                            selectedTab = 1
                        }
                        if milestones.isEmpty {
                            MimiCard { Text("收藏重要记录或标记为「事件」后将点亮人生里程碑。").font(.caption).foregroundStyle(.secondary) }
                        } else {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(milestones.prefix(6)) { m in
                                        NavigationLink { RecordDetailView(record: m) } label: {
                                            MimiCard(padding: 14) {
                                                VStack(alignment: .leading, spacing: 6) {
                                                    Text(String(m.occurredAt.prefix(10)))
                                                        .font(.caption2.bold())
                                                        .foregroundStyle(settings.visualTheme.accentColor)
                                                    Text(m.title.isEmpty ? "重要时刻" : m.title)
                                                        .font(.subheadline.bold())
                                                        .foregroundStyle(.primary)
                                                        .lineLimit(1)
                                                    Text(m.content)
                                                        .font(.caption)
                                                        .foregroundStyle(.secondary)
                                                        .lineLimit(2)
                                                }
                                            }
                                            .frame(width: 200, height: 112)
                                        }.buttonStyle(MimiPressStyle())
                                    }
                                }
                            }
                        }
                    }

                    // 4. My Favorites
                    VStack(alignment: .leading, spacing: 12) {
                        MimiSectionHeader(title: "我的收藏 (\(favoriteRecords.count))", systemImage: "star.fill")
                        if favoriteRecords.isEmpty {
                            MimiCard { Text("暂无收藏内容。").font(.caption).foregroundStyle(.secondary) }
                        } else {
                            MimiCard(padding: 0) {
                                VStack(spacing: 0) {
                                    ForEach(Array(favoriteRecords.prefix(4).enumerated()), id: \.element.id) { idx, rec in
                                        NavigationLink { RecordDetailView(record: rec) } label: {
                                            HStack {
                                                Text(rec.title.isEmpty ? rec.content : rec.title)
                                                    .font(.subheadline)
                                                    .foregroundStyle(.primary)
                                                    .lineLimit(1)
                                                Spacer()
                                                Text(String(rec.occurredAt.prefix(10)))
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }
                                            .padding(14)
                                        }
                                        if idx < min(favoriteRecords.count, 4) - 1 { Divider() }
                                    }
                                }
                            }
                        }
                    }

                    // 5. Recently Added
                    VStack(alignment: .leading, spacing: 12) {
                        MimiSectionHeader(title: "最近添加", systemImage: "clock")
                        if db.records.isEmpty {
                            MimiCard { Text("尚未添加任何记录。").font(.caption).foregroundStyle(.secondary) }
                        } else {
                            MimiCard(padding: 0) {
                                VStack(spacing: 0) {
                                    ForEach(Array(db.records.prefix(3).enumerated()), id: \.element.id) { idx, rec in
                                        NavigationLink { RecordDetailView(record: rec) } label: {
                                            HStack {
                                                Text(rec.title.isEmpty ? rec.category : rec.title)
                                                    .font(.subheadline)
                                                    .foregroundStyle(.primary)
                                                    .lineLimit(1)
                                                Spacer()
                                                Text(String(rec.createdAt.prefix(10)))
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }
                                            .padding(14)
                                        }
                                        if idx < min(db.records.count, 3) - 1 { Divider() }
                                    }
                                }
                            }
                        }
                    }

                    // 6. My Achievements
                    VStack(alignment: .leading, spacing: 12) {
                        MimiSectionHeader(title: "我的成就", systemImage: "medal.fill")
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            ForEach(achievements, id: \.title) { ach in
                                MimiCard(style: ach.unlocked ? .tinted : .standard, padding: 14) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Image(systemName: ach.unlocked ? "checkmark.seal.fill" : "lock.fill")
                                            .foregroundStyle(ach.unlocked ? settings.visualTheme.accentColor : .secondary)
                                        Text(ach.title).font(.subheadline.bold())
                                        Text(ach.desc).font(.caption2).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(settings.visualTheme.pageBackground)
            .navigationTitle("我的")
        }
    }

    private func spaceMetric(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.headline.bold().monospacedDigit())
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
    }
}

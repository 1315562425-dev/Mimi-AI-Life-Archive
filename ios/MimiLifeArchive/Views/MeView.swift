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
                VStack(spacing: 16) {
                    // 1. Personal Digital Space Hero (Pure #FFFFFF + Top-Right Radial Glow + Double-Ring Halo + 22pt Metrics with Hairline Dividers)
                    ZStack(alignment: .topTrailing) {
                        RadialGradient(
                            colors: [settings.visualTheme.accentColor.opacity(0.14), .clear],
                            center: .topTrailing,
                            startRadius: 10,
                            endRadius: 160
                        )
                        .frame(height: 140)

                        VStack(spacing: 18) {
                            HStack(spacing: 16) {
                                ZStack {
                                    Circle()
                                        .stroke(settings.visualTheme.accentColor.opacity(0.25), lineWidth: 2)
                                        .frame(width: 74, height: 74)
                                    Circle()
                                        .stroke(settings.visualTheme.softAccentBackground, lineWidth: 2)
                                        .frame(width: 68, height: 68)
                                    Circle()
                                        .fill(settings.visualTheme.accentColor)
                                        .frame(width: 62, height: 62)
                                    Text(String(settings.nickname.prefix(1)))
                                        .font(.title.bold())
                                        .foregroundStyle(.white)
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(settings.nickname)
                                        .font(.title2.bold())
                                        .tracking(-0.4)
                                    Text(settings.bio)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                    Text("建档于 \(settings.archiveCreatedDate) · 已陪伴 \(archiveDays) 天")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(settings.visualTheme.accentColor)
                                }
                                Spacer()
                            }

                            Divider().opacity(0.45)

                            HStack(spacing: 0) {
                                spaceMetric(value: "\(db.records.count)", label: "总记录")
                                verticalDivider
                                spaceMetric(value: "\(photoCount)", label: "照片")
                                verticalDivider
                                spaceMetric(value: "\(videoCount)", label: "视频")
                                verticalDivider
                                spaceMetric(value: "\(archiveDays)", label: "人生天数")
                            }
                        }
                        .padding(20)
                    }
                    .background(settings.visualTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: MimiTheme.cardCorner, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: MimiTheme.cardCorner).stroke(MimiTheme.cardBorder, lineWidth: 1))
                    .shadow(color: MimiTheme.cardShadow, radius: 12, x: 0, y: 6)

                    // 2. Settings Center Entry
                    NavigationLink {
                        SettingsCenterView()
                    } label: {
                        MimiCard(padding: 16) {
                            HStack(spacing: 12) {
                                Image(systemName: "gearshape.fill")
                                    .font(.title3)
                                    .foregroundStyle(settings.visualTheme.accentColor)
                                    .frame(width: 36, height: 36)
                                    .background(settings.visualTheme.softAccentBackground)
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
                    MimiCard(padding: 18) {
                        VStack(alignment: .leading, spacing: 12) {
                            MimiSectionHeader(title: "人生里程碑", systemImage: "flag.fill", actionTitle: "记录") {
                                selectedTab = 1
                            }
                            if milestones.isEmpty {
                                Text("收藏重要记录或标记为「事件」后将点亮人生里程碑。")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 10) {
                                        ForEach(milestones.prefix(6)) { m in
                                            NavigationLink { RecordDetailView(record: m) } label: {
                                                VStack(alignment: .leading, spacing: 4) {
                                                    Text(String(m.occurredAt.prefix(10)))
                                                        .font(.caption2.bold())
                                                        .foregroundStyle(settings.visualTheme.accentColor)
                                                    Text(m.title.isEmpty ? "重要时刻" : m.title)
                                                        .font(.subheadline.bold())
                                                        .foregroundStyle(.primary)
                                                        .lineLimit(1)
                                                    Text(m.content)
                                                        .font(.caption2)
                                                        .foregroundStyle(.secondary)
                                                        .lineLimit(2)
                                                }
                                                .padding(12)
                                                .frame(width: 175, height: 96, alignment: .topLeading)
                                                .background(settings.visualTheme.softAccentBackground.opacity(0.5))
                                                .clipShape(RoundedRectangle(cornerRadius: 14))
                                            }.buttonStyle(MimiPressStyle())
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 4. Merged 2-Column Compact Grid: My Favorites + Recently Added
                    HStack(alignment: .top, spacing: 12) {
                        MimiCard(padding: 16) {
                            VStack(alignment: .leading, spacing: 8) {
                                Label("我的收藏", systemImage: "star.fill")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(MimiTheme.warmAmber)
                                Text("\(favoriteRecords.count)")
                                    .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                                if let firstFav = favoriteRecords.first {
                                    Text(firstFav.title.isEmpty ? firstFav.content : firstFav.title)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                } else {
                                    Text("暂无收藏")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }

                        MimiCard(padding: 16) {
                            VStack(alignment: .leading, spacing: 8) {
                                Label("最近添加", systemImage: "clock.fill")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(settings.visualTheme.accentColor)
                                Text("\(db.records.count)")
                                    .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                                if let latest = db.records.first {
                                    Text(latest.title.isEmpty ? latest.category : latest.title)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                } else {
                                    Text("暂无记录")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }

                    // 5. My Achievements (Hexagonal Wireframe Outline when Locked)
                    VStack(alignment: .leading, spacing: 12) {
                        MimiSectionHeader(title: "我的成就", systemImage: "medal.fill")
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            ForEach(achievements, id: \.title) { ach in
                                MimiCard(style: ach.unlocked ? .tinted : .standard, padding: 14) {
                                    VStack(alignment: .leading, spacing: 8) {
                                        ZStack {
                                            Image(systemName: ach.unlocked ? "hexagon.fill" : "hexagon")
                                                .font(.title2)
                                                .foregroundStyle(ach.unlocked ? settings.visualTheme.accentColor : Color.secondary.opacity(0.35))
                                            Image(systemName: ach.unlocked ? "checkmark" : "lock")
                                                .font(.caption2.bold())
                                                .foregroundStyle(ach.unlocked ? .white : .secondary)
                                        }
                                        Text(ach.title).font(.subheadline.bold())
                                        Text(ach.desc).font(.caption2).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(settings.visualTheme.pageBackground)
            .navigationTitle("我的")
        }
    }

    private func spaceMetric(value: String, label: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var verticalDivider: some View {
        Rectangle()
            .fill(MimiTheme.cardBorder)
            .frame(width: 1, height: 28)
    }
}

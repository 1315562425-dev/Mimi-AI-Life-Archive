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

    private var achievements: [(title: String, icon: String, unlocked: Bool)] {
        [
            ("初启档案", "rosette", !db.records.isEmpty),
            ("光影留痕", "crown.fill", db.mediaCount >= 1),
            ("记忆收藏", "medal", favoriteRecords.count >= 5),
            ("时间守望", "hourglass", !db.timeCapsules.isEmpty),
            ("习惯达成", "trophy", db.habits.contains { $0.bestStreak >= 3 })
        ]
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    // Header
                    VStack(alignment: .leading, spacing: 2) {
                        Text("我的")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .tracking(-0.5)
                        Text("个人数字档案封面")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 8)

                    // 1. White Profile Card + Top-Right Pale Green Glow + Double-Ring Avatar + 22pt Metrics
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

                    // 2. 人生里程碑 (Horizontal Milestone Timeline)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("人生里程碑")
                            .font(.headline.bold())
                        if milestones.isEmpty {
                            ZStack(alignment: .leading) {
                                Rectangle()
                                    .fill(MimiTheme.cardBorder)
                                    .frame(height: 1.5)
                                HStack {
                                    milestoneDot(label: "初启档案", active: true)
                                    Spacer()
                                    milestoneDot(label: "记录日常", active: !db.records.isEmpty)
                                    Spacer()
                                    milestoneDot(label: "更多回忆", active: false)
                                }
                            }
                            .padding(.vertical, 10)
                        } else {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(milestones.prefix(6)) { m in
                                        NavigationLink { RecordDetailView(record: m) } label: {
                                            VStack(spacing: 6) {
                                                Text(m.title.isEmpty ? "重要时刻" : m.title)
                                                    .font(.caption.weight(.semibold))
                                                    .padding(.horizontal, 10)
                                                    .padding(.vertical, 5)
                                                    .background(settings.visualTheme.cardBackground)
                                                    .clipShape(Capsule())
                                                    .overlay(Capsule().stroke(MimiTheme.cardBorder, lineWidth: 1))
                                                Circle()
                                                    .fill(settings.visualTheme.accentColor)
                                                    .frame(width: 8, height: 8)
                                                Text(String(m.occurredAt.prefix(10)))
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        .foregroundStyle(.primary)
                                    }
                                }
                            }
                        }
                    }

                    // 3. 收藏与最近添加 (2-Column Compact Cards)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("收藏与最近添加")
                            .font(.headline.bold())
                        HStack(spacing: 12) {
                            NavigationLink { RelationshipGraphView() } label: {
                                compactCard(
                                    title: "我的收藏",
                                    subtitle: "\(favoriteRecords.count) 条记忆",
                                    icon: "star.fill",
                                    tint: MimiTheme.warmAmber
                                )
                            }.buttonStyle(MimiPressStyle())

                            Button { selectedTab = 1 } label: {
                                compactCard(
                                    title: "最近添加",
                                    subtitle: db.records.first?.title.isEmpty == false ? db.records.first!.title : "\(db.records.count) 条记录",
                                    icon: "clock.fill",
                                    tint: settings.visualTheme.accentColor
                                )
                            }.buttonStyle(MimiPressStyle())
                        }
                    }

                    // 4. 我的成就 (Hexagonal Badges: Forest Green + Gold vs Light Gray Wireframe)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("我的成就")
                            .font(.headline.bold())
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 14) {
                                ForEach(achievements, id: \.title) { ach in
                                    VStack(spacing: 4) {
                                        ZStack {
                                            Image(systemName: ach.unlocked ? "hexagon.fill" : "hexagon")
                                                .font(.system(size: 46, weight: .light))
                                                .foregroundStyle(ach.unlocked ? settings.visualTheme.accentColor : Color.secondary.opacity(0.32))
                                            if ach.unlocked {
                                                Image(systemName: "hexagon")
                                                    .font(.system(size: 46, weight: .regular))
                                                    .foregroundStyle(MimiTheme.warmAmber)
                                            }
                                            Image(systemName: ach.icon)
                                                .font(.subheadline)
                                                .foregroundStyle(ach.unlocked ? MimiTheme.warmAmber : Color.secondary.opacity(0.45))
                                        }
                                        Text(ach.title)
                                            .font(.caption2)
                                            .foregroundStyle(ach.unlocked ? .primary : .secondary)
                                    }
                                }
                            }
                        }
                    }

                    // 5. 设置中心 (Clean Entry Row)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("设置中心")
                            .font(.headline.bold())
                        NavigationLink {
                            SettingsCenterView()
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "gearshape")
                                    .foregroundStyle(.secondary)
                                Text("个人资料 · 双端同步 · 备份 · AI · 隐私 · 存储")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.vertical, 8)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
            .background(settings.visualTheme.pageBackground)
            .navigationBarHidden(true)
        }
    }

    private func milestoneDot(label: String, active: Bool) -> some View {
        VStack(spacing: 6) {
            Text(label)
                .font(.caption2.weight(.medium))
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(active ? MimiTheme.warmAmberSoft : settings.visualTheme.cardBackground)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(MimiTheme.cardBorder, lineWidth: 1))
            Circle()
                .fill(active ? settings.visualTheme.accentColor : Color.secondary.opacity(0.3))
                .frame(width: 9, height: 9)
        }
    }

    private func compactCard(title: String, subtitle: String, icon: String, tint: Color) -> some View {
        MimiCard(padding: 14) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(tint)
                    .frame(width: 38, height: 38)
                    .background(tint.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline.bold()).foregroundStyle(.primary)
                    Text(subtitle).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
            }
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

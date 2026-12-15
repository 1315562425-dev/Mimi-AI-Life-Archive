import SwiftUI

// MARK: - 6. 人生关系网络
struct RelationshipGraphView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var selectedNodeLabel: String = ""

    var relatedRecords: [LifeRecord] {
        guard !selectedNodeLabel.isEmpty else { return [] }
        return db.records.filter {
            !$0.isPrivate && ($0.content.localizedCaseInsensitiveContains(selectedNodeLabel) ||
                              $0.title.localizedCaseInsensitiveContains(selectedNodeLabel) ||
                              $0.locationName.localizedCaseInsensitiveContains(selectedNodeLabel))
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: MimiTheme.sectionSpacing) {
                MimiCard(style: .tinted) {
                    VStack(alignment: .leading, spacing: 10) {
                        MimiSectionHeader(title: "人生关系图谱", subtitle: "人物 · 地点 · 旅行 · 事件关联网络", systemImage: "point.3.connected.trianglepath.dotted")
                        ZStack {
                            RoundedRectangle(cornerRadius: 16)
                                .fill(MimiTheme.cardBackground)
                                .frame(height: 220)

                            // Central Self Node + Connected Nodes
                            VStack(spacing: 16) {
                                HStack(spacing: 16) {
                                    ForEach(db.people.prefix(3)) { p in
                                        nodeButton(label: p.name, icon: "person.fill", tint: .pink)
                                    }
                                }
                                nodeButton(label: "我的人生档案", icon: "sparkles", tint: MimiTheme.accent)
                                HStack(spacing: 16) {
                                    ForEach(db.trips.prefix(3)) { t in
                                        nodeButton(label: t.destination, icon: "airplane", tint: MimiTheme.cobalt)
                                    }
                                }
                            }
                            .padding()
                        }
                    }
                }

                if !selectedNodeLabel.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        MimiSectionHeader(title: "关联原始记录：\(selectedNodeLabel) (\(relatedRecords.count))", systemImage: "link")
                        if relatedRecords.isEmpty {
                            MimiCard { Text("暂无直接包含该关键词的公开记录。").font(.subheadline).foregroundStyle(.secondary) }
                        } else {
                            ForEach(relatedRecords) { rec in
                                NavigationLink { RecordDetailView(record: rec) } label: {
                                    MimiCard(padding: 14) {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(rec.title.isEmpty ? rec.category : rec.title).font(.headline).foregroundStyle(.primary)
                                            Text(rec.content).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                                        }
                                    }
                                }
                                .buttonStyle(MimiPressStyle())
                            }
                        }
                    }
                }
            }
            .padding(18)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("人生关系网络")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func nodeButton(label: String, icon: String, tint: Color) -> some View {
        Button {
            withAnimation(.spring()) { selectedNodeLabel = label }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.caption)
                Text(label).font(.caption.weight(.semibold)).lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(selectedNodeLabel == label ? tint : tint.opacity(0.14))
            .foregroundStyle(selectedNodeLabel == label ? .white : tint)
            .clipShape(Capsule())
        }
        .buttonStyle(MimiPressStyle())
    }
}

// MARK: - 7. 人生变化分析
struct LifeTrendsView: View {
    @EnvironmentObject var db: DatabaseManager

    private var categoryCounts: [(String, Int)] {
        Dictionary(grouping: db.records, by: \.category)
            .map { ($0.key, $0.value.count) }
            .sorted { $0.1 > $1.1 }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: MimiTheme.sectionSpacing) {
                MimiCard {
                    VStack(alignment: .leading, spacing: 12) {
                        MimiSectionHeader(title: "生活分布统计（客观事实）", systemImage: "chart.xyaxis.line")
                        if categoryCounts.isEmpty {
                            Text("暂无足够记录进行统计。").font(.subheadline).foregroundStyle(.secondary)
                        } else {
                            let maxC = max(categoryCounts.first?.1 ?? 1, 1)
                            ForEach(categoryCounts.prefix(6), id: \.0) { cat, count in
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(cat).font(.subheadline.weight(.medium))
                                        Spacer()
                                        Text("\(count) 条").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                                    }
                                    GeometryReader { geo in
                                        RoundedRectangle(cornerRadius: 4)
                                            .fill(MimiTheme.accent.gradient)
                                            .frame(width: geo.size.width * CGFloat(count) / CGFloat(maxC), height: 8)
                                    }
                                    .frame(height: 8)
                                }
                            }
                        }
                    }
                }

                MimiCard {
                    VStack(alignment: .leading, spacing: 10) {
                        MimiSectionHeader(title: "目标与习惯进度", systemImage: "target")
                        Text("活跃目标：\(db.goals.count) 项 · 养成习惯：\(db.habits.count) 个 · 旅行足迹：\(db.trips.count) 次")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(18)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("人生变化分析")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 8. AI 人生纪录片
struct DocumentaryStudioView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var periodTitle = "2026 年度人生纪录片"
    @State private var scriptText = ""
    @State private var generating = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: MimiTheme.sectionSpacing) {
                MimiCard(style: .tinted) {
                    VStack(alignment: .leading, spacing: 12) {
                        MimiSectionHeader(title: "AI 人生纪录片工坊", subtitle: "整理时间线、章节标题、故事脚本与旁白", systemImage: "film.stack")
                        MimiInput(placeholder: "纪录片主题名称", text: $periodTitle)
                        MimiButton(title: generating ? "正在编撰脚本..." : "生成故事脚本与旁白", systemImage: "wand.and.stars", isDisabled: generating) {
                            Task {
                                generating = true
                                scriptText = await AIService.shared.generatePeriodSummary(period: periodTitle, db: db)
                                generating = false
                            }
                        }
                    }
                }

                if !scriptText.isEmpty {
                    MimiCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("可编辑脚本与旁白").font(.headline)
                            TextEditor(text: $scriptText)
                                .frame(minHeight: 220)
                                .padding(8)
                                .background(MimiTheme.elevatedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            NavigationLink {
                                PhotoMovieView()
                            } label: {
                                Text("前往「人生照片电影」导出真实 MP4 视频 →")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(MimiTheme.accent)
                            }
                        }
                    }
                }
            }
            .padding(18)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("AI 人生纪录片")
        .navigationBarTitleDisplayMode(.inline)
    }
}

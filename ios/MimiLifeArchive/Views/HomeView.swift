import SwiftUI

struct HomeView: View {
    @EnvironmentObject var db: DatabaseManager
    @StateObject private var sync = SyncService.shared

    private var todayStr: String {
        String(DatabaseManager.nowISO().prefix(10))
    }

    private var todayRecords: [LifeRecord] {
        db.records.filter { $0.occurredAt.hasPrefix(todayStr) }
    }

    private var onThisDayRecords: [LifeRecord] {
        let mmdd = String(todayStr.dropFirst(5))
        return db.records.filter { !$0.isPrivate && $0.occurredAt.contains(mmdd) && !$0.occurredAt.hasPrefix(todayStr) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("今日生活概览 · \(todayStr)") {
                    HStack {
                        StatBadge(title: "今日记录", value: "\(todayRecords.count)")
                        Spacer()
                        StatBadge(title: "待办任务", value: "\(db.tasks.filter { $0.status != "done" }.count)")
                        Spacer()
                        StatBadge(title: "健康指标", value: "\(db.healthMetrics.count)")
                    }
                    .padding(.vertical, 4)
                }

                Section("快捷入口") {
                    NavigationLink("人生时间轴 (\(db.records.count) 条记录)") { RecordsView() }
                    NavigationLink("健康数据中心") { HealthCenterView() }
                    NavigationLink("AI 人生助手") { AILifeView() }
                }

                Section("本地数据与同步状态") {
                    HStack {
                        Text("本地 SQLite 数据库")
                        Spacer()
                        Text("就绪 · \(db.records.count) 记录 / \(db.mediaCount) 媒体")
                            .font(.caption)
                            .foregroundStyle(.green)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("网络与同步状态")
                        Text(sync.statusText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("最近记录") {
                    if db.records.isEmpty {
                        Text("暂无记录，前往「记录」标签开始记录。")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(db.records.prefix(6)) { rec in
                            NavigationLink {
                                RecordDetailView(record: rec)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(rec.title.isEmpty ? "无标题" : rec.title).font(.headline)
                                        Spacer()
                                        Text(rec.category).font(.caption).padding(.horizontal, 6).padding(.vertical, 2).background(.thinMaterial).clipShape(Capsule())
                                    }
                                    Text(rec.content).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                                }
                            }
                        }
                    }
                }

                Section("历史上的今天") {
                    if onThisDayRecords.isEmpty {
                        Text("往年今日暂无记录").foregroundStyle(.secondary)
                    } else {
                        ForEach(onThisDayRecords) { rec in
                            VStack(alignment: .leading) {
                                Text("\(String(rec.occurredAt.prefix(4)))年 · \(rec.title)").font(.subheadline.bold())
                                Text(rec.content).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                            }
                        }
                    }
                }
            }
            .navigationTitle("咪咪人生档案")
        }
    }
}

struct StatBadge: View {
    let title: String
    let value: String
    var body: some View {
        VStack(alignment: .leading) {
            Text(value).font(.title2.bold())
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
    }
}

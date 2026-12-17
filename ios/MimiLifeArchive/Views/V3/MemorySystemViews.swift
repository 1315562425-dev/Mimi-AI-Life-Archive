import SwiftUI
import PhotosUI

// MARK: - 1. 人生时光机
struct LifeTimeMachineView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var selectedYear: Int = Calendar.current.component(.year, from: Date())
    @State private var selectedMonth: Int = Calendar.current.component(.month, from: Date())
    @State private var jumpDate = Date()

    private var years: [Int] {
        let recYears = db.records.compactMap { Int($0.occurredAt.prefix(4)) }
        let cur = Calendar.current.component(.year, from: Date())
        let minY = min(recYears.min() ?? cur, cur - 5)
        return Array(minY...cur).reversed()
    }

    private var monthPrefix: String {
        String(format: "%04d-%02d", selectedYear, selectedMonth)
    }

    private var matchingRecords: [LifeRecord] {
        db.records.filter { $0.occurredAt.hasPrefix(monthPrefix) }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: MimiTheme.sectionSpacing) {
                MimiCard(style: .tinted) {
                    VStack(alignment: .leading, spacing: 12) {
                        MimiSectionHeader(title: "时光穿梭机", subtitle: "拖动年份或指定日期回顾当时人生", systemImage: "clock.arrow.2.circlepath")
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(years, id: \.self) { yr in
                                    Button {
                                        withAnimation(.spring()) { selectedYear = yr }
                                    } label: {
                                        Text("\(yr)年")
                                            .font(.subheadline.weight(.semibold))
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 7)
                                            .background(selectedYear == yr ? MimiTheme.accent : MimiTheme.cardBackground)
                                            .foregroundStyle(selectedYear == yr ? .white : .primary)
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(MimiPressStyle())
                                }
                            }
                        }

                        Picker("月份", selection: $selectedMonth) {
                            ForEach(1...12, id: \.self) { m in Text("\(m)月").tag(m) }
                        }
                        .pickerStyle(.wheel)
                        .frame(height: 90)

                        DatePicker("直达日期", selection: $jumpDate, displayedComponents: .date)
                            .onChange(of: jumpDate) { d in
                                selectedYear = Calendar.current.component(.year, from: d)
                                selectedMonth = Calendar.current.component(.month, from: d)
                            }
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    MimiSectionHeader(title: "\(selectedYear)年\(selectedMonth)月 · 章节记忆 (\(matchingRecords.count))", systemImage: "book.closed.fill")
                    if matchingRecords.isEmpty {
                        MimiCard { MimiEmptyState(systemImage: "calendar.badge.exclamationmark", title: "该时段暂无记录", subtitle: "选择其他年份或月份探索人生足迹。") }
                    } else {
                        ForEach(matchingRecords) { rec in
                            NavigationLink { RecordDetailView(record: rec) } label: {
                                MimiCard(padding: 14) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Text(rec.title.isEmpty ? rec.category : rec.title).font(.headline).foregroundStyle(.primary)
                                            Spacer()
                                            Text(String(rec.occurredAt.prefix(10))).font(.caption2).foregroundStyle(.secondary)
                                        }
                                        Text(rec.content).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                                    }
                                }
                            }
                            .buttonStyle(MimiPressStyle())
                        }
                    }
                }
            }
            .padding(18)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("人生时光机")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 2. 历史上的今天
struct OnThisDayView: View {
    @EnvironmentObject var db: DatabaseManager

    private var todayStr: String { String(DatabaseManager.nowISO().prefix(10)) }
    private var mmdd: String { String(todayStr.dropFirst(5)) }

    private var pastMatches: [LifeRecord] {
        db.records.filter { !$0.isPrivate && $0.occurredAt.dropFirst(5).hasPrefix(mmdd) && !$0.occurredAt.hasPrefix(todayStr) }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: MimiTheme.sectionSpacing) {
                MimiCard(style: .tinted) {
                    VStack(alignment: .leading, spacing: 6) {
                        MimiSectionHeader(title: "历史上的今天 · \(mmdd)", systemImage: "sparkles")
                        Text("自动检索往年同一天的记录、照片与重要事件。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                if pastMatches.isEmpty {
                    MimiCard {
                        MimiEmptyState(systemImage: "clock.badge.questionmark", title: "往年今日暂无记录", subtitle: "随着时间推移，这里会自动唤醒过去的同一天。")
                    }
                } else {
                    ForEach(pastMatches) { rec in
                        NavigationLink { RecordDetailView(record: rec) } label: {
                            MimiCard {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("\(String(rec.occurredAt.prefix(4)))年的今天").font(.caption.bold()).foregroundStyle(MimiTheme.accent)
                                    Text(rec.title.isEmpty ? "无标题记录" : rec.title).font(.headline).foregroundStyle(.primary)
                                    Text(rec.content).font(.subheadline).foregroundStyle(.secondary).lineLimit(3)
                                }
                            }
                        }
                        .buttonStyle(MimiPressStyle())
                    }
                }
            }
            .padding(18)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("历史上的今天")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 3. 时光对比
struct TimeComparisonView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var yearsAgo: Int = 1

    private var targetPrefix: String {
        let cal = Calendar.current
        let d = cal.date(byAdding: .year, value: -yearsAgo, to: Date()) ?? Date()
        let f = DateFormatter(); f.dateFormat = "yyyy-MM"
        return f.string(from: d)
    }

    private var currentPrefix: String {
        String(DatabaseManager.nowISO().prefix(7))
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: MimiTheme.sectionSpacing) {
                Picker("对比跨度", selection: $yearsAgo) {
                    Text("1年前").tag(1)
                    Text("3年前").tag(3)
                    Text("5年前").tag(5)
                }
                .pickerStyle(.segmented)

                HStack(alignment: .top, spacing: 12) {
                    compareColumn(title: "\(yearsAgo)年前 (\(targetPrefix))", records: db.records.filter { !$0.isPrivate && $0.occurredAt.hasPrefix(targetPrefix) })
                    compareColumn(title: "现在 (\(currentPrefix))", records: db.records.filter { !$0.isPrivate && $0.occurredAt.hasPrefix(currentPrefix) })
                }
            }
            .padding(18)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("时光对比")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func compareColumn(title: String, records: [LifeRecord]) -> some View {
        MimiCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text(title).font(.subheadline.bold()).foregroundStyle(MimiTheme.accent)
                if records.isEmpty {
                    Text("暂无记录").font(.caption).foregroundStyle(.secondary)
                } else {
                    ForEach(records.prefix(5)) { r in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.title.isEmpty ? r.category : r.title).font(.caption.bold())
                            Text(r.content).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                        }
                        Divider()
                    }
                }
            }
        }
    }
}

// MARK: - 4. 未来时间胶囊
struct TimeCapsuleView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var showCreate = false
    @State private var title = ""
    @State private var content = ""
    @State private var openDate = Calendar.current.date(byAdding: .month, value: 6, to: Date()) ?? Date()
    @State private var isPrivate = false
    @State private var pendingDeleteCapsule: TimeCapsuleItem? = nil

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: MimiTheme.sectionSpacing) {
                MimiButton(title: "写一封给未来的信", systemImage: "envelope.badge.shield.half.filled") {
                    showCreate = true
                }

                if db.timeCapsules.isEmpty {
                    MimiCard { MimiEmptyState(systemImage: "hourglass", title: "暂无时间胶囊", subtitle: "封存此刻的想法与照片，在未来指定日期开启。") }
                } else {
                    ForEach(db.timeCapsules) { cap in
                        MimiCard {
                            VStack(alignment: .leading, spacing: 10) {
                                    HStack {
                                        Text(cap.title).font(.headline)
                                        Spacer()
                                        MimiStatusPill(text: cap.canOpenNow ? "已到开启日" : "封存中 · \(cap.openDate)", isPositive: cap.canOpenNow)
                                        Menu {
                                            Button(role: .destructive) { pendingDeleteCapsule = cap } label: {
                                                Label("移入回收站", systemImage: "trash")
                                            }
                                        } label: {
                                            Image(systemName: "ellipsis.circle")
                                                .foregroundStyle(.secondary)
                                                .frame(width: 32, height: 32)
                                        }
                                    }
                                if cap.isOpened || cap.canOpenNow {
                                    if cap.isOpened {
                                        Text(cap.content).font(.subheadline).lineSpacing(4)
                                        Text("开启于：\(cap.openedAt?.prefix(10) ?? "")").font(.caption2).foregroundStyle(.tertiary)
                                    } else {
                                        MimiButton(title: "开启时间胶囊", systemImage: "lock.open.fill", variant: .secondary) {
                                            db.openTimeCapsule(id: cap.id)
                                        }
                                    }
                                } else {
                                    HStack(spacing: 6) {
                                        Image(systemName: "lock.fill")
                                        Text("未到开启日期 (\(cap.openDate))，内容已安全封存。")
                                    }
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .padding(18)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("未来时间胶囊")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            pendingDeleteCapsule.map { "确定删除时间胶囊「\($0.title)」吗？" } ?? "确定删除吗？",
            isPresented: Binding(get: { pendingDeleteCapsule != nil }, set: { if !$0 { pendingDeleteCapsule = nil } }),
            titleVisibility: .visible
        ) {
            Button("移入回收站", role: .destructive) {
                if let cap = pendingDeleteCapsule {
                    _ = db.softDeleteEntity(kind: .timeCapsule, id: cap.id)
                    pendingDeleteCapsule = nil
                }
            }
            Button("取消", role: .cancel) { pendingDeleteCapsule = nil }
        }
        .sheet(isPresented: $showCreate) {
            NavigationStack {
                Form {
                    TextField("胶囊标题", text: $title)
                    TextEditor(text: $content).frame(minHeight: 140)
                    DatePicker("开启日期", selection: $openDate, in: Date()..., displayedComponents: .date)
                    Toggle("私密胶囊", isOn: $isPrivate)
                }
                .navigationTitle("封存时间胶囊")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("取消") { showCreate = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("封存") {
                            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
                            db.addTimeCapsule(title: title, content: content, openDate: f.string(from: openDate), isPrivate: isPrivate)
                            title = ""; content = ""
                            showCreate = false
                        }
                        .disabled(title.isEmpty || content.isEmpty)
                    }
                }
            }
        }
    }
}

// MARK: - 5. 人生纪念日
struct AnniversariesView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var showAdd = false
    @State private var title = ""
    @State private var category = "family"
    @State private var dateMmdd = "01-01"
    @State private var notes = ""
    @State private var pendingDeleteAnn: AnniversaryItem? = nil

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: MimiTheme.sectionSpacing) {
                MimiButton(title: "添加人生纪念日", systemImage: "calendar.badge.plus") {
                    showAdd = true
                }

                if db.anniversaries.isEmpty {
                    MimiCard { MimiEmptyState(systemImage: "gift.fill", title: "暂无纪念日", subtitle: "记录生日、结婚纪念日、旅行与家庭重要节点。") }
                } else {
                    ForEach(db.anniversaries) { ann in
                        MimiCard {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(ann.title).font(.headline)
                                    Text("\(ann.dateMmdd) · \(ann.category)").font(.caption).foregroundStyle(.secondary)
                                    if !ann.notes.isEmpty { Text(ann.notes).font(.caption2).foregroundStyle(.tertiary) }
                                }
                                Spacer()
                                VStack(alignment: .trailing) {
                                    Text("\(ann.daysRemaining)")
                                        .font(.title2.bold().monospacedDigit())
                                        .foregroundStyle(MimiTheme.accent)
                                    Text("天后")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Menu {
                                    Button(role: .destructive) { pendingDeleteAnn = ann } label: {
                                        Label("删除纪念日", systemImage: "trash")
                                    }
                                } label: {
                                    Image(systemName: "ellipsis.circle")
                                        .foregroundStyle(.secondary)
                                        .frame(width: 32, height: 32)
                                }
                            }
                        }
                    }
                }
            }
            .padding(18)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("人生纪念日")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            pendingDeleteAnn.map { "确定删除纪念日「\($0.title)」吗？" } ?? "确定删除吗？",
            isPresented: Binding(get: { pendingDeleteAnn != nil }, set: { if !$0 { pendingDeleteAnn = nil } }),
            titleVisibility: .visible
        ) {
            Button("移入回收站", role: .destructive) {
                if let ann = pendingDeleteAnn {
                    _ = db.softDeleteEntity(kind: .anniversary, id: ann.id)
                    pendingDeleteAnn = nil
                }
            }
            Button("取消", role: .cancel) { pendingDeleteAnn = nil }
        }
        .sheet(isPresented: $showAdd) {
            NavigationStack {
                Form {
                    TextField("纪念日名称", text: $title)
                    Picker("类型", selection: $category) {
                        Text("生日").tag("birthday")
                        Text("结婚纪念日").tag("wedding")
                        Text("家庭").tag("family")
                        Text("旅行").tag("travel")
                        Text("自定义").tag("custom")
                    }
                    TextField("日期 (MM-DD，如 05-20)", text: $dateMmdd)
                    TextField("备注", text: $notes)
                }
                .navigationTitle("新建纪念日")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("取消") { showAdd = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("保存") {
                            db.addAnniversary(title: title, category: category, dateMmdd: dateMmdd, originYear: nil, notes: notes)
                            title = ""; notes = ""
                            showAdd = false
                        }
                        .disabled(title.isEmpty || dateMmdd.count != 5)
                    }
                }
            }
        }
    }
}

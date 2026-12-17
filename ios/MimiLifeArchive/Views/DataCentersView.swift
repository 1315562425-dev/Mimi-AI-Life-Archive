import SwiftUI

struct DataCentersView: View {
    @EnvironmentObject var db: DatabaseManager
    @EnvironmentObject var settings: SettingsStore

    private var totalBalance: Double {
        db.financeAccounts.reduce(0) { $0 + $1.balance }
    }

    private var uniquePlaces: Int {
        Set(db.records.map(\.locationName).filter { !$0.isEmpty }).count
    }

    private var archiveDays: Int {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        guard let start = f.date(from: settings.archiveCreatedDate) else { return 1 }
        return max(1, (Calendar.current.dateComponents([.day], from: start, to: Date()).day ?? 0) + 1)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    // Header: 数据展馆 + 你的个人数字博物馆 + Search & Filter Icons
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("数据展馆")
                                .font(.system(size: 28, weight: .bold, design: .rounded))
                                .tracking(-0.5)
                            Text("你的个人数字博物馆")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        HStack(spacing: 12) {
                            NavigationLink { LifeTimeMachineView() } label: {
                                Image(systemName: "magnifyingglass")
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                            }
                            NavigationLink { SettingsCenterView() } label: {
                                Image(systemName: "slider.horizontal.3")
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                            }
                        }
                    }
                    .padding(.top, 8)

                    // 1. 人生时间展厅 (Deep Forest Green Gradient + Golden Clock Graphic)
                    NavigationLink { LifeTimeMachineView() } label: {
                        ZStack(alignment: .leading) {
                            LinearGradient(
                                colors: [Color(red: 22/255, green: 59/255, blue: 45/255), Color(red: 44/255, green: 94/255, blue: 74/255)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            .frame(height: 145)

                            HStack {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("人生时间展厅")
                                        .font(.title3.bold())
                                        .foregroundStyle(.white)
                                    Text("时光机 · 往年今日 · 未来时间胶囊 (\(db.timeCapsules.count))")
                                        .font(.caption)
                                        .foregroundStyle(.white.opacity(0.82))
                                    Spacer()
                                    Text("记录 \(db.records.count) 份 · 已陪伴 \(archiveDays) 天")
                                        .font(.caption2.weight(.medium))
                                        .foregroundStyle(.white.opacity(0.75))
                                }
                                Spacer()
                                ZStack {
                                    Circle()
                                        .stroke(MimiTheme.warmAmber.opacity(0.35), lineWidth: 1.5)
                                        .frame(width: 96, height: 96)
                                    Circle()
                                        .stroke(MimiTheme.warmAmber.opacity(0.65), style: StrokeStyle(lineWidth: 2, dash: [3, 5]))
                                        .frame(width: 78, height: 78)
                                    Image(systemName: "clock")
                                        .font(.system(size: 34, weight: .ultraLight))
                                        .foregroundStyle(MimiTheme.warmAmber)
                                }
                            }
                            .padding(20)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: MimiTheme.cardCorner, style: .continuous))
                        .shadow(color: MimiTheme.cardShadow, radius: 12, x: 0, y: 6)
                    }.buttonStyle(MimiPressStyle())

                    // 2. 照片视频展馆 (Pure White #FFFFFF + Polaroid Photo Stack + Dashed "+ 添加媒体")
                    NavigationLink { LifeMuseumView() } label: {
                        MimiCard(padding: 18) {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack(spacing: 6) {
                                    Image(systemName: "camera.fill").foregroundStyle(settings.visualTheme.accentColor)
                                    Text("照片视频展馆").font(.headline)
                                }
                                Text("个人数字展厅 · 年度照片电影 · 共 \(db.mediaCount) 份媒体")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)

                                HStack(spacing: 12) {
                                    if let firstPhoto = db.mediaAssets.first {
                                        MediaThumbView(asset: firstPhoto, width: 136, height: 102)
                                            .padding(4)
                                            .background(MimiTheme.cardBackground)
                                            .clipShape(RoundedRectangle(cornerRadius: 12))
                                            .shadow(color: Color.black.opacity(0.08), radius: 6, x: 0, y: 3)
                                            .rotationEffect(.degrees(-2))
                                    } else {
                                        VStack(spacing: 6) {
                                            Image(systemName: "photo.on.rectangle.angled")
                                                .font(.title3)
                                                .foregroundStyle(.secondary)
                                            Text("暂无照片")
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                        .frame(width: 136, height: 102)
                                        .background(Color(uiColor: .tertiarySystemFill))
                                        .clipShape(RoundedRectangle(cornerRadius: 12))
                                    }

                                    VStack(spacing: 6) {
                                        Image(systemName: "plus")
                                            .font(.title3)
                                            .foregroundStyle(settings.visualTheme.accentColor)
                                        Text("添加媒体")
                                            .font(.caption2.weight(.medium))
                                            .foregroundStyle(.secondary)
                                    }
                                    .frame(maxWidth: .infinity, minHeight: 102)
                                    .background(Color(uiColor: .tertiarySystemFill).opacity(0.45))
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(settings.visualTheme.accentColor.opacity(0.28), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                                    )
                                }
                            }
                        }
                    }.buttonStyle(MimiPressStyle())

                    // 3. 健康生活展厅 (Pure White #FFFFFF + Red Heart + ECG Waveform)
                    NavigationLink { HealthCenterView() } label: {
                        MimiCard(padding: 18) {
                            HStack {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "heart.fill").foregroundStyle(.red)
                                        Text("健康生活展厅").font(.headline).foregroundStyle(.primary)
                                    }
                                    Text("体征趋势 · HealthKit 档案").font(.caption).foregroundStyle(.secondary)
                                    Text(db.healthMetrics.isEmpty ? "暂无健康数据" : "已记录 \(db.healthMetrics.count) 条指标")
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                }
                                Spacer()
                                ECGWaveformView()
                                    .stroke(Color.red.opacity(0.75), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                                    .frame(width: 96, height: 36)
                            }
                        }
                    }.buttonStyle(MimiPressStyle())

                    // 4. 旅行展馆 & 5. 财务资产展厅 (Pure White #FFFFFF Bento Split)
                    HStack(spacing: 12) {
                        NavigationLink { MemoryMapView() } label: {
                            MimiCard(padding: 16) {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "map.fill").foregroundStyle(settings.visualTheme.accentColor)
                                        Text("旅行展馆").font(.subheadline.bold()).foregroundStyle(.primary)
                                    }
                                    Text("\(db.trips.count) 次旅行 · \(uniquePlaces) 地点")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }.buttonStyle(MimiPressStyle())

                        NavigationLink { FinanceCenterView() } label: {
                            MimiCard(padding: 16) {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "yensign.circle.fill").foregroundStyle(MimiTheme.warmAmber)
                                        Text("财务资产展厅").font(.subheadline.bold()).foregroundStyle(.primary)
                                    }
                                    Text("¥\(String(format: "%.0f", totalBalance))")
                                        .font(.subheadline.bold().monospacedDigit())
                                        .foregroundStyle(.primary)
                                }
                            }
                        }.buttonStyle(MimiPressStyle())
                    }

                    // 6. 更多主题展厅 (Clean White Card with Tag Pills)
                    MimiCard(padding: 16) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("更多主题展厅").font(.headline)
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                            }
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    NavigationLink { GoalsView() } label: { pavilionTag("目标 (\(db.goals.count))", icon: "target") }
                                    NavigationLink { HabitsView() } label: { pavilionTag("习惯 (\(db.habits.count))", icon: "flame") }
                                    NavigationLink { PeopleCenterView() } label: { pavilionTag("人物 (\(db.people.count))", icon: "person.2") }
                                    NavigationLink { AnniversariesView() } label: { pavilionTag("纪念日 (\(db.anniversaries.count))", icon: "gift") }
                                    NavigationLink { AssetsCenterView() } label: { pavilionTag("资产 (\(db.assets.count))", icon: "shippingbox") }
                                    NavigationLink { DocumentsCenterView() } label: { pavilionTag("文件 (\(db.documents.count))", icon: "doc.text") }
                                }
                            }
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

    private func pavilionTag(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color(uiColor: .tertiarySystemFill))
            .foregroundStyle(.primary)
            .clipShape(Capsule())
    }
}

struct ECGWaveformView: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let midY = rect.midY
        p.move(to: CGPoint(x: 0, y: midY))
        p.addLine(to: CGPoint(x: rect.width * 0.25, y: midY))
        p.addLine(to: CGPoint(x: rect.width * 0.35, y: midY - 12))
        p.addLine(to: CGPoint(x: rect.width * 0.45, y: midY + 14))
        p.addLine(to: CGPoint(x: rect.width * 0.55, y: midY - 16))
        p.addLine(to: CGPoint(x: rect.width * 0.65, y: midY + 8))
        p.addLine(to: CGPoint(x: rect.width * 0.75, y: midY))
        p.addLine(to: CGPoint(x: rect.width, y: midY))
        return p
    }
}

struct HealthMiniBarChart: View {
    @ObservedObject private var settings = SettingsStore.shared
    let metrics: [HealthMetric]
    var body: some View {
        let maxVal = max(metrics.map(\.valueNum).max() ?? 1, 1)
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(metrics) { m in
                VStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(settings.visualTheme.accentColor.gradient)
                        .frame(height: max(12, CGFloat(m.valueNum / maxVal) * 56))
                    Text(String(m.recordedAt.dropFirst(8).prefix(2)))
                        .font(.system(size: 9))
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 76)
    }
}

struct LifeMuseumView: View {
    @EnvironmentObject var db: DatabaseManager
    @EnvironmentObject var settings: SettingsStore
    @State private var growthStory = ""
    @State private var generating = false

    var milestones: [LifeRecord] {
        db.records.filter { !$0.isPrivate && ($0.isFavorite || $0.recordType == "event") }
    }
    var places: [String] {
        Array(Set(db.records.map(\.locationName).filter { !$0.isEmpty })).sorted()
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: MimiTheme.sectionSpacing) {
                HStack(spacing: 12) {
                    NavigationLink { DigitalExhibitionView() } label: {
                        MimiStatTile(title: "个人数字展厅", value: "\(db.exhibitions.count) 个", systemImage: "photo.artframe", tint: settings.visualTheme.accentColor)
                    }.buttonStyle(MimiPressStyle())
                    NavigationLink { PhotoMovieView() } label: {
                        MimiStatTile(title: "人生照片电影", value: "MP4 导出", systemImage: "film.fill", tint: .red)
                    }.buttonStyle(MimiPressStyle())
                }

                MimiCard(style: .tinted) {
                    VStack(alignment: .leading, spacing: 10) {
                        MimiSectionHeader(title: "个人成长故事", systemImage: "book.pages.fill")
                        MimiButton(title: generating ? "正在撰写..." : "生成人生阶段成长故事", systemImage: "sparkles", variant: .secondary, isDisabled: generating) {
                            Task {
                                generating = true
                                growthStory = await AIService.shared.generatePeriodSummary(period: "人生阶段成长", db: db)
                                generating = false
                            }
                        }
                        if !growthStory.isEmpty { Text(growthStory).font(.subheadline).lineSpacing(4) }
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    MimiSectionHeader(title: "记忆照片墙", subtitle: "共 \(db.mediaAssets.count) 份珍藏媒体", systemImage: "photo.on.rectangle.angled")
                    if db.mediaAssets.isEmpty {
                        MimiCard { MimiEmptyState(systemImage: "photo", title: "照片墙为空", subtitle: "在记录中心导入照片后将在此展出。") }
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10)], spacing: 10) {
                            ForEach(db.mediaAssets) { asset in MediaThumbView(asset: asset, width: .infinity, height: 110) }
                        }
                    }
                }
            }
            .padding(18)
        }
        .background(settings.visualTheme.pageBackground)
        .navigationTitle("照片视频展厅")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct HealthCenterView: View {
    @EnvironmentObject var db: DatabaseManager
    @StateObject private var hk = HealthKitManager.shared
    @State private var valueText = ""
    @State private var metricType = "weight"
    @State private var pendingDelete: (id: String, label: String)? = nil
    @State private var deleteError: String? = nil

    var body: some View {
        List {
            Section("Apple 健康 (HealthKit)") {
                HStack {
                    Text("状态：\(hk.statusMessage)")
                    Spacer()
                    Button("授权连接") { hk.requestAuthorization() }
                }
                if hk.isAuthorized { Button("导入最新体重") { hk.importLatestWeight(into: db) } }
            }
            Section("手动记录") {
                Picker("指标", selection: $metricType) {
                    Text("体重 (kg)").tag("weight")
                    Text("睡眠 (h)").tag("sleep")
                    Text("运动 (min)").tag("exercise")
                    Text("心率 (bpm)").tag("heart_rate")
                    Text("血压 (mmHg)").tag("blood_pressure")
                    Text("血糖 (mmol/L)").tag("blood_glucose")
                }
                HStack {
                    TextField("数值", text: $valueText).keyboardType(.decimalPad)
                    Button("保存") {
                        if let v = Double(valueText) {
                            let unitMap = ["weight": "kg", "sleep": "h", "exercise": "min", "heart_rate": "bpm", "blood_pressure": "mmHg", "blood_glucose": "mmol/L"]
                            db.addHealthMetric(type: metricType, value: v, unit: unitMap[metricType] ?? "")
                            valueText = ""
                        }
                    }
                }
            }
            Section("历史记录 (\(db.healthMetrics.count))") {
                ForEach(db.healthMetrics) { m in
                    let label = "\(m.metricType) \(String(format: "%.1f", m.valueNum)) \(m.unit)"
                    HStack {
                        VStack(alignment: .leading) {
                            Text(m.metricType).font(.subheadline.weight(.medium))
                            Text(String(m.recordedAt.prefix(10))).font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(String(format: "%.1f", m.valueNum)) \(m.unit)").font(.headline.monospacedDigit())
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) { pendingDelete = (m.id, label) } label: { Label("删除", systemImage: "trash") }
                    }
                    .contextMenu {
                        Button(role: .destructive) { pendingDelete = (m.id, label) } label: { Label("删除健康记录", systemImage: "trash") }
                    }
                }
            }
        }
        .navigationTitle("健康生活展厅")
        .confirmationDialog(
            pendingDelete.map { "确定删除健康记录「\($0.label)」吗？" } ?? "确定删除吗？",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("移入回收站", role: .destructive) {
                if let target = pendingDelete {
                    deleteError = db.softDeleteEntity(kind: .healthMetric, id: target.id)
                    pendingDelete = nil
                }
            }
            Button("取消", role: .cancel) { pendingDelete = nil }
        } message: {
            Text("删除后将移入「设置 → 存储管理与回收站」，可随时恢复。")
        }
        .alert("删除失败", isPresented: Binding(get: { deleteError != nil }, set: { if !$0 { deleteError = nil } })) {
            Button("确定", role: .cancel) { deleteError = nil }
        } message: { Text(deleteError ?? "") }
    }
}

struct PeopleCenterView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var name = ""; @State private var rel = "家人"; @State private var birthday = ""; @State private var phone = ""
    @State private var selectedPerson: PersonProfile? = nil
    @State private var pendingDelete: PersonProfile? = nil
    @State private var deleteError: String? = nil

    var body: some View {
        List {
            Section("添加人物") {
                TextField("姓名", text: $name)
                TextField("关系", text: $rel)
                TextField("生日 (YYYY-MM-DD)", text: $birthday)
                TextField("联系方式", text: $phone)
                Button("保存") {
                    db.addPerson(name: name, relationship: rel, isFamily: rel == "家人", birthday: birthday, phone: phone)
                    name = ""; birthday = ""; phone = ""
                }.disabled(name.isEmpty)
            }
            Section("人物列表 (\(db.people.count))") {
                ForEach(db.people) { p in
                    Button {
                        selectedPerson = p
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(p.name).font(.headline).foregroundStyle(.primary)
                                if !p.birthday.isEmpty { Text("生日：\(p.birthday)").font(.caption).foregroundStyle(.secondary) }
                            }
                            Spacer()
                            Text(p.relationship.isEmpty ? "未设定关系" : p.relationship).foregroundStyle(.secondary)
                        }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) { pendingDelete = p } label: { Label("删除", systemImage: "trash") }
                    }
                    .contextMenu {
                        Button { selectedPerson = p } label: { Label("查看 / 编辑人物", systemImage: "person.text.rectangle") }
                        if !p.relationship.isEmpty || p.isFamily {
                            Button {
                                deleteError = db.clearPersonRelationship(id: p.id)
                            } label: { Label("仅解除家庭/亲友关系", systemImage: "person.2.slash") }
                        }
                        Button(role: .destructive) { pendingDelete = p } label: { Label("删除人物档案", systemImage: "trash") }
                    }
                }
            }
        }
        .navigationTitle("家庭与人物")
        .sheet(item: $selectedPerson) { person in
            PersonDetailSheet(person: person)
        }
        .confirmationDialog(
            pendingDelete.map { "确定删除人物档案「\($0.name)」吗？" } ?? "确定删除吗？",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            if let p = pendingDelete {
                if !p.relationship.isEmpty || p.isFamily {
                    Button("仅解除「\(p.relationship)」关系（保留人物）") {
                        deleteError = db.clearPersonRelationship(id: p.id)
                        pendingDelete = nil
                    }
                }
                Button("删除人物档案（移入回收站）", role: .destructive) {
                    deleteError = db.softDeleteEntity(kind: .person, id: p.id)
                    pendingDelete = nil
                }
            }
            Button("取消", role: .cancel) { pendingDelete = nil }
        } message: {
            Text("删除人物档案不会删除与其相关的生活记录，也不会影响其他人物档案。")
        }
        .alert("操作失败", isPresented: Binding(get: { deleteError != nil }, set: { if !$0 { deleteError = nil } })) {
            Button("确定", role: .cancel) { deleteError = nil }
        } message: { Text(deleteError ?? "") }
    }
}

struct PersonDetailSheet: View {
    @EnvironmentObject var db: DatabaseManager
    @Environment(\.dismiss) private var dismiss
    let person: PersonProfile

    @State private var name = ""
    @State private var relationship = ""
    @State private var isFamily = false
    @State private var birthday = ""
    @State private var phone = ""
    @State private var notes = ""
    @State private var showDeleteConfirm = false
    @State private var showUnlinkConfirm = false

    private var mentionedRecordsCount: Int {
        db.records.filter { $0.title.contains(person.name) || $0.content.contains(person.name) }.count
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("人物资料") {
                    TextField("姓名", text: $name)
                    TextField("关系（如：家人、朋友）", text: $relationship)
                    Toggle("家庭成员", isOn: $isFamily)
                    TextField("生日 (YYYY-MM-DD)", text: $birthday)
                    TextField("联系方式", text: $phone)
                    TextField("备注", text: $notes)
                }
                Section("关联统计") {
                    HStack {
                        Text("提及此人物的生活记录")
                        Spacer()
                        Text("\(mentionedRecordsCount) 条").foregroundStyle(.secondary)
                    }
                }
                Section {
                    if !relationship.isEmpty || isFamily {
                        Button("仅解除家庭/亲友关系（保留人物）") {
                            showUnlinkConfirm = true
                        }
                    }
                    Button("删除人物档案（移入回收站）", role: .destructive) {
                        showDeleteConfirm = true
                    }
                }
            }
            .navigationTitle(person.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("关闭") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        db.updatePerson(id: person.id, name: name, relationship: relationship, isFamily: isFamily, birthday: birthday, phone: phone, notes: notes)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                name = person.name
                relationship = person.relationship
                isFamily = person.isFamily
                birthday = person.birthday
                phone = person.phone
                notes = person.notes
            }
            .confirmationDialog("确定解除「\(person.name)」的家庭/亲友关系吗？", isPresented: $showUnlinkConfirm, titleVisibility: .visible) {
                Button("解除关系（保留人物）", role: .destructive) {
                    _ = db.clearPersonRelationship(id: person.id)
                    relationship = ""; isFamily = false
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("仅清除关系标签，不会删除双方人物档案或生活记录。")
            }
            .confirmationDialog("确定删除人物「\(person.name)」吗？", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                Button("移入回收站", role: .destructive) {
                    _ = db.softDeleteEntity(kind: .person, id: person.id)
                    dismiss()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("删除人物档案不会删除关联的 \(mentionedRecordsCount) 条生活记录。")
            }
        }
    }
}

struct FinanceCenterView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var accName = ""; @State private var accBal = ""
    @State private var txAmt = ""; @State private var txCat = "餐饮"; @State private var txType = "expense"
    @State private var pendingDelete: (kind: ArchiveEntityKind, id: String, label: String)? = nil
    @State private var deleteError: String? = nil
    var totalBalance: Double { db.financeAccounts.reduce(0) { $0 + $1.balance } }
    var body: some View {
        List {
            Section("资产概览") {
                HStack { Text("净资产总额"); Spacer(); Text("¥\(String(format: "%.2f", totalBalance))").font(.headline.monospacedDigit()) }
            }
            Section("新增账户") {
                TextField("账户名", text: $accName)
                TextField("初始余额", text: $accBal).keyboardType(.decimalPad)
                Button("添加账户") {
                    db.addFinanceAccount(name: accName, type: "bank", balance: Double(accBal) ?? 0)
                    accName = ""; accBal = ""
                }.disabled(accName.isEmpty)
            }
            Section("快速记账") {
                Picker("类型", selection: $txType) { Text("支出").tag("expense"); Text("收入").tag("income") }.pickerStyle(.segmented)
                TextField("金额", text: $txAmt).keyboardType(.decimalPad)
                TextField("分类", text: $txCat)
                Button("入账") {
                    if let first = db.financeAccounts.first, let a = Double(txAmt) {
                        db.addTransaction(accountId: first.id, txType: txType, amount: a, category: txCat)
                        txAmt = ""
                    }
                }.disabled(db.financeAccounts.isEmpty || txAmt.isEmpty)
            }
            Section("账户余额") {
                ForEach(db.financeAccounts) { a in
                    HStack { Text(a.name); Spacer(); Text("¥\(String(format: "%.2f", a.balance))") }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) { pendingDelete = (.financeAccount, a.id, a.name) } label: { Label("删除", systemImage: "trash") }
                        }
                        .contextMenu {
                            Button(role: .destructive) { pendingDelete = (.financeAccount, a.id, a.name) } label: { Label("删除账户", systemImage: "trash") }
                        }
                }
            }
            Section("近期流水 (\(db.financeTransactions.count))") {
                ForEach(db.financeTransactions.prefix(20)) { t in
                    let label = "\(t.category) ¥\(String(format: "%.2f", t.amount))"
                    HStack {
                        Text("\(t.category) · \(String(t.occurredAt.prefix(10)))")
                        Spacer()
                        Text("\(t.txType == "income" ? "+" : "-")¥\(String(format: "%.2f", t.amount))")
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) { pendingDelete = (.financeTransaction, t.id, label) } label: { Label("删除", systemImage: "trash") }
                    }
                    .contextMenu {
                        Button(role: .destructive) { pendingDelete = (.financeTransaction, t.id, label) } label: { Label("删除流水", systemImage: "trash") }
                    }
                }
            }
        }
        .navigationTitle("财务资产展厅")
        .confirmationDialog(
            pendingDelete.map { "确定删除\($0.kind.displayName)「\($0.label)」吗？" } ?? "确定删除吗？",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("移入回收站", role: .destructive) {
                if let target = pendingDelete {
                    deleteError = db.softDeleteEntity(kind: target.kind, id: target.id)
                    pendingDelete = nil
                }
            }
            Button("取消", role: .cancel) { pendingDelete = nil }
        }
        .alert("删除失败", isPresented: Binding(get: { deleteError != nil }, set: { if !$0 { deleteError = nil } })) {
            Button("确定", role: .cancel) { deleteError = nil }
        } message: { Text(deleteError ?? "") }
    }
}

struct AssetsCenterView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var name = ""; @State private var price = ""; @State private var loc = ""
    @State private var pendingDelete: AssetItem? = nil
    var body: some View {
        List {
            Section("新增资产") {
                TextField("物品名称", text: $name)
                TextField("购买价格", text: $price).keyboardType(.decimalPad)
                TextField("存放位置", text: $loc)
                Button("保存") {
                    db.addAsset(name: name, category: "home_item", price: Double(price) ?? 0, location: loc)
                    name = ""; price = ""; loc = ""
                }.disabled(name.isEmpty)
            }
            Section("物品列表 (\(db.assets.count))") {
                ForEach(db.assets) { a in
                    HStack { Text(a.name); Spacer(); Text("¥\(Int(a.purchasePrice))") }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) { pendingDelete = a } label: { Label("删除", systemImage: "trash") }
                        }
                        .contextMenu {
                            Button(role: .destructive) { pendingDelete = a } label: { Label("删除物品", systemImage: "trash") }
                        }
                }
            }
        }
        .navigationTitle("物品与资产")
        .confirmationDialog(
            pendingDelete.map { "确定删除物品「\($0.name)」吗？" } ?? "确定删除吗？",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("移入回收站", role: .destructive) {
                if let a = pendingDelete { _ = db.softDeleteEntity(kind: .asset, id: a.id); pendingDelete = nil }
            }
            Button("取消", role: .cancel) { pendingDelete = nil }
        }
    }
}

struct TravelCenterView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var title = ""; @State private var dest = ""; @State private var cost = ""; @State private var diary = ""
    @State private var pendingDelete: TripItem? = nil
    var body: some View {
        List {
            Section("记录旅行") {
                TextField("旅行标题", text: $title)
                TextField("目的地", text: $dest)
                TextField("总花费", text: $cost).keyboardType(.decimalPad)
                TextField("旅行日记", text: $diary)
                Button("保存") {
                    db.addTrip(title: title, destination: dest, cost: Double(cost) ?? 0, diary: diary)
                    title = ""; dest = ""; cost = ""; diary = ""
                }.disabled(title.isEmpty || dest.isEmpty)
            }
            Section("旅行足迹 (\(db.trips.count))") {
                ForEach(db.trips) { t in
                    VStack(alignment: .leading) {
                        HStack { Text("\(t.title) · \(t.destination)").font(.headline); Spacer(); Text("¥\(Int(t.totalCost))") }
                        if !t.diary.isEmpty { Text(t.diary).font(.caption).foregroundStyle(.secondary) }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) { pendingDelete = t } label: { Label("删除", systemImage: "trash") }
                    }
                    .contextMenu {
                        Button(role: .destructive) { pendingDelete = t } label: { Label("删除旅行记录", systemImage: "trash") }
                    }
                }
            }
        }
        .navigationTitle("旅行足迹")
        .confirmationDialog(
            pendingDelete.map { "确定删除旅行「\($0.title) · \($0.destination)」吗？" } ?? "确定删除吗？",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("移入回收站", role: .destructive) {
                if let t = pendingDelete { _ = db.softDeleteEntity(kind: .trip, id: t.id); pendingDelete = nil }
            }
            Button("取消", role: .cancel) { pendingDelete = nil }
        }
    }
}

struct DocumentsCenterView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var title = ""; @State private var cat = "identity"; @State private var exp = ""; @State private var ocr = ""
    @State private var pendingDelete: DocumentItem? = nil
    var body: some View {
        List {
            Section("归档文件") {
                TextField("文件标题", text: $title)
                TextField("分类 (identity/contract/medical)", text: $cat)
                TextField("有效期", text: $exp)
                TextField("OCR / 备注", text: $ocr)
                Button("保存文件") {
                    db.addDocument(title: title, category: cat, expiresAt: exp, ocrText: ocr)
                    title = ""; exp = ""; ocr = ""
                }.disabled(title.isEmpty)
            }
            Section("已归档 (\(db.documents.count))") {
                ForEach(db.documents) { d in
                    HStack { Text(d.title); Spacer(); Text(d.docCategory).foregroundStyle(.secondary) }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) { pendingDelete = d } label: { Label("删除", systemImage: "trash") }
                        }
                        .contextMenu {
                            Button(role: .destructive) { pendingDelete = d } label: { Label("删除文件记录", systemImage: "trash") }
                        }
                }
            }
        }
        .navigationTitle("文件档案")
        .confirmationDialog(
            pendingDelete.map { "确定删除文件「\($0.title)」吗？" } ?? "确定删除吗？",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("移入回收站", role: .destructive) {
                if let d = pendingDelete { _ = db.softDeleteEntity(kind: .document, id: d.id); pendingDelete = nil }
            }
            Button("取消", role: .cancel) { pendingDelete = nil }
        }
    }
}

struct GoalsView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var title = ""
    @State private var pendingDelete: GoalItem? = nil
    var body: some View {
        List {
            HStack { TextField("新目标", text: $title); Button("添加") { db.addGoal(title: title); title = "" }.disabled(title.isEmpty) }
            ForEach(db.goals) { g in
                HStack { Text(g.title); Spacer(); Text("\(Int(g.progressPct))%") }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) { pendingDelete = g } label: { Label("删除", systemImage: "trash") }
                    }
                    .contextMenu {
                        Button(role: .destructive) { pendingDelete = g } label: { Label("删除目标", systemImage: "trash") }
                    }
            }
        }
        .navigationTitle("人生目标")
        .confirmationDialog(
            pendingDelete.map { "确定删除目标「\($0.title)」吗？" } ?? "确定删除吗？",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("移入回收站", role: .destructive) {
                if let g = pendingDelete { _ = db.softDeleteEntity(kind: .goal, id: g.id); pendingDelete = nil }
            }
            Button("取消", role: .cancel) { pendingDelete = nil }
        }
    }
}

struct HabitsView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var title = ""
    @State private var pendingDelete: HabitItem? = nil
    var body: some View {
        List {
            HStack { TextField("新习惯", text: $title); Button("添加") { db.addHabit(title: title); title = "" }.disabled(title.isEmpty) }
            ForEach(db.habits) { h in
                HStack {
                    VStack(alignment: .leading) { Text(h.title); Text("连续 \(h.currentStreak) 天 · 最高 \(h.bestStreak) 天").font(.caption).foregroundStyle(.secondary) }
                    Spacer()
                    Button("打卡") { db.checkinHabit(id: h.id) }.buttonStyle(.bordered)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button(role: .destructive) { pendingDelete = h } label: { Label("删除", systemImage: "trash") }
                }
                .contextMenu {
                    Button(role: .destructive) { pendingDelete = h } label: { Label("删除习惯", systemImage: "trash") }
                }
            }
        }
        .navigationTitle("习惯打卡")
        .confirmationDialog(
            pendingDelete.map { "确定删除习惯「\($0.title)」吗？" } ?? "确定删除吗？",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("移入回收站", role: .destructive) {
                if let h = pendingDelete { _ = db.softDeleteEntity(kind: .habit, id: h.id); pendingDelete = nil }
            }
            Button("取消", role: .cancel) { pendingDelete = nil }
        }
    }
}

struct TasksView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var title = ""
    @State private var pendingDelete: TaskItem? = nil
    var body: some View {
        List {
            HStack { TextField("新任务", text: $title); Button("添加") { db.addTask(title: title); title = "" }.disabled(title.isEmpty) }
            ForEach(db.tasks) { t in
                HStack { Text(t.title).strikethrough(t.status == "done"); Spacer(); Button(t.status == "done" ? "重开" : "完成") { db.toggleTask(id: t.id, currentStatus: t.status) } }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) { pendingDelete = t } label: { Label("删除", systemImage: "trash") }
                    }
                    .contextMenu {
                        Button(role: .destructive) { pendingDelete = t } label: { Label("删除任务", systemImage: "trash") }
                    }
            }
        }
        .navigationTitle("任务管理")
        .confirmationDialog(
            pendingDelete.map { "确定删除任务「\($0.title)」吗？" } ?? "确定删除吗？",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("移入回收站", role: .destructive) {
                if let t = pendingDelete { _ = db.softDeleteEntity(kind: .task, id: t.id); pendingDelete = nil }
            }
            Button("取消", role: .cancel) { pendingDelete = nil }
        }
    }
}

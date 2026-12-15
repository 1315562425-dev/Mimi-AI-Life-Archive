import SwiftUI

struct DataCentersView: View {
    @EnvironmentObject var db: DatabaseManager

    private var totalBalance: Double {
        db.financeAccounts.reduce(0) { $0 + $1.balance }
    }

    private var uniquePlaces: Int {
        Set(db.records.map(\.locationName).filter { !$0.isEmpty }).count
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: MimiTheme.sectionSpacing) {
                    // Life Museum Visual Hero
                    NavigationLink {
                        LifeMuseumView()
                    } label: {
                        ZStack(alignment: .bottomLeading) {
                            LinearGradient(
                                colors: [Color(red: 0.14, green: 0.24, blue: 0.36), MimiTheme.accent],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            .frame(height: 170)
                            .overlay(alignment: .topTrailing) {
                                Image(systemName: "building.columns.fill")
                                    .font(.system(size: 74, weight: .ultraLight))
                                    .foregroundStyle(.white.opacity(0.14))
                                    .padding(18)
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text("LIFE MUSEUM")
                                    .font(.caption2.bold())
                                    .tracking(1.5)
                                    .foregroundStyle(.white.opacity(0.75))
                                Text("人生记忆博物馆")
                                    .font(.title2.bold())
                                    .foregroundStyle(.white)
                                Text("\(db.records.count) 份记忆 · \(db.mediaCount) 张照片媒体 · \(uniquePlaces) 个足迹地点")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.85))
                            }
                            .padding(20)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: MimiTheme.heroCorner, style: .continuous))
                        .shadow(color: Color.black.opacity(0.10), radius: 12, x: 0, y: 5)
                    }
                    .buttonStyle(MimiPressStyle())

                    // Health + Sparkline Chart Card
                    NavigationLink {
                        HealthCenterView()
                    } label: {
                        MimiCard {
                            VStack(alignment: .leading, spacing: 12) {
                                MimiSectionHeader(title: "健康趋势", subtitle: "Apple 健康与体征记录", systemImage: "heart.fill", actionTitle: "详情") {}
                                if db.healthMetrics.isEmpty {
                                    Text("暂无健康指标，点击录入体重、睡眠或连接 HealthKit。")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                } else {
                                    HealthMiniBarChart(metrics: Array(db.healthMetrics.prefix(8).reversed()))
                                }
                            }
                        }
                    }
                    .buttonStyle(MimiPressStyle())

                    // Finance Overview Card
                    NavigationLink {
                        FinanceCenterView()
                    } label: {
                        MimiCard {
                            HStack {
                                VStack(alignment: .leading, spacing: 6) {
                                    Label("财务资产", systemImage: "yensign.circle.fill")
                                        .font(.headline)
                                        .foregroundStyle(MimiTheme.warmAmber)
                                    Text("¥\(String(format: "%.2f", totalBalance))")
                                        .font(.title2.bold().monospacedDigit())
                                        .foregroundStyle(.primary)
                                    Text("\(db.financeAccounts.count) 个账户 · \(db.financeTransactions.count) 笔流水")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                    .buttonStyle(MimiPressStyle())

                    // 3.0 Memory Universe & Life Experiences
                    VStack(alignment: .leading, spacing: 12) {
                        MimiSectionHeader(title: "时光与数字展厅", systemImage: "sparkles")
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            bentoNavTile(title: "人生时光机", count: "按年/月/日", icon: "clock.arrow.2.circlepath", tint: MimiTheme.accent) { LifeTimeMachineView() }
                            bentoNavTile(title: "历史上的今天", count: "往年同日", icon: "sparkles", tint: MimiTheme.warmAmber) { OnThisDayView() }
                            bentoNavTile(title: "时光对比", count: "1/3/5年", icon: "rectangle.split.2x1.fill", tint: MimiTheme.cobalt) { TimeComparisonView() }
                            bentoNavTile(title: "未来时间胶囊", count: "\(db.timeCapsules.count) 封", icon: "hourglass", tint: .purple) { TimeCapsuleView() }
                            bentoNavTile(title: "人生纪念日", count: "\(db.anniversaries.count) 个", icon: "gift.fill", tint: .pink) { AnniversariesView() }
                            bentoNavTile(title: "记忆地图", count: "足迹回放", icon: "map.fill", tint: .teal) { MemoryMapView() }
                            bentoNavTile(title: "年度颁奖", count: "年度故事", icon: "trophy.fill", tint: .orange) { AnnualAwardsView() }
                            bentoNavTile(title: "照片电影", count: "MP4 导出", icon: "film.fill", tint: .red) { PhotoMovieView() }
                        }
                        NavigationLink {
                            DigitalExhibitionView()
                        } label: {
                            MimiCard(padding: 14) {
                                HStack {
                                    Label("个人数字展厅", systemImage: "photo.artframe")
                                        .font(.headline)
                                        .foregroundStyle(MimiTheme.accent)
                                    Spacer()
                                    Text("\(db.exhibitions.count) 个专题")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                                }
                            }
                        }
                        .buttonStyle(MimiPressStyle())
                    }

                    // Varied 2-Column Bento Grid for Life Centers
                    VStack(alignment: .leading, spacing: 12) {
                        MimiSectionHeader(title: "生活与管家中心", systemImage: "square.grid.2x2.fill")
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            bentoNavTile(title: "家庭与人物", count: "\(db.people.count) 位", icon: "person.2.fill", tint: .pink) { PeopleCenterView() }
                            bentoNavTile(title: "旅行足迹", count: "\(db.trips.count) 次", icon: "airplane.circle.fill", tint: MimiTheme.cobalt) { TravelCenterView() }
                            bentoNavTile(title: "物品资产", count: "\(db.assets.count) 件", icon: "shippingbox.fill", tint: .brown) { AssetsCenterView() }
                            bentoNavTile(title: "文件档案", count: "\(db.documents.count) 份", icon: "doc.text.magnifyingglass", tint: .indigo) { DocumentsCenterView() }
                            bentoNavTile(title: "人生目标", count: "\(db.goals.count) 项", icon: "target", tint: MimiTheme.accent) { GoalsView() }
                            bentoNavTile(title: "习惯打卡", count: "\(db.habits.count) 个", icon: "flame.fill", tint: .orange) { HabitsView() }
                        }
                        NavigationLink {
                            TasksView()
                        } label: {
                            MimiCard(padding: 14) {
                                HStack {
                                    Label("任务管理", systemImage: "checklist")
                                        .font(.headline)
                                        .foregroundStyle(MimiTheme.accent)
                                    Spacer()
                                    Text("\(db.tasks.filter { $0.status != "done" }.count) 项待办")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                        .buttonStyle(MimiPressStyle())
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(MimiTheme.pageBackground)
            .navigationTitle("数据")
        }
    }

    private func bentoNavTile<Dest: View>(title: String, count: String, icon: String, tint: Color, @ViewBuilder dest: () -> Dest) -> some View {
        NavigationLink(destination: dest) {
            MimiStatTile(title: title, value: count, systemImage: icon, tint: tint)
        }
        .buttonStyle(MimiPressStyle())
    }
}

struct HealthMiniBarChart: View {
    let metrics: [HealthMetric]
    var body: some View {
        let maxVal = max(metrics.map(\.valueNum).max() ?? 1, 1)
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(metrics) { m in
                VStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(MimiTheme.accent.gradient)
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
    @State private var growthStory = ""
    @State private var generating = false

    var milestones: [LifeRecord] {
        db.records.filter { !$0.isPrivate && ($0.isFavorite || $0.recordType == "event") }
    }
    var familyMemories: [LifeRecord] {
        db.records.filter { !$0.isPrivate && $0.recordType == "family" }
    }
    var places: [String] {
        Array(Set(db.records.map(\.locationName).filter { !$0.isEmpty })).sorted()
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: MimiTheme.sectionSpacing) {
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
                        if !growthStory.isEmpty {
                            Text(growthStory)
                                .font(.subheadline)
                                .lineSpacing(4)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    MimiSectionHeader(title: "记忆照片墙", subtitle: "共 \(db.mediaAssets.count) 份珍藏媒体", systemImage: "photo.on.rectangle.angled")
                    if db.mediaAssets.isEmpty {
                        MimiCard { MimiEmptyState(systemImage: "photo", title: "照片墙为空", subtitle: "在记录中心导入照片后将在此展出。") }
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10)], spacing: 10) {
                            ForEach(db.mediaAssets) { asset in
                                MediaThumbView(asset: asset, width: .infinity, height: 110)
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    MimiSectionHeader(title: "人生大事记", systemImage: "star.fill")
                    if milestones.isEmpty {
                        MimiCard { Text("收藏记录或标记为「事件」后将在此展出。").font(.subheadline).foregroundStyle(.secondary) }
                    } else {
                        ForEach(milestones) { m in
                            MimiCard(padding: 14) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(m.title.isEmpty ? "重要时刻" : m.title).font(.headline)
                                    Text(m.content).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                                    Text(String(m.occurredAt.prefix(10))).font(.caption2).foregroundStyle(.tertiary)
                                }
                            }
                        }
                    }
                }

                if !places.isEmpty {
                    MimiCard {
                        VStack(alignment: .leading, spacing: 10) {
                            MimiSectionHeader(title: "人生足迹 (\(places.count))", systemImage: "mappin.and.ellipse")
                            ForEach(places, id: \.self) { p in
                                Label(p, systemImage: "mappin.circle.fill")
                                    .font(.subheadline)
                                    .foregroundStyle(MimiTheme.accent)
                            }
                        }
                    }
                }
            }
            .padding(18)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("人生记忆博物馆")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct HealthCenterView: View {
    @EnvironmentObject var db: DatabaseManager
    @StateObject private var hk = HealthKitManager.shared
    @State private var valueText = ""
    @State private var metricType = "weight"

    var body: some View {
        List {
            Section("Apple 健康 (HealthKit)") {
                HStack {
                    Text("状态：\(hk.statusMessage)")
                    Spacer()
                    Button("授权连接") { hk.requestAuthorization() }
                }
                if hk.isAuthorized {
                    Button("导入最新体重") { hk.importLatestWeight(into: db) }
                }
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
                    HStack {
                        VStack(alignment: .leading) {
                            Text(m.metricType).font(.subheadline.weight(.medium))
                            Text(String(m.recordedAt.prefix(10))).font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(String(format: "%.1f", m.valueNum)) \(m.unit)").font(.headline.monospacedDigit())
                    }
                }
            }
        }
        .navigationTitle("健康中心")
    }
}

struct PeopleCenterView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var name = ""; @State private var rel = "家人"; @State private var birthday = ""; @State private var phone = ""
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
                    HStack {
                        VStack(alignment: .leading) {
                            Text(p.name).font(.headline)
                            if !p.birthday.isEmpty { Text("生日：\(p.birthday)").font(.caption).foregroundStyle(.secondary) }
                        }
                        Spacer()
                        Text(p.relationship).foregroundStyle(.secondary)
                    }
                }
            }
        }.navigationTitle("家庭与人物")
    }
}

struct FinanceCenterView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var accName = ""; @State private var accBal = ""
    @State private var txAmt = ""; @State private var txCat = "餐饮"; @State private var txType = "expense"

    var totalBalance: Double {
        db.financeAccounts.reduce(0) { $0 + $1.balance }
    }

    var body: some View {
        List {
            Section("资产概览") {
                HStack {
                    Text("净资产总额")
                    Spacer()
                    Text("¥\(String(format: "%.2f", totalBalance))").font(.headline.monospacedDigit())
                }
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
                Picker("类型", selection: $txType) {
                    Text("支出").tag("expense")
                    Text("收入").tag("income")
                }.pickerStyle(.segmented)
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
                }
            }
            Section("近期流水 (\(db.financeTransactions.count))") {
                ForEach(db.financeTransactions.prefix(10)) { t in
                    HStack {
                        Text("\(t.category) · \(String(t.occurredAt.prefix(10)))")
                        Spacer()
                        Text("\(t.txType == "income" ? "+" : "-")¥\(String(format: "%.2f", t.amount))")
                    }
                }
            }
        }.navigationTitle("财务中心")
    }
}

struct AssetsCenterView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var name = ""; @State private var price = ""; @State private var loc = ""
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
            ForEach(db.assets) { a in
                HStack { Text(a.name); Spacer(); Text("¥\(Int(a.purchasePrice))") }
            }
        }.navigationTitle("物品与资产")
    }
}

struct TravelCenterView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var title = ""; @State private var dest = ""; @State private var cost = ""; @State private var diary = ""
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
            ForEach(db.trips) { t in
                VStack(alignment: .leading) {
                    HStack { Text("\(t.title) · \(t.destination)").font(.headline); Spacer(); Text("¥\(Int(t.totalCost))") }
                    if !t.diary.isEmpty { Text(t.diary).font(.caption).foregroundStyle(.secondary) }
                }
            }
        }.navigationTitle("旅行中心")
    }
}

struct DocumentsCenterView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var title = ""; @State private var cat = "identity"; @State private var exp = ""; @State private var ocr = ""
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
            ForEach(db.documents) { d in
                HStack { Text(d.title); Spacer(); Text(d.docCategory).foregroundStyle(.secondary) }
            }
        }.navigationTitle("文件中心")
    }
}

struct GoalsView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var title = ""
    var body: some View {
        List {
            HStack {
                TextField("新目标", text: $title)
                Button("添加") { db.addGoal(title: title); title = "" }.disabled(title.isEmpty)
            }
            ForEach(db.goals) { g in
                HStack { Text(g.title); Spacer(); Text("\(Int(g.progressPct))%") }
            }
        }.navigationTitle("人生目标")
    }
}

struct HabitsView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var title = ""
    var body: some View {
        List {
            HStack {
                TextField("新习惯", text: $title)
                Button("添加") { db.addHabit(title: title); title = "" }.disabled(title.isEmpty)
            }
            ForEach(db.habits) { h in
                HStack {
                    VStack(alignment: .leading) {
                        Text(h.title)
                        Text("连续 \(h.currentStreak) 天 · 最高 \(h.bestStreak) 天").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("打卡") { db.checkinHabit(id: h.id) }.buttonStyle(.bordered)
                }
            }
        }.navigationTitle("习惯打卡")
    }
}

struct TasksView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var title = ""
    var body: some View {
        List {
            HStack {
                TextField("新任务", text: $title)
                Button("添加") { db.addTask(title: title); title = "" }.disabled(title.isEmpty)
            }
            ForEach(db.tasks) { t in
                HStack {
                    Text(t.title).strikethrough(t.status == "done")
                    Spacer()
                    Button(t.status == "done" ? "重开" : "完成") { db.toggleTask(id: t.id, currentStatus: t.status) }
                }
            }
        }.navigationTitle("任务管理")
    }
}

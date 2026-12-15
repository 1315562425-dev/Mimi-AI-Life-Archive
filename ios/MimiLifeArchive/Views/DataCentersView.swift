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

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    // 1. 人生时间展厅 (Hero Banner)
                    NavigationLink { LifeTimeMachineView() } label: {
                        pavilionHero(
                            badge: "TIME PAVILION",
                            title: "人生时间展厅",
                            subtitle: "时光机 · 往年今日 · 未来时间胶囊 (\(db.timeCapsules.count))",
                            icon: "clock.arrow.2.circlepath",
                            colors: [Color(red: 0.12, green: 0.25, blue: 0.36), settings.visualTheme.accentColor]
                        )
                    }.buttonStyle(MimiPressStyle())

                    // 2. 照片视频展厅 (Pure White Card + Dashed "+ 添加影像" Placeholder when few photos)
                    NavigationLink { LifeMuseumView() } label: {
                        MimiCard {
                            VStack(alignment: .leading, spacing: 12) {
                                MimiSectionHeader(title: "照片视频展厅", subtitle: "个人数字展厅 · 年度照片电影 · 共 \(db.mediaCount) 份媒体", systemImage: "photo.artframe")
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 10) {
                                        ForEach(db.mediaAssets.prefix(5)) { asset in
                                            MediaThumbView(asset: asset, width: 96, height: 96)
                                        }
                                        if db.mediaAssets.count < 3 {
                                            VStack(spacing: 6) {
                                                Image(systemName: "plus")
                                                    .font(.title3)
                                                    .foregroundStyle(settings.visualTheme.accentColor)
                                                Text("添加影像")
                                                    .font(.caption2.weight(.medium))
                                                    .foregroundStyle(.secondary)
                                            }
                                            .frame(width: 96, height: 96)
                                            .background(settings.visualTheme.softAccentBackground.opacity(0.3))
                                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                    .stroke(settings.visualTheme.accentColor.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }.buttonStyle(MimiPressStyle())

                    // 3. 健康生活展厅 (Chart Pavilion)
                    NavigationLink { HealthCenterView() } label: {
                        MimiCard {
                            VStack(alignment: .leading, spacing: 12) {
                                MimiSectionHeader(title: "健康生活展厅", subtitle: "体征趋势 · HealthKit 档案", systemImage: "heart.fill")
                                if db.healthMetrics.isEmpty {
                                    Text("暂无健康数据，点击录入或连接 Apple 健康。").font(.caption).foregroundStyle(.secondary)
                                } else {
                                    HealthMiniBarChart(metrics: Array(db.healthMetrics.prefix(8).reversed()))
                                }
                            }
                        }
                    }.buttonStyle(MimiPressStyle())

                    // 4. 旅行地图 & 5. 财务资产 (Unified Pure White #FFFFFF Bento Cards)
                    HStack(spacing: 12) {
                        NavigationLink { MemoryMapView() } label: {
                            MimiCard(padding: 16) {
                                VStack(alignment: .leading, spacing: 8) {
                                    Image(systemName: "map.fill")
                                        .font(.title3)
                                        .foregroundStyle(MimiTheme.cobalt)
                                        .padding(8)
                                        .background(MimiTheme.cobalt.opacity(0.12))
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                    Text("旅行地图展厅").font(.headline).foregroundStyle(.primary)
                                    Text("\(db.trips.count) 次旅行 · \(uniquePlaces) 地点").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }.buttonStyle(MimiPressStyle())

                        NavigationLink { FinanceCenterView() } label: {
                            MimiCard(padding: 16) {
                                VStack(alignment: .leading, spacing: 8) {
                                    Image(systemName: "yensign.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(MimiTheme.warmAmber)
                                        .padding(8)
                                        .background(MimiTheme.warmAmber.opacity(0.12))
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                    Text("财务资产展厅").font(.headline).foregroundStyle(.primary)
                                    Text("¥\(String(format: "%.0f", totalBalance))").font(.subheadline.bold().monospacedDigit()).foregroundStyle(.primary)
                                }
                            }
                        }.buttonStyle(MimiPressStyle())
                    }

                    // 6. 家庭记忆 & 7. 人物关系 & 8. 人生目标展厅
                    VStack(alignment: .leading, spacing: 12) {
                        MimiSectionHeader(title: "更多主题展厅", systemImage: "square.grid.2x2.fill")
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            NavigationLink { PeopleCenterView() } label: {
                                MimiStatTile(title: "家庭记忆展厅", value: "\(db.people.filter(\.isFamily).count) 家人", systemImage: "house.and.flag.fill", tint: .pink)
                            }.buttonStyle(MimiPressStyle())
                            NavigationLink { RelationshipGraphView() } label: {
                                MimiStatTile(title: "人物关系展厅", value: "\(db.people.count) 人物", systemImage: "person.2.fill", tint: .purple)
                            }.buttonStyle(MimiPressStyle())
                            NavigationLink { GoalsView() } label: {
                                MimiStatTile(title: "人生目标展厅", value: "\(db.goals.count) 目标", systemImage: "target", tint: settings.visualTheme.accentColor)
                            }.buttonStyle(MimiPressStyle())
                            NavigationLink { AnnualAwardsView() } label: {
                                MimiStatTile(title: "年度颁奖展厅", value: "年度故事", systemImage: "trophy.fill", tint: .orange)
                            }.buttonStyle(MimiPressStyle())
                        }
                    }

                    // Quick links to remaining specialized centers
                    MimiCard(padding: 0) {
                        VStack(spacing: 0) {
                            compactRow(title: "时光对比 (1/3/5年)", icon: "rectangle.split.2x1") { TimeComparisonView() }
                            Divider().padding(.leading, 48)
                            compactRow(title: "人生纪念日 (\(db.anniversaries.count))", icon: "gift") { AnniversariesView() }
                            Divider().padding(.leading, 48)
                            compactRow(title: "物品与资产 (\(db.assets.count))", icon: "shippingbox") { AssetsCenterView() }
                            Divider().padding(.leading, 48)
                            compactRow(title: "文件档案 (\(db.documents.count))", icon: "doc.text.magnifyingglass") { DocumentsCenterView() }
                            Divider().padding(.leading, 48)
                            compactRow(title: "习惯打卡 (\(db.habits.count)) & 任务 (\(db.tasks.count))", icon: "flame") { HabitsView() }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(settings.visualTheme.pageBackground)
            .navigationTitle("数据展馆")
        }
    }

    private func pavilionHero(badge: String, title: String, subtitle: String, icon: String, colors: [Color]) -> some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                .frame(height: 165)
                .overlay(alignment: .topTrailing) {
                    Image(systemName: icon)
                        .font(.system(size: 72, weight: .ultraLight))
                        .foregroundStyle(.white.opacity(0.15))
                        .padding(18)
                }
            VStack(alignment: .leading, spacing: 5) {
                Text(badge).font(.caption2.bold()).tracking(1.4).foregroundStyle(.white.opacity(0.75))
                Text(title).font(.title2.bold()).foregroundStyle(.white)
                Text(subtitle).font(.caption).foregroundStyle(.white.opacity(0.85))
            }
            .padding(20)
        }
        .clipShape(RoundedRectangle(cornerRadius: MimiTheme.heroCorner, style: .continuous))
        .shadow(color: Color.black.opacity(0.10), radius: 12, x: 0, y: 5)
    }

    private func compactRow<Dest: View>(title: String, icon: String, @ViewBuilder dest: () -> Dest) -> some View {
        NavigationLink(destination: dest) {
            HStack(spacing: 12) {
                Image(systemName: icon).foregroundStyle(settings.visualTheme.accentColor).frame(width: 24)
                Text(title).font(.subheadline.weight(.medium)).foregroundStyle(.primary)
                Spacer()
                Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary)
            }
            .padding(14)
        }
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
        .navigationTitle("健康生活展厅")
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
                ForEach(db.financeAccounts) { a in HStack { Text(a.name); Spacer(); Text("¥\(String(format: "%.2f", a.balance))") } }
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
        }.navigationTitle("财务资产展厅")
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
            ForEach(db.assets) { a in HStack { Text(a.name); Spacer(); Text("¥\(Int(a.purchasePrice))") } }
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
        }.navigationTitle("旅行足迹")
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
            ForEach(db.documents) { d in HStack { Text(d.title); Spacer(); Text(d.docCategory).foregroundStyle(.secondary) } }
        }.navigationTitle("文件档案")
    }
}

struct GoalsView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var title = ""
    var body: some View {
        List {
            HStack { TextField("新目标", text: $title); Button("添加") { db.addGoal(title: title); title = "" }.disabled(title.isEmpty) }
            ForEach(db.goals) { g in HStack { Text(g.title); Spacer(); Text("\(Int(g.progressPct))%") } }
        }.navigationTitle("人生目标")
    }
}

struct HabitsView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var title = ""
    var body: some View {
        List {
            HStack { TextField("新习惯", text: $title); Button("添加") { db.addHabit(title: title); title = "" }.disabled(title.isEmpty) }
            ForEach(db.habits) { h in
                HStack {
                    VStack(alignment: .leading) { Text(h.title); Text("连续 \(h.currentStreak) 天 · 最高 \(h.bestStreak) 天").font(.caption).foregroundStyle(.secondary) }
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
            HStack { TextField("新任务", text: $title); Button("添加") { db.addTask(title: title); title = "" }.disabled(title.isEmpty) }
            ForEach(db.tasks) { t in
                HStack { Text(t.title).strikethrough(t.status == "done"); Spacer(); Button(t.status == "done" ? "重开" : "完成") { db.toggleTask(id: t.id, currentStatus: t.status) } }
            }
        }.navigationTitle("任务管理")
    }
}

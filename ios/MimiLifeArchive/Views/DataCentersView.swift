import SwiftUI

struct DataCentersView: View {
    @EnvironmentObject var db: DatabaseManager

    var body: some View {
        NavigationStack {
            List {
                Section("第四阶段：人生记忆博物馆") {
                    NavigationLink {
                        LifeMuseumView()
                    } label: {
                        Label("人生博物馆（大事记 · 照片墙 · 成长故事）", systemImage: "building.columns.fill")
                    }
                }

                Section("第二阶段：生活数据中心") {
                    NavigationLink { HealthCenterView() } label: {
                        Label("健康中心 (\(db.healthMetrics.count))", systemImage: "heart.text.square.fill")
                    }
                    NavigationLink { PeopleCenterView() } label: {
                        Label("家庭与人物关系 (\(db.people.count))", systemImage: "person.2.fill")
                    }
                    NavigationLink { FinanceCenterView() } label: {
                        Label("财务中心 (\(db.financeAccounts.count) 账户)", systemImage: "yensign.circle.fill")
                    }
                    NavigationLink { AssetsCenterView() } label: {
                        Label("物品与资产 (\(db.assets.count))", systemImage: "shippingbox.fill")
                    }
                    NavigationLink { TravelCenterView() } label: {
                        Label("旅行中心 (\(db.trips.count))", systemImage: "airplane.circle.fill")
                    }
                    NavigationLink { DocumentsCenterView() } label: {
                        Label("文件档案 (\(db.documents.count))", systemImage: "doc.text.magnifyingglass")
                    }
                }

                Section("第五阶段：AI 人生管家") {
                    NavigationLink { GoalsView() } label: {
                        Label("人生目标 (\(db.goals.count))", systemImage: "target")
                    }
                    NavigationLink { HabitsView() } label: {
                        Label("习惯打卡 (\(db.habits.count))", systemImage: "flame.fill")
                    }
                    NavigationLink { TasksView() } label: {
                        Label("任务管理 (\(db.tasks.count))", systemImage: "checklist")
                    }
                }
            }
            .navigationTitle("数据中心")
        }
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
        List {
            Section("个人成长故事") {
                Button(generating ? "正在生成..." : "基于真实档案生成成长故事") {
                    Task {
                        generating = true
                        growthStory = await AIService.shared.generatePeriodSummary(period: "人生阶段成长", db: db)
                        generating = false
                    }
                }
                .disabled(generating)
                if !growthStory.isEmpty {
                    Text(growthStory).font(.subheadline)
                }
            }

            Section("照片墙 (\(db.mediaAssets.count))") {
                if db.mediaAssets.isEmpty {
                    Text("在「记录」页拍摄或导入照片后将在此展出。").foregroundStyle(.secondary)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8)], spacing: 8) {
                        ForEach(db.mediaAssets) { asset in
                            MediaThumbView(asset: asset)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            Section("人生大事记 (\(milestones.count))") {
                if milestones.isEmpty { Text("收藏记录或标记为事件后自动展出").foregroundStyle(.secondary) }
                ForEach(milestones) { m in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(m.title.isEmpty ? "重要时刻" : m.title).font(.headline)
                        Text(m.content).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        Text(String(m.occurredAt.prefix(10))).font(.caption2).foregroundStyle(.tertiary)
                    }
                }
            }

            Section("家庭记忆 (\(familyMemories.count)) · 旅行 (\(db.trips.count))") {
                ForEach(familyMemories.prefix(5)) { f in
                    Text("\(String(f.occurredAt.prefix(10))) · \(f.title.isEmpty ? f.content.prefix(20) : Substring(f.title))")
                }
                ForEach(db.trips.prefix(5)) { t in
                    Text("旅行 · \(t.title) (\(t.destination))")
                }
            }

            Section("人生足迹地点 (\(places.count))") {
                if places.isEmpty { Text("记录中填写地点后自动生成").foregroundStyle(.secondary) }
                ForEach(places, id: \.self) { p in Label(p, systemImage: "mappin.and.ellipse") }
            }
        }
        .navigationTitle("人生记忆博物馆")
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

import SwiftUI

struct DataCentersView: View {
    @EnvironmentObject var db: DatabaseManager

    var body: some View {
        NavigationStack {
            List {
                Section("第二阶段：生活管理中心") {
                    NavigationLink("健康中心 (\(db.healthMetrics.count))") { HealthCenterView() }
                    NavigationLink("家庭与人物关系 (\(db.people.count))") { PeopleCenterView() }
                    NavigationLink("财务中心 (\(db.financeAccounts.count) 账户)") { FinanceCenterView() }
                    NavigationLink("物品与资产 (\(db.assets.count))") { AssetsCenterView() }
                    NavigationLink("旅行中心 (\(db.trips.count))") { TravelCenterView() }
                    NavigationLink("文件档案 (\(db.documents.count))") { DocumentsCenterView() }
                }

                Section("第四阶段：人生记忆博物馆") {
                    NavigationLink("重要时刻与人生地图") { LifeMuseumView() }
                }

                Section("第五阶段：AI 人生管家") {
                    NavigationLink("目标管理 (\(db.goals.count))") { GoalsView() }
                    NavigationLink("习惯打卡 (\(db.habits.count))") { HabitsView() }
                    NavigationLink("任务管理 (\(db.tasks.count))") { TasksView() }
                }
            }
            .navigationTitle("生活数据中心")
        }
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
                }
                HStack {
                    TextField("数值", text: $valueText).keyboardType(.decimalPad)
                    Button("保存") {
                        if let v = Double(valueText) {
                            db.addHealthMetric(type: metricType, value: v, unit: metricType == "weight" ? "kg" : "")
                            valueText = ""
                        }
                    }
                }
            }
            Section("历史记录") {
                ForEach(db.healthMetrics) { m in
                    HStack {
                        Text(m.metricType)
                        Spacer()
                        Text("\(String(format: "%.1f", m.valueNum)) \(m.unit)")
                    }
                }
            }
        }
        .navigationTitle("健康中心")
    }
}

struct PeopleCenterView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var name = ""; @State private var rel = "家人"; @State private var birthday = ""
    var body: some View {
        List {
            Section("添加人物") {
                TextField("姓名", text: $name)
                TextField("关系", text: $rel)
                TextField("生日 (YYYY-MM-DD)", text: $birthday)
                Button("保存") {
                    db.addPerson(name: name, relationship: rel, isFamily: rel == "家人", birthday: birthday, phone: "")
                    name = ""; birthday = ""
                }.disabled(name.isEmpty)
            }
            Section("人物列表") {
                ForEach(db.people) { p in
                    HStack { Text(p.name); Spacer(); Text(p.relationship).foregroundStyle(.secondary) }
                }
            }
        }.navigationTitle("家庭与人物")
    }
}

struct FinanceCenterView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var accName = ""; @State private var accBal = ""
    @State private var txAmt = ""; @State private var txCat = "餐饮"
    var body: some View {
        List {
            Section("新增账户") {
                TextField("账户名", text: $accName)
                TextField("初始余额", text: $accBal).keyboardType(.decimalPad)
                Button("添加账户") {
                    db.addFinanceAccount(name: accName, type: "bank", balance: Double(accBal) ?? 0)
                    accName = ""; accBal = ""
                }.disabled(accName.isEmpty)
            }
            Section("快速记账") {
                TextField("支出金额", text: $txAmt).keyboardType(.decimalPad)
                TextField("分类", text: $txCat)
                Button("记一笔支出") {
                    if let first = db.financeAccounts.first, let a = Double(txAmt) {
                        db.addTransaction(accountId: first.id, txType: "expense", amount: a, category: txCat)
                        txAmt = ""
                    }
                }.disabled(db.financeAccounts.isEmpty || txAmt.isEmpty)
            }
            Section("账户余额") {
                ForEach(db.financeAccounts) { a in
                    HStack { Text(a.name); Spacer(); Text("¥\(String(format: "%.2f", a.balance))") }
                }
            }
        }.navigationTitle("财务中心")
    }
}

struct AssetsCenterView: View {
    @EnvironmentObject var db: DatabaseManager
    @State private var name = ""; @State private var price = ""
    var body: some View {
        List {
            Section("新增资产") {
                TextField("物品名称", text: $name)
                TextField("购买价格", text: $price).keyboardType(.decimalPad)
                Button("保存") {
                    db.addAsset(name: name, category: "home_item", price: Double(price) ?? 0, location: "")
                    name = ""; price = ""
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
    @State private var title = ""; @State private var dest = ""; @State private var cost = ""
    var body: some View {
        List {
            Section("记录旅行") {
                TextField("旅行标题", text: $title)
                TextField("目的地", text: $dest)
                TextField("总花费", text: $cost).keyboardType(.decimalPad)
                Button("保存") {
                    db.addTrip(title: title, destination: dest, cost: Double(cost) ?? 0, diary: "")
                    title = ""; dest = ""; cost = ""
                }.disabled(title.isEmpty || dest.isEmpty)
            }
            ForEach(db.trips) { t in
                HStack { Text("\(t.title) · \(t.destination)"); Spacer(); Text("¥\(Int(t.totalCost))") }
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

struct LifeMuseumView: View {
    @EnvironmentObject var db: DatabaseManager
    var milestones: [LifeRecord] {
        db.records.filter { $0.isFavorite || $0.recordType == "event" }
    }
    var places: [String] {
        Array(Set(db.records.map(\.locationName).filter { !$0.isEmpty })).sorted()
    }
    var body: some View {
        List {
            Section("人生重要时刻 (\(milestones.count))") {
                if milestones.isEmpty { Text("收藏记录或标记为事件后自动展出").foregroundStyle(.secondary) }
                ForEach(milestones) { m in
                    VStack(alignment: .leading) {
                        Text(m.title.isEmpty ? "重要时刻" : m.title).font(.headline)
                        Text(String(m.occurredAt.prefix(10))).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            Section("人生足迹地点 (\(places.count))") {
                if places.isEmpty { Text("记录中填写地点后自动生成").foregroundStyle(.secondary) }
                ForEach(places, id: \.self) { p in Text(p) }
            }
        }.navigationTitle("人生记忆博物馆")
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
                        Text("连续 \(h.currentStreak) 天").font(.caption).foregroundStyle(.secondary)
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

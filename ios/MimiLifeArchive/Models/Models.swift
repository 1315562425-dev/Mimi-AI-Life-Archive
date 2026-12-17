import Foundation

enum RecordType: String, CaseIterable, Identifiable, Codable {
    case text, photo, video, voice, file, location, event, mood, inspiration, work, family, expense, exercise, diet, sleep, custom
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .text: return "文字"
        case .photo: return "照片"
        case .video: return "视频"
        case .voice: return "语音"
        case .file: return "文件"
        case .location: return "位置"
        case .event: return "事件"
        case .mood: return "心情"
        case .inspiration: return "灵感"
        case .work: return "工作"
        case .family: return "家庭"
        case .expense: return "消费"
        case .exercise: return "运动"
        case .diet: return "饮食"
        case .sleep: return "睡眠"
        case .custom: return "自定义"
        }
    }
    var systemImage: String {
        switch self {
        case .text: return "doc.text"
        case .photo: return "photo"
        case .video: return "video"
        case .voice: return "waveform"
        case .file: return "folder"
        case .location: return "mappin.and.ellipse"
        case .event: return "sparkles"
        case .mood: return "face.smiling"
        case .inspiration: return "lightbulb"
        case .work: return "briefcase"
        case .family: return "house.and.flag"
        case .expense: return "creditcard"
        case .exercise: return "figure.run"
        case .diet: return "fork.knife"
        case .sleep: return "bed.double"
        case .custom: return "square.grid.2x2"
        }
    }
}

enum HomeCardID: String, CaseIterable, Identifiable, Codable {
    case overview, health, media, tasks, aiSummary, recentRecords, events, systemStatus
    var id: String { rawValue }
    var title: String {
        switch self {
        case .overview: return "今日生活概览"
        case .health: return "今日健康概况"
        case .media: return "最近照片与视频"
        case .tasks: return "今日待办与提醒"
        case .aiSummary: return "AI 每日生活总结"
        case .recentRecords: return "最近生活记录"
        case .events: return "近期重要事件与纪念"
        case .systemStatus: return "本地数据与同步状态"
        }
    }
}

struct HomeCardConfig: Codable, Identifiable, Equatable {
    var id: HomeCardID
    var visible: Bool
}

struct LifeRecord: Identifiable, Codable {
    var id: String
    var recordType: String
    var title: String
    var content: String
    var occurredAt: String
    var locationName: String
    var latitude: Double?
    var longitude: Double?
    var tagsJson: String
    var category: String
    var mood: String
    var isFavorite: Bool
    var isPrivate: Bool
    var encryptedPayload: String?
    var version: Int
    var syncVersion: Int
    var deviceId: String
    var checksum: String
    var createdAt: String
    var updatedAt: String
    var deletedAt: String?
}

struct MediaAsset: Identifiable, Codable {
    var id: String
    var recordId: String?
    var mediaType: String
    var fileName: String
    var fileSize: Int64
    var sha256: String
    var localPath: String
    var createdAt: String
    var deletedAt: String? = nil
}

struct AIAnnotation: Identifiable, Codable {
    var id: String
    var targetId: String
    var summary: String
    var generatedTitle: String
    var suggestedCategory: String
    var suggestedTagsJson: String
    var modelName: String
    var createdAt: String
}

struct AIMemoryItem: Identifiable, Codable {
    var id: String
    var memoryType: String
    var title: String
    var content: String
    var userConfirmed: Bool
    var createdAt: String
}

struct PersonProfile: Identifiable, Codable {
    var id: String
    var name: String
    var relationship: String
    var isFamily: Bool
    var birthday: String
    var phone: String
    var notes: String
}

struct HealthMetric: Identifiable, Codable {
    var id: String
    var metricType: String
    var valueNum: Double
    var unit: String
    var recordedAt: String
    var source: String
    var notes: String
}

struct FinanceAccount: Identifiable, Codable {
    var id: String
    var name: String
    var accountType: String
    var balance: Double
}

struct FinanceTransaction: Identifiable, Codable {
    var id: String
    var accountId: String
    var txType: String
    var amount: Double
    var category: String
    var occurredAt: String
}

struct AssetItem: Identifiable, Codable {
    var id: String
    var name: String
    var category: String
    var purchasePrice: Double
    var warrantyUntil: String
    var locationName: String
}

struct TripItem: Identifiable, Codable {
    var id: String
    var title: String
    var destination: String
    var startDate: String
    var totalCost: Double
    var diary: String
}

struct DocumentItem: Identifiable, Codable {
    var id: String
    var title: String
    var docCategory: String
    var expiresAt: String
    var ocrText: String
}

struct GoalItem: Identifiable, Codable {
    var id: String
    var title: String
    var horizon: String
    var progressPct: Double
    var status: String
}

struct HabitItem: Identifiable, Codable {
    var id: String
    var title: String
    var currentStreak: Int
    var bestStreak: Int
}

struct TaskItem: Identifiable, Codable {
    var id: String
    var title: String
    var priority: String
    var status: String
}

struct QASession: Identifiable, Codable {
    var id: String
    var question: String
    var answer: String
    var modelName: String
    var createdAt: String
}

struct ObserverInsight: Identifiable, Codable {
    var id: String
    var title: String
    var evidenceSummary: String
    var isInference: Bool
}

struct TimeCapsuleItem: Identifiable, Codable {
    var id: String
    var title: String
    var content: String
    var mediaPath: String
    var openDate: String
    var isPrivate: Bool
    var isOpened: Bool
    var openedAt: String?
    var createdAt: String

    var canOpenNow: Bool {
        let today = String(ISO8601DateFormatter().string(from: Date()).prefix(10))
        return openDate <= today
    }
}

struct AnniversaryItem: Identifiable, Codable {
    var id: String
    var title: String
    var category: String
    var dateMmdd: String
    var originYear: Int?
    var notes: String

    var daysRemaining: Int {
        let cal = Calendar.current
        let now = Date()
        let year = cal.component(.year, from: now)
        let parts = dateMmdd.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2 else { return 0 }
        var comps = DateComponents(year: year, month: parts[0], day: parts[1])
        guard var target = cal.date(from: comps) else { return 0 }
        if cal.startOfDay(for: target) < cal.startOfDay(for: now) {
            comps.year = year + 1
            target = cal.date(from: comps) ?? target
        }
        return cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: target)).day ?? 0
    }
}

struct DigitalExhibition: Identifiable, Codable {
    var id: String
    var title: String
    var subtitle: String
    var theme: String
    var coverMediaPath: String
    var itemIdsJson: String
    var createdAt: String
}

struct DailyCoverConfig: Codable {
    var dateYmd: String
    var mediaPath: String
    var customTitle: String
    var hidePrivate: Bool
}

enum ArchiveEntityKind: String, CaseIterable, Identifiable, Codable {
    case healthMetric
    case person
    case financeAccount
    case financeTransaction
    case asset
    case trip
    case document
    case goal
    case habit
    case task
    case anniversary
    case timeCapsule
    case exhibition
    case aiMemory
    case observerInsight

    var id: String { rawValue }

    var tableName: String {
        switch self {
        case .healthMetric: return "health_metrics"
        case .person: return "people"
        case .financeAccount: return "finance_accounts"
        case .financeTransaction: return "finance_transactions"
        case .asset: return "assets"
        case .trip: return "trips"
        case .document: return "documents"
        case .goal: return "goals"
        case .habit: return "habits"
        case .task: return "tasks"
        case .anniversary: return "anniversaries"
        case .timeCapsule: return "time_capsules"
        case .exhibition: return "digital_exhibitions"
        case .aiMemory: return "ai_memories"
        case .observerInsight: return "observer_insights"
        }
    }

    var displayName: String {
        switch self {
        case .healthMetric: return "健康指标"
        case .person: return "人物档案"
        case .financeAccount: return "财务账户"
        case .financeTransaction: return "财务流水"
        case .asset: return "物品资产"
        case .trip: return "旅行足迹"
        case .document: return "文件档案"
        case .goal: return "人生目标"
        case .habit: return "习惯打卡"
        case .task: return "任务事项"
        case .anniversary: return "纪念日"
        case .timeCapsule: return "时间胶囊"
        case .exhibition: return "数字展厅"
        case .aiMemory: return "AI 记忆"
        case .observerInsight: return "AI 观察"
        }
    }

    var hasSyncVersion: Bool {
        switch self {
        case .healthMetric, .person, .financeAccount, .financeTransaction, .asset, .trip, .document, .goal, .habit, .task, .anniversary, .timeCapsule:
            return true
        case .exhibition, .aiMemory, .observerInsight:
            return false
        }
    }
}

struct DeletedArchiveItem: Identifiable {
    var id: String
    var kind: ArchiveEntityKind
    var title: String
    var subtitle: String
    var deletedAt: String
}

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
}

struct LifeRecord: Identifiable, Codable {
    var id: String
    var recordType: String
    var title: String
    var content: String
    var occurredAt: String
    var locationName: String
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

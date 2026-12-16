import Foundation

@MainActor
final class AIService: ObservableObject {
    static let shared = AIService()

    @Published var baseURL: String {
        didSet { UserDefaults.standard.set(baseURL, forKey: "mimi_ai_base_url") }
    }
    @Published var modelID: String {
        didSet { UserDefaults.standard.set(modelID, forKey: "mimi_ai_model_id") }
    }
    @Published var apiKey: String {
        didSet { UserDefaults.standard.set(apiKey, forKey: "mimi_ai_api_key") }
    }
    @Published var lastErrorLog: String = ""

    private init() {
        self.baseURL = UserDefaults.standard.string(forKey: "mimi_ai_base_url") ?? "https://api.deepseek.com/v1"
        self.modelID = UserDefaults.standard.string(forKey: "mimi_ai_model_id") ?? "deepseek-chat"
        self.apiKey = UserDefaults.standard.string(forKey: "mimi_ai_api_key") ?? ""
    }

    var isCloudConfigured: Bool {
        !apiKey.isEmpty || baseURL.contains("127.0.0.1") || baseURL.contains("localhost")
    }

    private func callChat(system: String, user: String) async -> (text: String, model: String)? {
        guard isCloudConfigured,
              let url = URL(string: "\(baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/")))/chat/completions") else {
            return nil
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 30
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !apiKey.isEmpty { req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization") }
        let body: [String: Any] = [
            "model": modelID,
            "messages": [
                ["role": "system", "content": system],
                ["role": "user", "content": user]
            ],
            "temperature": 0.3
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        do {
            let (data, _) = try await URLSession.shared.data(for: req)
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let choices = json["choices"] as? [[String: Any]],
               let msg = choices.first?["message"] as? [String: Any],
               let content = msg["content"] as? String {
                lastErrorLog = ""
                return (content, modelID)
            }
        } catch {
            lastErrorLog = error.localizedDescription
        }
        return nil
    }

    func askLifeQuestion(_ question: String, db: DatabaseManager) async {
        let contextRecords = db.records.filter { !$0.isPrivate }.prefix(20)
        let summaryLines = contextRecords.map { "[\($0.occurredAt.prefix(10))] (\($0.category)) \($0.title): \($0.content)" }.joined(separator: "\n")

        if let res = await callChat(
            system: "你是咪咪 AI 人生档案的私人大脑。回答必须严格引用真实记录日期与内容，明确区分客观事实与推测。",
            user: "问题：\(question)\n\n真实记录：\n\(summaryLines)"
        ) {
            db.saveQASession(question: question, answer: res.text, modelName: res.model)
            return
        }

        let matched = contextRecords.filter { $0.title.localizedCaseInsensitiveContains(question) || $0.content.localizedCaseInsensitiveContains(question) }
        let list = matched.isEmpty ? Array(contextRecords.prefix(5)) : Array(matched.prefix(6))
        let answer = """
        【本地离线检索结果】
        共找到 \(list.count) 条相关记录：
        \(list.map { "• [\($0.occurredAt.prefix(10))] \($0.title.isEmpty ? "记录" : $0.title)：\($0.content.prefix(70))" }.joined(separator: "\n"))

        说明：当前为离线本地检索（\(lastErrorLog.isEmpty ? "未配置云端 API Key" : lastErrorLog)），未伪造云端 AI 结果。
        """
        db.saveQASession(question: question, answer: answer, modelName: "local_offline")
    }

    func suggestDraftTitle(content: String) async -> String? {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let res = await callChat(
            system: "你是私人生活档案助手。请为用户的记录生成一句简短的中文标题（不超过14个字，只输出标题本身）。",
            user: trimmed
        )
        return res?.text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\"", with: "")
    }

    func organizeRecord(_ record: LifeRecord, db: DatabaseManager) async {
        if let res = await callChat(
            system: "你是私人档案整理助手，请为记录生成标题(15字内)、摘要(50字内)、分类，用 JSON 返回 {\"title\":\"...\",\"summary\":\"...\",\"category\":\"...\"}。",
            user: "类型:\(record.recordType) 标题:\(record.title) 内容:\(record.content)"
        ),
           let start = res.text.firstIndex(of: "{"),
           let end = res.text.lastIndex(of: "}"),
           let data = String(res.text[start...end]).data(using: .utf8),
           let dict = try? JSONSerialization.jsonObject(with: data) as? [String: String] {
            db.saveAIAnnotation(
                targetId: record.id,
                summary: dict["summary"] ?? "",
                generatedTitle: dict["title"] ?? "",
                suggestedCategory: dict["category"] ?? record.category,
                tagsJson: "[]",
                modelName: res.model
            )
            return
        }

        let fallbackTitle = record.title.isEmpty ? String(record.content.prefix(14)) : record.title
        let fallbackSummary = String(record.content.prefix(60))
        db.saveAIAnnotation(
            targetId: record.id,
            summary: fallbackSummary.isEmpty ? "离线摘要" : fallbackSummary,
            generatedTitle: fallbackTitle.isEmpty ? "生活记录" : fallbackTitle,
            suggestedCategory: record.category,
            tagsJson: "[]",
            modelName: "local_offline_rule"
        )
    }

    func generatePeriodSummary(period: String, db: DatabaseManager) async -> String {
        let recs = db.records.filter { !$0.isPrivate }.prefix(25)
        if recs.isEmpty { return "当前暂无公开记录可供总结，先去「记录」页记下今天的生活吧。" }
        let lines = recs.map { "[\($0.occurredAt.prefix(10))] \($0.category): \($0.title) - \($0.content.prefix(60))" }.joined(separator: "\n")
        if let res = await callChat(
            system: "请基于用户的真实生活记录生成温暖、客观的\(period)总结，不得编造未记录的事件。",
            user: lines
        ) {
            return res.text
        }
        let cats = Dictionary(grouping: recs, by: \.category).map { "\($0.key) \($0.value.count)条" }.joined(separator: "、")
        return "【\(period)本地统计】共收录 \(recs.count) 条记录（\(cats)）。\n最近一条：[\(recs.first?.occurredAt.prefix(10) ?? "")] \(recs.first?.title ?? "")"
    }

    func extractCandidateMemories(db: DatabaseManager) async {
        let recs = db.records.filter { !$0.isPrivate }.prefix(10)
        for r in recs.prefix(3) {
            let exists = db.aiMemories.contains { $0.title == r.title && !r.title.isEmpty }
            if !exists && (!r.title.isEmpty || r.content.count > 12) {
                let title = r.title.isEmpty ? String(r.content.prefix(12)) : r.title
                db.saveAIMemory(type: r.recordType == "family" ? "person" : "event", title: title, content: String(r.content.prefix(100)), confirmed: false)
            }
        }
    }
}

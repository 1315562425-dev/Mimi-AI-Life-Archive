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

    private init() {
        self.baseURL = UserDefaults.standard.string(forKey: "mimi_ai_base_url") ?? "https://api.deepseek.com/v1"
        self.modelID = UserDefaults.standard.string(forKey: "mimi_ai_model_id") ?? "deepseek-chat"
        self.apiKey = UserDefaults.standard.string(forKey: "mimi_ai_api_key") ?? ""
    }

    func askLifeQuestion(_ question: String, db: DatabaseManager) async {
        let contextRecords = db.records.filter { !$0.isPrivate }.prefix(15)
        let summaryLines = contextRecords.map { "[\($0.occurredAt.prefix(10))] (\($0.category)) \($0.title): \($0.content)" }.joined(separator: "\n")

        if apiKey.isEmpty && !baseURL.contains("127.0.0.1") && !baseURL.contains("localhost") {
            let matched = contextRecords.filter { $0.title.contains(question) || $0.content.contains(question) || question.contains($0.category) }
            let list = matched.isEmpty ? Array(contextRecords.prefix(5)) : matched
            let answer = """
            【本地离线检索结果】
            共找到 \(list.count) 条相关记录：
            \(list.map { "• [\($0.occurredAt.prefix(10))] \($0.title)：\($0.content.prefix(60))" }.joined(separator: "\n"))

            （未配置 DeepSeek API Key，以上为本地 SQLite 真实检索；可在「AI人生 -> 模型配置」中填入 Key）
            """
            db.saveQASession(question: question, answer: answer, modelName: "local_offline")
            return
        }

        guard let url = URL(string: "\(baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/")))/chat/completions") else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !apiKey.isEmpty { req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization") }

        let body: [String: Any] = [
            "model": modelID,
            "messages": [
                ["role": "system", "content": "你是咪咪 AI 人生档案的私人大脑。回答必须引用提供的真实记录日期，区分事实与推测。"],
                ["role": "user", "content": "问题：\(question)\n\n真实记录：\n\(summaryLines)"]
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
                db.saveQASession(question: question, answer: content, modelName: modelID)
                return
            }
        } catch {
            db.saveQASession(question: question, answer: "AI 调用失败：\(error.localizedDescription)", modelName: "error")
            return
        }
    }
}

import SwiftUI

struct AILifeView: View {
    @EnvironmentObject var db: DatabaseManager
    @StateObject private var ai = AIService.shared
    @State private var question = ""
    @State private var isAsking = false

    var body: some View {
        NavigationStack {
            List {
                Section("AI 人生问答") {
                    HStack {
                        TextField("例如：我最近身体有什么变化？", text: $question)
                        Button(isAsking ? "..." : "提问") {
                            Task {
                                isAsking = true
                                await ai.askLifeQuestion(question, db: db)
                                question = ""
                                isAsking = false
                            }
                        }
                        .disabled(question.isEmpty || isAsking)
                    }
                }

                Section("问答历史") {
                    if db.qaSessions.isEmpty {
                        Text("暂无问答记录").foregroundStyle(.secondary)
                    } else {
                        ForEach(db.qaSessions) { s in
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Q: \(s.question)").font(.headline)
                                Text(s.answer).font(.subheadline).foregroundStyle(.secondary)
                                Text(s.modelName).font(.caption2).foregroundStyle(.tertiary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                Section("AI 模型配置 (DeepSeek / 本地模型)") {
                    TextField("API Base URL", text: $ai.baseURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("模型 ID", text: $ai.modelID)
                        .textInputAutocapitalization(.never)
                    SecureField("API Key (留空则离线检索)", text: $ai.apiKey)
                }
            }
            .navigationTitle("AI 人生大脑")
        }
    }
}

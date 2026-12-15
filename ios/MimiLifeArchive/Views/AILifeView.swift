import SwiftUI

struct AILifeView: View {
    @EnvironmentObject var db: DatabaseManager
    @StateObject private var ai = AIService.shared
    @State private var question = ""
    @State private var isAsking = false
    @State private var selectedPeriod = "每日"
    @State private var periodSummary = ""
    @State private var generatingSummary = false

    var body: some View {
        NavigationStack {
            List {
                Section("AI 人生问答（基于真实档案）") {
                    HStack {
                        TextField("例如：我去年今天做了什么？", text: $question)
                        Button(isAsking ? "思考中" : "提问") {
                            Task {
                                isAsking = true
                                await ai.askLifeQuestion(question, db: db)
                                question = ""
                                isAsking = false
                            }
                        }
                        .disabled(question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isAsking)
                    }
                    if !ai.lastErrorLog.isEmpty {
                        Text("最近提示：\(ai.lastErrorLog)")
                            .font(.caption)
                            .foregroundStyle(MimiTheme.warmAmber)
                    }
                }

                Section("自动周期总结（日 / 周 / 月 / 年）") {
                    Picker("周期", selection: $selectedPeriod) {
                        Text("每日").tag("每日")
                        Text("每周").tag("每周")
                        Text("每月").tag("每月")
                        Text("年度").tag("年度")
                    }
                    .pickerStyle(.segmented)

                    Button(generatingSummary ? "正在整理..." : "生成\(selectedPeriod)生活总结") {
                        Task {
                            generatingSummary = true
                            periodSummary = await ai.generatePeriodSummary(period: selectedPeriod, db: db)
                            generatingSummary = false
                        }
                    }
                    .disabled(generatingSummary)

                    if !periodSummary.isEmpty {
                        Text(periodSummary)
                            .font(.subheadline)
                            .padding(.vertical, 4)
                    }
                }

                Section("长期记忆库（需用户确认后入档）") {
                    Button("从近期记录提取候选长期记忆") {
                        Task { await ai.extractCandidateMemories(db: db) }
                    }
                    if db.aiMemories.isEmpty {
                        Text("暂无长期记忆条目").foregroundStyle(.secondary)
                    } else {
                        ForEach(db.aiMemories) { mem in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(mem.title).font(.headline)
                                    Spacer()
                                    Text(mem.userConfirmed ? "已确认" : "待确认")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(mem.userConfirmed ? .green : MimiTheme.warmAmber)
                                }
                                Text(mem.content).font(.subheadline).foregroundStyle(.secondary)
                                if !mem.userConfirmed {
                                    HStack(spacing: 12) {
                                        Button("确认写入长期记忆") { db.confirmAIMemory(id: mem.id) }
                                            .font(.caption.weight(.semibold))
                                        Button("忽略删除", role: .destructive) { db.deleteAIMemory(id: mem.id) }
                                            .font(.caption)
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                        }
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

                Section("AI 模型配置（DeepSeek / 本地 Ollama）") {
                    HStack {
                        Text("模型状态")
                        Spacer()
                        MimiStatusPill(text: ai.isCloudConfigured ? "已配置接口" : "离线检索模式", isPositive: ai.isCloudConfigured)
                    }
                    TextField("API Base URL", text: $ai.baseURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("模型 ID", text: $ai.modelID)
                        .textInputAutocapitalization(.never)
                    SecureField("API Key (留空则离线检索)", text: $ai.apiKey)
                }
            }
            .navigationTitle("AI 人生")
        }
    }
}

import SwiftUI

struct AILifeView: View {
    @EnvironmentObject var db: DatabaseManager
    @StateObject private var ai = AIService.shared

    @State private var question = ""
    @State private var isAsking = false
    @State private var selectedPeriod = "每日"
    @State private var periodSummary = ""
    @State private var generatingSummary = false
    @State private var showModelSettings = false

    private let quickPrompts = [
        "我去年今天做了什么？",
        "我最近身体有什么变化？",
        "总结我最近经常做的事",
        "我过去有哪些重要决定？"
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: MimiTheme.sectionSpacing) {
                        // AI Hero Header
                        MimiCard(style: .tinted) {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    HStack(spacing: 8) {
                                        Image(systemName: "sparkles")
                                            .font(.title3.weight(.semibold))
                                            .foregroundStyle(MimiTheme.accent)
                                        Text("私人 AI 人生大脑")
                                            .font(.title3.bold())
                                    }
                                    Spacer()
                                    MimiStatusPill(text: ai.isCloudConfigured ? ai.modelID : "本地离线检索", isPositive: ai.isCloudConfigured)
                                }
                                Text("基于你本地 SQLite 真实记录进行检索与推理，严格区分客观事实与 AI 推测。")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(quickPrompts, id: \.self) { prompt in
                                            Button {
                                                question = prompt
                                            } label: {
                                                Text(prompt)
                                                    .font(.caption.weight(.medium))
                                                    .padding(.horizontal, 11)
                                                    .padding(.vertical, 6)
                                                    .background(MimiTheme.cardBackground)
                                                    .foregroundStyle(.primary)
                                                    .clipShape(Capsule())
                                            }
                                            .buttonStyle(MimiPressStyle())
                                        }
                                    }
                                }
                            }
                        }

                        // 3.0 AI Brain Deep Modules
                        VStack(alignment: .leading, spacing: 12) {
                            MimiSectionHeader(title: "深度记忆探索", systemImage: "cpu")
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                                NavigationLink { RelationshipGraphView() } label: {
                                    MimiStatTile(title: "关系网络", value: "\(db.people.count) 节点", systemImage: "point.3.connected.trianglepath.dotted", tint: .pink)
                                }.buttonStyle(MimiPressStyle())
                                NavigationLink { LifeTrendsView() } label: {
                                    MimiStatTile(title: "变化分析", value: "\(db.records.count) 样本", systemImage: "chart.xyaxis.line", tint: MimiTheme.cobalt)
                                }.buttonStyle(MimiPressStyle())
                            }
                            NavigationLink { DocumentaryStudioView() } label: {
                                MimiCard(padding: 14) {
                                    HStack {
                                        Label("AI 人生纪录片工坊", systemImage: "film.stack")
                                            .font(.headline)
                                            .foregroundStyle(MimiTheme.accent)
                                        Spacer()
                                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                                    }
                                }
                            }.buttonStyle(MimiPressStyle())
                        }

                        // Chat Bubbles
                        VStack(alignment: .leading, spacing: 12) {
                            MimiSectionHeader(title: "人生问答对话", systemImage: "bubble.left.and.bubble.right.fill")
                            if isAsking {
                                MimiLoadingView(message: "正在检索真实档案并思考...")
                            }
                            if db.qaSessions.isEmpty {
                                MimiCard {
                                    MimiEmptyState(systemImage: "brain.head.profile", title: "向你的人生档案提问", subtitle: "试试点击上方推荐问题，或在底部输入框自由提问。")
                                }
                            } else {
                                ForEach(db.qaSessions) { session in
                                    VStack(spacing: 10) {
                                        // User bubble
                                        HStack {
                                            Spacer(minLength: 48)
                                            Text(session.question)
                                                .font(.subheadline)
                                                .padding(.horizontal, 14)
                                                .padding(.vertical, 10)
                                                .background(MimiTheme.accent)
                                                .foregroundStyle(.white)
                                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                        }

                                        // AI bubble
                                        HStack {
                                            MimiCard(padding: 14) {
                                                VStack(alignment: .leading, spacing: 8) {
                                                    Text(session.answer)
                                                        .font(.subheadline)
                                                        .lineSpacing(4)
                                                    HStack {
                                                        Label(session.modelName, systemImage: "cpu")
                                                        Spacer()
                                                        Text(String(session.createdAt.prefix(16)).replacingOccurrences(of: "T", with: " "))
                                                    }
                                                    .font(.caption2)
                                                    .foregroundStyle(.tertiary)
                                                }
                                            }
                                            Spacer(minLength: 24)
                                        }
                                    }
                                }
                            }
                        }

                        // Period Summary Card
                        MimiCard {
                            VStack(alignment: .leading, spacing: 12) {
                                MimiSectionHeader(title: "智能周期总结", systemImage: "calendar.badge.clock")
                                Picker("周期", selection: $selectedPeriod) {
                                    Text("每日").tag("每日")
                                    Text("每周").tag("每周")
                                    Text("每月").tag("每月")
                                    Text("年度").tag("年度")
                                }
                                .pickerStyle(.segmented)

                                MimiButton(title: generatingSummary ? "正在整理..." : "生成\(selectedPeriod)总结", systemImage: "wand.and.stars", variant: .secondary, isDisabled: generatingSummary) {
                                    Task {
                                        generatingSummary = true
                                        periodSummary = await ai.generatePeriodSummary(period: selectedPeriod, db: db)
                                        generatingSummary = false
                                    }
                                }

                                if !periodSummary.isEmpty {
                                    Text(periodSummary)
                                        .font(.subheadline)
                                        .lineSpacing(4)
                                        .padding(12)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(MimiTheme.elevatedSurface)
                                        .clipShape(RoundedRectangle(cornerRadius: 12))
                                }
                            }
                        }

                        // Long-Term Memory Time Cards
                        VStack(alignment: .leading, spacing: 12) {
                            MimiSectionHeader(title: "长期记忆卡片", subtitle: "需你确认后写入永久记忆", systemImage: "tray.full.fill", actionTitle: "智能提取") {
                                Task { await ai.extractCandidateMemories(db: db) }
                            }

                            if db.aiMemories.isEmpty {
                                MimiCard {
                                    MimiEmptyState(systemImage: "sparkles.rectangle.stack", title: "暂无长期记忆", subtitle: "点击右上角「智能提取」，从近期记录中沉淀重要人物、地点与经验。")
                                }
                            } else {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 12) {
                                        ForEach(db.aiMemories) { mem in
                                            MimiCard(padding: 16) {
                                                VStack(alignment: .leading, spacing: 8) {
                                                    HStack {
                                                        Text(mem.memoryType.uppercased())
                                                            .font(.caption2.bold())
                                                            .foregroundStyle(MimiTheme.accent)
                                                        Spacer()
                                                        MimiStatusPill(text: mem.userConfirmed ? "已确认" : "待确认", isPositive: mem.userConfirmed)
                                                    }
                                                    Text(mem.title)
                                                        .font(.headline)
                                                        .lineLimit(1)
                                                    Text(mem.content)
                                                        .font(.caption)
                                                        .foregroundStyle(.secondary)
                                                        .lineLimit(3)
                                                    Spacer(minLength: 4)
                                                    if !mem.userConfirmed {
                                                        HStack(spacing: 8) {
                                                            Button("确认入档") {
                                                                withAnimation(.spring()) { db.confirmAIMemory(id: mem.id) }
                                                            }
                                                            .font(.caption.weight(.semibold))
                                                            .foregroundStyle(MimiTheme.accent)
                                                            Spacer()
                                                            Button("忽略") {
                                                                withAnimation(.spring()) { db.deleteAIMemory(id: mem.id) }
                                                            }
                                                            .font(.caption)
                                                            .foregroundStyle(.secondary)
                                                        }
                                                    }
                                                }
                                            }
                                            .frame(width: 240, height: 170)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 20)
                }

                // Bottom Chat Input Bar
                HStack(spacing: 10) {
                    MimiInput(placeholder: "询问关于你人生档案的任何问题...", text: $question, systemImage: "magnifyingglass")
                    Button {
                        let q = question.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !q.isEmpty else { return }
                        Task {
                            isAsking = true
                            question = ""
                            await ai.askLifeQuestion(q, db: db)
                            isAsking = false
                        }
                    } label: {
                        Image(systemName: "arrow.up")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.gray.opacity(0.4) : MimiTheme.accent)
                            .clipShape(Circle())
                    }
                    .buttonStyle(MimiPressStyle())
                    .disabled(question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isAsking)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial)
                .overlay(alignment: .top) { Divider().opacity(0.4) }
            }
            .background(MimiTheme.pageBackground)
            .navigationTitle("AI 人生")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showModelSettings = true } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .sheet(isPresented: $showModelSettings) {
                NavigationStack {
                    Form {
                        Section("模型连接状态") {
                            HStack {
                                Text("当前模式")
                                Spacer()
                                MimiStatusPill(text: ai.isCloudConfigured ? "云端/本地模型已配置" : "离线本地检索", isPositive: ai.isCloudConfigured)
                            }
                            if !ai.lastErrorLog.isEmpty {
                                Text("最近日志：\(ai.lastErrorLog)").font(.caption).foregroundStyle(MimiTheme.warmAmber)
                            }
                        }
                        Section("DeepSeek / 本地 Ollama 接口") {
                            TextField("API Base URL", text: $ai.baseURL)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            TextField("模型 ID", text: $ai.modelID)
                                .textInputAutocapitalization(.never)
                            SecureField("API Key（留空则离线检索）", text: $ai.apiKey)
                        }
                    }
                    .navigationTitle("AI 模型设置")
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("完成") { showModelSettings = false }
                        }
                    }
                }
            }
        }
    }
}

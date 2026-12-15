import SwiftUI

struct AILifeView: View {
    @EnvironmentObject var db: DatabaseManager
    @EnvironmentObject var settings: SettingsStore
    @StateObject private var ai = AIService.shared

    @State private var showFullChat = false
    @State private var initialPrompt = ""
    @State private var selectedPeriod = "每日"
    @State private var periodSummary = ""
    @State private var generatingSummary = false
    @State private var pulse = false

    private let quickPrompts: [(text: String, icon: String)] = [
        ("我去年今天做了什么？", "clock"),
        ("我最近身体发生了什么变化？", "heart"),
        ("我和家人去过哪里？", "airplane"),
        ("帮我整理今年的人生变化", "chart.line.uptrend.xyaxis"),
        ("我最近经常做什么事情？", "sparkles")
    ]

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: MimiTheme.sectionSpacing) {
                    // 1. Animated Neural Core Hero
                    neuralCoreHero

                    // 2. Natural Language Search & Fullscreen Chat Entry
                    VStack(alignment: .leading, spacing: 12) {
                        Button {
                            initialPrompt = ""
                            showFullChat = true
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "magnifyingglass")
                                    .foregroundStyle(settings.visualTheme.accentColor)
                                Text("向 AI 人生大脑提问或检索记忆...")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Image(systemName: "arrow.up")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 34, height: 34)
                                    .background(settings.visualTheme.accentColor)
                                    .clipShape(Circle())
                            }
                            .padding(.leading, 16)
                            .padding(.trailing, 8)
                            .padding(.vertical, 8)
                            .background(settings.visualTheme.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 18).stroke(MimiTheme.cardBorder, lineWidth: 1))
                            .shadow(color: MimiTheme.cardShadow, radius: 12, x: 0, y: 6)
                        }
                        .buttonStyle(MimiPressStyle())

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(quickPrompts, id: \.text) { p in
                                    Button {
                                        initialPrompt = p.text
                                        showFullChat = true
                                    } label: {
                                        Label(p.text, systemImage: p.icon)
                                            .font(.caption.weight(.medium))
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(settings.visualTheme.cardBackground)
                                            .foregroundStyle(.primary)
                                            .clipShape(Capsule())
                                            .overlay(Capsule().stroke(MimiTheme.cardBorder, lineWidth: 1))
                                    }
                                    .buttonStyle(MimiPressStyle())
                                }
                            }
                        }
                    }

                    // 3. Memory Exploration Center (Compact + 0.06 Watermark Icons)
                    VStack(alignment: .leading, spacing: 12) {
                        MimiSectionHeader(title: "记忆探索中心", systemImage: "point.3.connected.trianglepath.dotted")
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            NavigationLink { RelationshipGraphView() } label: {
                                explorationCard(title: "人生关系网络", value: "\(db.people.count) 人物", icon: "point.3.connected.trianglepath.dotted", tint: .pink)
                            }.buttonStyle(MimiPressStyle())
                            NavigationLink { LifeTrendsView() } label: {
                                explorationCard(title: "人生变化分析", value: "\(db.records.count) 记录", icon: "chart.xyaxis.line", tint: MimiTheme.cobalt)
                            }.buttonStyle(MimiPressStyle())
                        }
                    }

                    // 4. Pending Memories Confirmation
                    VStack(alignment: .leading, spacing: 12) {
                        let pendingCount = db.aiMemories.filter { !$0.userConfirmed }.count
                        MimiSectionHeader(title: "长期记忆管理 (\(pendingCount) 待确认)", systemImage: "tray.full.fill", actionTitle: "智能提取") {
                            Task { await ai.extractCandidateMemories(db: db) }
                        }
                        if db.aiMemories.isEmpty {
                            MimiCard {
                                Text("点击「智能提取」从近期真实记录中沉淀人物、地点与习惯记忆。")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } else {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(db.aiMemories) { mem in
                                        MimiCard(padding: 16) {
                                            VStack(alignment: .leading, spacing: 8) {
                                                HStack {
                                                    Text(mem.memoryType.uppercased()).font(.caption2.bold()).foregroundStyle(settings.visualTheme.accentColor)
                                                    Spacer()
                                                    MimiStatusPill(text: mem.userConfirmed ? "已确认" : "待确认", isPositive: mem.userConfirmed)
                                                }
                                                Text(mem.title).font(.headline).lineLimit(1)
                                                Text(mem.content).font(.caption).foregroundStyle(.secondary).lineLimit(3)
                                                Spacer(minLength: 4)
                                                if !mem.userConfirmed {
                                                    HStack {
                                                        Button("确认入档") { db.confirmAIMemory(id: mem.id) }
                                                            .font(.caption.bold()).foregroundStyle(settings.visualTheme.accentColor)
                                                        Spacer()
                                                        Button("忽略") { db.deleteAIMemory(id: mem.id) }
                                                            .font(.caption).foregroundStyle(.secondary)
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

                    // 5. Life Story Workshop
                    VStack(alignment: .leading, spacing: 12) {
                        MimiSectionHeader(title: "人生故事工坊", systemImage: "film.stack")
                        MimiCard {
                            VStack(alignment: .leading, spacing: 12) {
                                Picker("周期", selection: $selectedPeriod) {
                                    Text("每日").tag("每日")
                                    Text("每周").tag("每周")
                                    Text("每月").tag("每月")
                                    Text("年度").tag("年度")
                                }
                                .pickerStyle(.segmented)

                                MimiButton(title: generatingSummary ? "正在整理..." : "生成\(selectedPeriod)生活故事", systemImage: "wand.and.stars", variant: .secondary, isDisabled: generatingSummary) {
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
                                }
                            }
                        }

                        NavigationLink { DocumentaryStudioView() } label: {
                            MimiCard(padding: 16) {
                                HStack {
                                    Label("AI 人生纪录片工作室", systemImage: "film")
                                        .font(.headline)
                                        .foregroundStyle(settings.visualTheme.accentColor)
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                                }
                            }
                        }.buttonStyle(MimiPressStyle())
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(settings.visualTheme.pageBackground)
            .navigationTitle("AI 人生")
            .fullScreenCover(isPresented: $showFullChat) {
                AIChatFullScreenView(initialPrompt: initialPrompt)
            }
        }
    }

    private func explorationCard(title: String, value: String, icon: String, tint: Color) -> some View {
        ZStack(alignment: .bottomTrailing) {
            Image(systemName: icon)
                .font(.system(size: 52, weight: .light))
                .foregroundStyle(tint.opacity(0.06))
                .offset(x: 8, y: 10)

            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
                    .padding(7)
                    .background(tint.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                Text(value)
                    .font(.system(size: 19, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.primary)
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .background(settings.visualTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: MimiTheme.cardCorner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: MimiTheme.cardCorner).stroke(MimiTheme.cardBorder, lineWidth: 1))
        .shadow(color: MimiTheme.cardShadow, radius: 12, x: 0, y: 6)
    }

    private var neuralCoreHero: some View {
        let confirmedCount = db.aiMemories.filter(\.userConfirmed).count
        let pendingCount = db.aiMemories.filter { !$0.userConfirmed }.count

        return ZStack {
            RoundedRectangle(cornerRadius: MimiTheme.heroCorner, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(red: 22/255, green: 59/255, blue: 45/255), Color(red: 44/255, green: 94/255, blue: 74/255)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(height: 210)

            // Soft Breathing Glow Layers
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [Color.white.opacity(0.24), .clear], center: .center, startRadius: 8, endRadius: pulse ? 90 : 72))
                    .frame(width: 180, height: 180)
                Circle()
                    .fill(Color.white.opacity(0.12))
                    .frame(width: pulse ? 104 : 88, height: pulse ? 104 : 88)
                Circle()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 64, height: 64)
                Image(systemName: "sparkles")
                    .font(.system(size: 28, weight: .medium))
                    .foregroundStyle(.white)
            }
            .onAppear {
                guard settings.enableAnimations && !UIAccessibility.isReduceMotionEnabled else { return }
                withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
                    pulse = true
                }
            }

            VStack {
                HStack {
                    Text("已确认记忆 \(confirmedCount)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.85))
                    Spacer()
                    // Frosted Glass Model Pill in Top-Right
                    Menu {
                        Button("DeepSeek Chat") { ai.modelID = "deepseek-chat" }
                        Button("DeepSeek Reasoner") { ai.modelID = "deepseek-reasoner" }
                        Button("本地 Ollama") { ai.modelID = "qwen2.5:7b" }
                    } label: {
                        HStack(spacing: 4) {
                            Circle().fill(ai.isCloudConfigured ? Color.green : MimiTheme.warmAmber).frame(width: 6, height: 6)
                            Text(ai.isCloudConfigured ? "\(ai.modelID) ▾" : "离线检索 ▾")
                                .font(.caption2.weight(.semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                    }
                }
                Spacer()
                HStack {
                    Text("记录 \(db.records.count) · 待确认 \(pendingCount) · 问答 \(db.qaSessions.count)")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.28))
                        .clipShape(Capsule())
                    Spacer()
                }
            }
            .padding(16)
        }
    }
}

// MARK: - 独立全屏 AI 对话页面
struct AIChatFullScreenView: View {
    @EnvironmentObject var db: DatabaseManager
    @EnvironmentObject var settings: SettingsStore
    @StateObject private var ai = AIService.shared
    @Environment(\.dismiss) private var dismiss

    let initialPrompt: String
    @State private var input = ""
    @State private var isGenerating = false
    @State private var currentTask: Task<Void, Never>?
    @State private var showClearAlert = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 14) {
                        if isGenerating {
                            HStack {
                                MimiLoadingView(message: "正在检索真实档案并生成回答...")
                                Spacer()
                                Button("停止生成") {
                                    currentTask?.cancel()
                                    isGenerating = false
                                }
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.red)
                            }
                            .padding(.horizontal, 16)
                        }

                        if db.qaSessions.isEmpty {
                            MimiEmptyState(systemImage: "sparkles", title: "独立 AI 对话空间", subtitle: "回答严格基于本地真实记录，区分客观事实与 AI 推测。")
                        } else {
                            ForEach(db.qaSessions) { session in
                                VStack(spacing: 10) {
                                    HStack {
                                        Spacer(minLength: 48)
                                        Text(session.question)
                                            .font(.subheadline)
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 10)
                                            .background(settings.visualTheme.accentColor)
                                            .foregroundStyle(.white)
                                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    }
                                    MimiCard(padding: 14) {
                                        VStack(alignment: .leading, spacing: 8) {
                                            Text(session.answer)
                                                .font(.subheadline)
                                                .lineSpacing(4)
                                            HStack(spacing: 12) {
                                                Label(session.modelName, systemImage: "cpu")
                                                Spacer()
                                                Button {
                                                    UIPasteboard.general.string = session.answer
                                                } label: {
                                                    Label("复制", systemImage: "doc.on.doc")
                                                }
                                                Button {
                                                    sendQuestion(session.question)
                                                } label: {
                                                    Label("重试", systemImage: "arrow.clockwise")
                                                }
                                            }
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(16)
                }

                HStack(spacing: 10) {
                    MimiInput(placeholder: "输入你的问题...", text: $input, systemImage: "sparkles")
                    Button {
                        sendQuestion(input)
                    } label: {
                        Image(systemName: "arrow.up")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.gray.opacity(0.4) : settings.visualTheme.accentColor)
                            .clipShape(Circle())
                    }
                    .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isGenerating)
                }
                .padding(14)
                .background(.ultraThinMaterial)
            }
            .background(settings.visualTheme.pageBackground)
            .navigationTitle("AI 人生对话")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("清空") { showClearAlert = true }
                        .disabled(db.qaSessions.isEmpty)
                }
            }
            .alert("确认清空对话历史？", isPresented: $showClearAlert) {
                Button("取消", role: .cancel) {}
                Button("清空", role: .destructive) {
                    db.execSQL("DELETE FROM ai_qa_sessions")
                    db.loadQA()
                }
            }
            .onAppear {
                if !initialPrompt.isEmpty {
                    input = initialPrompt
                }
            }
        }
    }

    private func sendQuestion(_ text: String) {
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        input = ""
        isGenerating = true
        currentTask = Task {
            await ai.askLifeQuestion(q, db: db)
            isGenerating = false
        }
    }
}

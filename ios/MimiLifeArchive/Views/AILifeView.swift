import SwiftUI

struct AILifeView: View {
    @EnvironmentObject var db: DatabaseManager
    @EnvironmentObject var settings: SettingsStore
    @StateObject private var ai = AIService.shared

    @State private var showFullChat = false
    @State private var showModelSettings = false
    @State private var showMemoriesSheet = false
    @State private var initialPrompt = ""
    @State private var pulse = false

    private let quickPrompts: [(text: String, icon: String?)] = [
        ("我去年今天做了什么？", "sparkles"),
        ("最近生活发生了哪些变化？", "chart.line.uptrend.xyaxis"),
        ("帮我回顾最近一个月", nil)
    ]

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                ZStack(alignment: .top) {
                    // Top Deep Forest-Green Curved Backdrop
                    LinearGradient(
                        colors: [Color(red: 22/255, green: 59/255, blue: 45/255), Color(red: 44/255, green: 94/255, blue: 74/255)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .frame(height: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .ignoresSafeArea(edges: .top)

                    VStack(spacing: 18) {
                        // Top Bar on Deep Green
                        HStack {
                            Text("AI 人生")
                                .font(.system(size: 26, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Spacer()
                            Menu {
                                Button("DeepSeek Chat") { ai.modelID = "deepseek-chat" }
                                Button("DeepSeek Reasoner") { ai.modelID = "deepseek-reasoner" }
                                Button("本地 Ollama") { ai.modelID = "qwen2.5:7b" }
                            } label: {
                                Text(ai.isCloudConfigured ? ai.modelID : "DeepSeek / 离线")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(.ultraThinMaterial)
                                    .clipShape(Capsule())
                            }
                            Button { showModelSettings = true } label: {
                                Image(systemName: "gearshape")
                                    .font(.subheadline)
                                    .foregroundStyle(.white)
                                    .frame(width: 32, height: 32)
                                    .background(.ultraThinMaterial)
                                    .clipShape(Circle())
                            }
                        }
                        .padding(.top, 8)

                        // Overlapping Glowing Neural Orb Card
                        neuralOrbCard

                        // Search / Ask Bar
                        Button {
                            initialPrompt = ""
                            showFullChat = true
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "magnifyingglass")
                                    .foregroundStyle(.secondary)
                                Text("向 AI 人生大脑提问或检索记忆...")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Image(systemName: "mic")
                                    .foregroundStyle(.secondary)
                                Image(systemName: "paperplane.fill")
                                    .font(.subheadline)
                                    .foregroundStyle(settings.visualTheme.accentColor)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 13)
                            .background(settings.visualTheme.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(MimiTheme.cardBorder, lineWidth: 1))
                            .shadow(color: MimiTheme.cardShadow, radius: 10, x: 0, y: 4)
                        }
                        .buttonStyle(MimiPressStyle())

                        // Quick Prompt Pills
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(quickPrompts, id: \.text) { p in
                                    Button {
                                        initialPrompt = p.text
                                        showFullChat = true
                                    } label: {
                                        HStack(spacing: 5) {
                                            if let icon = p.icon {
                                                Image(systemName: icon)
                                                    .font(.caption2)
                                                    .foregroundStyle(MimiTheme.warmAmber)
                                            }
                                            Text(p.text)
                                                .font(.caption.weight(.medium))
                                        }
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

                        // 记忆探索 2x2 Tinted Bento Grid
                        VStack(alignment: .leading, spacing: 12) {
                            Text("记忆探索")
                                .font(.headline.bold())

                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                                NavigationLink { RelationshipGraphView() } label: {
                                    tintedBentoCard(
                                        value: "\(db.people.count) 人物",
                                        subtitle: "人生关系图谱",
                                        icon: "point.3.connected.trianglepath.dotted",
                                        tint: .pink,
                                        bgTint: Color.pink.opacity(0.08)
                                    )
                                }.buttonStyle(MimiPressStyle())

                                NavigationLink { LifeTrendsView() } label: {
                                    tintedBentoCard(
                                        value: "\(db.records.count) 记录",
                                        subtitle: "变化分析",
                                        icon: "chart.xyaxis.line",
                                        tint: MimiTheme.cobalt,
                                        bgTint: MimiTheme.cobalt.opacity(0.08)
                                    )
                                }.buttonStyle(MimiPressStyle())

                                Button { showMemoriesSheet = true } label: {
                                    tintedBentoCard(
                                        value: "长期记忆管理",
                                        subtitle: "\(db.aiMemories.count) 条记忆 · 点击整理",
                                        icon: "tray.full.fill",
                                        tint: settings.visualTheme.accentColor,
                                        bgTint: settings.visualTheme.softAccentBackground
                                    )
                                }.buttonStyle(MimiPressStyle())

                                NavigationLink { DocumentaryStudioView() } label: {
                                    tintedBentoCard(
                                        value: "人生故事工坊",
                                        subtitle: "纪录片 · 周期总结",
                                        icon: "film.stack",
                                        tint: MimiTheme.warmAmber,
                                        bgTint: MimiTheme.warmAmber.opacity(0.10)
                                    )
                                }.buttonStyle(MimiPressStyle())
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 28)
                }
            }
            .background(settings.visualTheme.pageBackground)
            .navigationBarHidden(true)
            .fullScreenCover(isPresented: $showFullChat) {
                AIChatFullScreenView(initialPrompt: initialPrompt)
            }
            .sheet(isPresented: $showModelSettings) {
                NavigationStack {
                    SettingsAIView()
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("完成") { showModelSettings = false }
                            }
                        }
                }
            }
            .sheet(isPresented: $showMemoriesSheet) {
                AIMemoriesSheet()
            }
        }
    }

    private var neuralOrbCard: some View {
        let confirmedCount = db.aiMemories.filter(\.userConfirmed).count
        let pendingCount = db.aiMemories.filter { !$0.userConfirmed }.count

        return VStack(spacing: 0) {
            ZStack {
                LinearGradient(
                    colors: [Color(red: 44/255, green: 94/255, blue: 74/255).opacity(0.90), settings.visualTheme.cardBackground],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 175)

                // Soft Breathing Golden-Green Orb
                ZStack {
                    Circle()
                        .fill(RadialGradient(colors: [MimiTheme.warmAmber.opacity(0.45), .clear], center: .center, startRadius: 8, endRadius: pulse ? 86 : 70))
                        .frame(width: 170, height: 170)
                    Circle()
                        .stroke(Color.white.opacity(0.32), lineWidth: 1.2)
                        .frame(width: pulse ? 132 : 114, height: pulse ? 132 : 114)
                    Circle()
                        .stroke(MimiTheme.warmAmber.opacity(0.45), lineWidth: 1.2)
                        .frame(width: 82, height: 82)
                    Circle()
                        .fill(RadialGradient(colors: [Color.white.opacity(0.85), MimiTheme.warmAmber.opacity(0.35)], center: .center, startRadius: 2, endRadius: 36))
                        .frame(width: 56, height: 56)
                }
                .onAppear {
                    guard settings.enableAnimations && !UIAccessibility.isReduceMotionEnabled else { return }
                    withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) {
                        pulse = true
                    }
                }
            }

            VStack(spacing: 4) {
                Text("AI 记忆大脑 · 已整理 \(confirmedCount) 件核心记忆")
                    .font(.subheadline.bold())
                Text("记录 \(db.records.count) · 待确认 \(pendingCount) · 问答 \(db.qaSessions.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(settings.visualTheme.cardBackground)
        }
        .clipShape(RoundedRectangle(cornerRadius: MimiTheme.cardCorner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: MimiTheme.cardCorner).stroke(MimiTheme.cardBorder, lineWidth: 1))
        .shadow(color: MimiTheme.cardShadow, radius: 14, x: 0, y: 6)
    }

    private func tintedBentoCard(value: String, subtitle: String, icon: String, tint: Color, bgTint: Color) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(value)
                    .font(.subheadline.bold())
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(tint)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 68)
        .background(bgTint)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(tint.opacity(0.15), lineWidth: 1))
    }
}

struct AIMemoriesSheet: View {
    @EnvironmentObject var db: DatabaseManager
    @EnvironmentObject var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss
    @State private var pendingDeleteMem: AIMemoryItem? = nil

    var body: some View {
        NavigationStack {
            List {
                Button("从近期记录智能提取候选记忆") {
                    Task { await AIService.shared.extractCandidateMemories(db: db) }
                }
                if db.aiMemories.isEmpty {
                    Text("暂无长期记忆条目").foregroundStyle(.secondary)
                } else {
                    ForEach(db.aiMemories) { mem in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(mem.title).font(.headline)
                                Spacer()
                                MimiStatusPill(text: mem.userConfirmed ? "已确认" : "待确认", isPositive: mem.userConfirmed)
                            }
                            Text(mem.content).font(.subheadline).foregroundStyle(.secondary)
                            if !mem.userConfirmed {
                                HStack {
                                    Button("确认入档") { db.confirmAIMemory(id: mem.id) }
                                        .foregroundStyle(settings.visualTheme.accentColor)
                                    Spacer()
                                    Button("忽略", role: .destructive) { pendingDeleteMem = mem }
                                }
                                .font(.caption.bold())
                            }
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) { pendingDeleteMem = mem } label: { Label("删除", systemImage: "trash") }
                        }
                    }
                }
            }
            .navigationTitle("长期记忆管理")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } }
            }
            .confirmationDialog(
                pendingDeleteMem.map { "确定移除 AI 记忆「\($0.title)」吗？" } ?? "确定移除吗？",
                isPresented: Binding(get: { pendingDeleteMem != nil }, set: { if !$0 { pendingDeleteMem = nil } }),
                titleVisibility: .visible
            ) {
                Button("移入回收站", role: .destructive) {
                    if let mem = pendingDeleteMem {
                        db.deleteAIMemory(id: mem.id)
                        pendingDeleteMem = nil
                    }
                }
                Button("取消", role: .cancel) { pendingDeleteMem = nil }
            } message: {
                Text("仅移除该 AI 记忆条目，不会删除原始生活记录。")
            }
        }
    }
}

// MARK: - 独立全屏 AI 对话页面
struct AIChatFullScreenView: View {
    @EnvironmentObject var db: DatabaseManager
    @EnvironmentObject var settings: SettingsStore
    @StateObject private var ai = AIService.shared
    @Environment(\.dismiss) private var dismiss
    @State private var pendingDeleteMem: AIMemoryItem? = nil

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
                ToolbarItem(placement: .topBarLeading) { Button("关闭") { dismiss() } }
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
                if !initialPrompt.isEmpty { input = initialPrompt }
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

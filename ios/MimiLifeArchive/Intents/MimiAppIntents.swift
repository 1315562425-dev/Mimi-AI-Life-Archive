import Foundation
import AppIntents

@available(iOS 16.0, *)
struct QuickTextRecordIntent: AppIntent {
    static var title: LocalizedStringResource = "快速记录人生片段"
    static var description = IntentDescription("快速将一条文字记录保存到咪咪 AI 人生档案。")

    @Parameter(title: "标题", default: "快捷记录")
    var titleText: String

    @Parameter(title: "内容")
    var contentText: String

    func perform() async throws -> some IntentResult & ProvidesDialog {
        await MainActor.run {
            DatabaseManager.shared.addRecord(
                type: .text,
                title: titleText,
                content: contentText,
                location: "",
                category: "日常",
                mood: ""
            )
        }
        return .result(dialog: "已保存到咪咪 AI 人生档案：\(titleText)")
    }
}

@available(iOS 16.0, *)
struct QueryTodayTasksIntent: AppIntent {
    static var title: LocalizedStringResource = "查询今日待办"
    static var description = IntentDescription("查看咪咪 AI 人生档案中的未完成任务。")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let count = await MainActor.run {
            DatabaseManager.shared.tasks.filter { $0.status != "done" }.count
        }
        return .result(dialog: "你当前有 \(count) 项未完成任务。")
    }
}

@available(iOS 16.0, *)
struct CreateTimeCapsuleIntent: AppIntent {
    static var title: LocalizedStringResource = "创建未来时间胶囊"
    static var description = IntentDescription("给未来的自己写一封时间胶囊。")

    @Parameter(title: "标题")
    var capsuleTitle: String

    @Parameter(title: "内容")
    var capsuleContent: String

    @Parameter(title: "开启日期 (YYYY-MM-DD)")
    var openDate: String

    func perform() async throws -> some IntentResult & ProvidesDialog {
        await MainActor.run {
            DatabaseManager.shared.addTimeCapsule(title: capsuleTitle, content: capsuleContent, openDate: openDate)
        }
        return .result(dialog: "时间胶囊「\(capsuleTitle)」已封存，将在 \(openDate) 开启。")
    }
}

@available(iOS 16.0, *)
struct MimiShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: QuickTextRecordIntent(),
            phrases: ["在\(.applicationName)记录一条生活"],
            shortTitle: "快速记录",
            systemImageName: "square.and.pencil"
        )
        AppShortcut(
            intent: QueryTodayTasksIntent(),
            phrases: ["查询\(.applicationName)今日待办"],
            shortTitle: "今日待办",
            systemImageName: "checklist"
        )
    }
}

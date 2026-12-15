import Foundation
import ActivityKit

@available(iOS 16.1, *)
struct MimiTaskAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var taskTitle: String
        var progress: Double
        var statusText: String
    }
    var jobType: String
}

@MainActor
final class LiveActivityManager: ObservableObject {
    static let shared = LiveActivityManager()
    @Published var isActive = false

    func startTaskActivity(jobType: String, title: String) {
        if #available(iOS 16.1, *) {
            guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            let attrs = MimiTaskAttributes(jobType: jobType)
            let state = MimiTaskAttributes.ContentState(taskTitle: title, progress: 0.1, statusText: "正在处理...")
            _ = try? Activity<MimiTaskAttributes>.request(attributes: attrs, contentState: state)
            isActive = true
        }
    }
}

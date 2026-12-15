import Foundation

@MainActor
final class SyncService: ObservableObject {
    static let shared = SyncService()

    @Published var hostAddress: String {
        didSet { UserDefaults.standard.set(hostAddress, forKey: "mimi_sync_host") }
    }
    @Published var hostPort: String {
        didSet { UserDefaults.standard.set(hostPort, forKey: "mimi_sync_port") }
    }
    @Published var syncToken: String {
        didSet { UserDefaults.standard.set(syncToken, forKey: "mimi_sync_token") }
    }
    @Published var statusText: String = "本地离线模式（未连接 Windows）"
    @Published var lastErrorLog: String = ""

    private init() {
        self.hostAddress = UserDefaults.standard.string(forKey: "mimi_sync_host") ?? ""
        self.hostPort = UserDefaults.standard.string(forKey: "mimi_sync_port") ?? "19527"
        self.syncToken = UserDefaults.standard.string(forKey: "mimi_sync_token") ?? ""
        if !syncToken.isEmpty && !hostAddress.isEmpty {
            self.statusText = "已配对 (\(hostAddress):\(hostPort)) · 按需同步"
        }
    }

    private func validateHost() -> URL? {
        let trimmed = hostAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            statusText = "未配置 Windows 局域网 IP（本地离线可用）"
            return nil
        }
        if trimmed == "localhost" || trimmed == "127.0.0.1" {
            statusText = "iPhone 端不可使用 localhost/127.0.0.1，请填写 Windows 局域网 IP"
            lastErrorLog = "拒绝无效地址：\(trimmed)"
            return nil
        }
        return URL(string: "http://\(trimmed):\(hostPort)")
    }

    func pairWithWindows(pin: String, db: DatabaseManager) async {
        guard let base = validateHost() else { return }
        let url = base.appendingPathComponent("api/sync/pair")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 12
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "device_id": db.deviceId,
            "device_name": "Mimi iPhone",
            "platform": "ios",
            "pin": pin
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
                statusText = "配对失败 (HTTP \(http.statusCode))"
                lastErrorLog = String(data: data, encoding: .utf8) ?? ""
                return
            }
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let token = json["sync_token"] as? String {
                self.syncToken = token
                self.statusText = "配对成功！"
                self.lastErrorLog = ""
            } else {
                self.statusText = "配对失败，请检查 PIN 码"
            }
        } catch {
            self.statusText = "Windows 不可达，保持本地离线运行"
            self.lastErrorLog = error.localizedDescription
        }
    }

    func syncDelta(db: DatabaseManager) async {
        guard !syncToken.isEmpty else {
            statusText = "请先在下方配对 Windows 设备"
            return
        }
        guard let base = validateHost() else { return }
        let url = base.appendingPathComponent("api/sync/delta")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(db.deviceId, forHTTPHeaderField: "X-Mimi-Device-Id")
        req.setValue(syncToken, forHTTPHeaderField: "X-Mimi-Sync-Token")

        let sinceVer = UserDefaults.standard.integer(forKey: "mimi_last_remote_sync_ver")
        let changes: [[String: Any]] = db.records.map { r in
            [
                "table_name": "records",
                "record_id": r.id,
                "sync_version": r.syncVersion,
                "updated_at": r.updatedAt,
                "checksum": r.checksum,
                "payload": [
                    "id": r.id, "record_type": r.recordType, "title": r.title, "content": r.content,
                    "occurred_at": r.occurredAt, "location_name": r.locationName, "tags_json": r.tagsJson,
                    "category": r.category, "mood": r.mood, "is_favorite": r.isFavorite ? 1 : 0,
                    "is_private": r.isPrivate ? 1 : 0, "version": r.version, "sync_version": r.syncVersion,
                    "device_id": r.deviceId, "checksum": r.checksum, "created_at": r.createdAt, "updated_at": r.updatedAt
                ]
            ]
        }
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["since_sync_version": sinceVer, "changes": changes])

        do {
            let (data, _) = try await URLSession.shared.data(for: req)
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let serverVer = json["server_sync_version"] as? Int {
                if let remoteChanges = json["changes"] as? [[String: Any]] {
                    for ch in remoteChanges {
                        if (ch["table_name"] as? String) == "records",
                           let payload = ch["payload"] as? [String: Any] {
                            db.applyPulledRecord(payload)
                        }
                    }
                    db.loadRecords()
                }
                UserDefaults.standard.set(serverVer, forKey: "mimi_last_remote_sync_ver")
                let pushed = json["pushed"] as? Int ?? 0
                let pulled = json["pulled"] as? Int ?? 0
                let conflicts = json["conflicts"] as? Int ?? 0
                statusText = "同步完成：上传 \(pushed)，拉取 \(pulled)，冲突 \(conflicts)"
                lastErrorLog = ""
            }
        } catch {
            statusText = "同步失败（离线不受影响）：\(error.localizedDescription)"
            lastErrorLog = error.localizedDescription
        }
    }
}

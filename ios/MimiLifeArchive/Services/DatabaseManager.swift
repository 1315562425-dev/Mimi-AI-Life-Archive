import Foundation
import SQLite3
import CryptoKit

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

@MainActor
final class DatabaseManager: ObservableObject {
    static let shared = DatabaseManager()

    private var db: OpaquePointer?
    let dbURL: URL
    let mediaDir: URL

    @Published var records: [LifeRecord] = []
    @Published var deletedRecords: [LifeRecord] = []
    @Published var people: [PersonProfile] = []
    @Published var healthMetrics: [HealthMetric] = []
    @Published var financeAccounts: [FinanceAccount] = []
    @Published var financeTransactions: [FinanceTransaction] = []
    @Published var assets: [AssetItem] = []
    @Published var trips: [TripItem] = []
    @Published var documents: [DocumentItem] = []
    @Published var goals: [GoalItem] = []
    @Published var habits: [HabitItem] = []
    @Published var tasks: [TaskItem] = []
    @Published var qaSessions: [QASession] = []
    @Published var insights: [ObserverInsight] = []
    @Published var mediaAssets: [MediaAsset] = []
    @Published var deletedMediaAssets: [MediaAsset] = []
    @Published var deletedArchiveItems: [DeletedArchiveItem] = []
    @Published var aiMemories: [AIMemoryItem] = []
    @Published var timeCapsules: [TimeCapsuleItem] = []
    @Published var anniversaries: [AnniversaryItem] = []
    @Published var exhibitions: [DigitalExhibition] = []
    @Published var todayCover: DailyCoverConfig?
    @Published var mediaCount: Int = 0

    var deviceId: String {
        if let id = UserDefaults.standard.string(forKey: "mimi_device_id") { return id }
        let id = UUID().uuidString
        UserDefaults.standard.set(id, forKey: "mimi_device_id")
        return id
    }

    private init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        self.dbURL = docs.appendingPathComponent("mimi-life-archive.sqlite")
        self.mediaDir = docs.appendingPathComponent("MimiMedia", isDirectory: true)
        try? FileManager.default.createDirectory(at: mediaDir, withIntermediateDirectories: true)
        openAndMigrate()
        reloadAll()
    }

    private func openAndMigrate() {
        if sqlite3_open_v2(dbURL.path, &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil) != SQLITE_OK {
            print("Failed to open SQLite database")
            return
        }
        execSQL("""
        PRAGMA foreign_keys = ON;
        PRAGMA journal_mode = WAL;
        CREATE TABLE IF NOT EXISTS records (
            id TEXT PRIMARY KEY, record_type TEXT NOT NULL, custom_type TEXT, title TEXT NOT NULL DEFAULT '',
            content TEXT NOT NULL DEFAULT '', occurred_at TEXT NOT NULL, location_name TEXT DEFAULT '',
            latitude REAL, longitude REAL, tags_json TEXT NOT NULL DEFAULT '[]', category TEXT NOT NULL DEFAULT '日常',
            mood TEXT DEFAULT '', mood_score INTEGER, people_ids_json TEXT NOT NULL DEFAULT '[]', event_id TEXT,
            metadata_json TEXT NOT NULL DEFAULT '{}', is_favorite INTEGER NOT NULL DEFAULT 0,
            is_private INTEGER NOT NULL DEFAULT 0, encrypted_payload TEXT, version INTEGER NOT NULL DEFAULT 1,
            sync_version INTEGER NOT NULL DEFAULT 1, device_id TEXT NOT NULL, checksum TEXT NOT NULL,
            created_at TEXT NOT NULL, updated_at TEXT NOT NULL, deleted_at TEXT
        );
        CREATE TABLE IF NOT EXISTS record_versions (
            id TEXT PRIMARY KEY, record_id TEXT NOT NULL, version INTEGER NOT NULL, snapshot_json TEXT NOT NULL,
            edited_by_device TEXT NOT NULL, created_at TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS ai_annotations (
            id TEXT PRIMARY KEY, target_type TEXT NOT NULL, target_id TEXT NOT NULL, summary TEXT DEFAULT '',
            generated_title TEXT DEFAULT '', suggested_category TEXT DEFAULT '', suggested_tags_json TEXT NOT NULL DEFAULT '[]',
            model_name TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL, updated_at TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS people (
            id TEXT PRIMARY KEY, name TEXT NOT NULL, relationship TEXT NOT NULL DEFAULT '朋友',
            is_family INTEGER NOT NULL DEFAULT 0, phone TEXT DEFAULT '', email TEXT DEFAULT '',
            birthday TEXT DEFAULT '', anniversary TEXT DEFAULT '', notes TEXT DEFAULT '',
            sync_version INTEGER NOT NULL DEFAULT 1, device_id TEXT NOT NULL, created_at TEXT NOT NULL, updated_at TEXT NOT NULL, deleted_at TEXT
        );
        CREATE TABLE IF NOT EXISTS health_metrics (
            id TEXT PRIMARY KEY, metric_type TEXT NOT NULL, value_num REAL, unit TEXT DEFAULT '',
            recorded_at TEXT NOT NULL, source TEXT NOT NULL DEFAULT 'manual', notes TEXT DEFAULT '',
            sync_version INTEGER NOT NULL DEFAULT 1, device_id TEXT NOT NULL, created_at TEXT NOT NULL, updated_at TEXT NOT NULL, deleted_at TEXT
        );
        CREATE TABLE IF NOT EXISTS finance_accounts (
            id TEXT PRIMARY KEY, name TEXT NOT NULL, account_type TEXT NOT NULL, balance REAL NOT NULL DEFAULT 0.0,
            sync_version INTEGER NOT NULL DEFAULT 1, device_id TEXT NOT NULL, created_at TEXT NOT NULL, updated_at TEXT NOT NULL, deleted_at TEXT
        );
        CREATE TABLE IF NOT EXISTS finance_transactions (
            id TEXT PRIMARY KEY, account_id TEXT NOT NULL, tx_type TEXT NOT NULL, amount REAL NOT NULL,
            category TEXT NOT NULL DEFAULT '日常消费', occurred_at TEXT NOT NULL, notes TEXT DEFAULT '',
            sync_version INTEGER NOT NULL DEFAULT 1, device_id TEXT NOT NULL, created_at TEXT NOT NULL, updated_at TEXT NOT NULL, deleted_at TEXT
        );
        CREATE TABLE IF NOT EXISTS assets (
            id TEXT PRIMARY KEY, name TEXT NOT NULL, category TEXT NOT NULL DEFAULT 'home_item',
            purchase_price REAL DEFAULT 0.0, warranty_until TEXT DEFAULT '', location_name TEXT DEFAULT '',
            sync_version INTEGER NOT NULL DEFAULT 1, device_id TEXT NOT NULL, created_at TEXT NOT NULL, updated_at TEXT NOT NULL, deleted_at TEXT
        );
        CREATE TABLE IF NOT EXISTS trips (
            id TEXT PRIMARY KEY, title TEXT NOT NULL, destination TEXT NOT NULL, start_date TEXT NOT NULL,
            total_cost REAL NOT NULL DEFAULT 0.0, diary TEXT DEFAULT '',
            sync_version INTEGER NOT NULL DEFAULT 1, device_id TEXT NOT NULL, created_at TEXT NOT NULL, updated_at TEXT NOT NULL, deleted_at TEXT
        );
        CREATE TABLE IF NOT EXISTS documents (
            id TEXT PRIMARY KEY, title TEXT NOT NULL, doc_category TEXT NOT NULL DEFAULT 'other',
            expires_at TEXT DEFAULT '', ocr_text TEXT DEFAULT '',
            sync_version INTEGER NOT NULL DEFAULT 1, device_id TEXT NOT NULL, created_at TEXT NOT NULL, updated_at TEXT NOT NULL, deleted_at TEXT
        );
        CREATE TABLE IF NOT EXISTS goals (
            id TEXT PRIMARY KEY, title TEXT NOT NULL, horizon TEXT NOT NULL DEFAULT 'monthly',
            progress_pct REAL NOT NULL DEFAULT 0.0, status TEXT NOT NULL DEFAULT 'active',
            sync_version INTEGER NOT NULL DEFAULT 1, device_id TEXT NOT NULL, created_at TEXT NOT NULL, updated_at TEXT NOT NULL, deleted_at TEXT
        );
        CREATE TABLE IF NOT EXISTS habits (
            id TEXT PRIMARY KEY, title TEXT NOT NULL, current_streak INTEGER NOT NULL DEFAULT 0, best_streak INTEGER NOT NULL DEFAULT 0,
            sync_version INTEGER NOT NULL DEFAULT 1, device_id TEXT NOT NULL, created_at TEXT NOT NULL, updated_at TEXT NOT NULL, deleted_at TEXT
        );
        CREATE TABLE IF NOT EXISTS tasks (
            id TEXT PRIMARY KEY, title TEXT NOT NULL, priority TEXT NOT NULL DEFAULT 'medium', status TEXT NOT NULL DEFAULT 'todo',
            sync_version INTEGER NOT NULL DEFAULT 1, device_id TEXT NOT NULL, created_at TEXT NOT NULL, updated_at TEXT NOT NULL, deleted_at TEXT
        );
        CREATE TABLE IF NOT EXISTS ai_qa_sessions (
            id TEXT PRIMARY KEY, question TEXT NOT NULL, answer TEXT NOT NULL, model_name TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS observer_insights (
            id TEXT PRIMARY KEY, title TEXT NOT NULL, evidence_summary TEXT NOT NULL, is_inference INTEGER NOT NULL DEFAULT 1, created_at TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS media_assets (
            id TEXT PRIMARY KEY, record_id TEXT, media_type TEXT NOT NULL, file_name TEXT NOT NULL,
            file_size INTEGER NOT NULL DEFAULT 0, sha256 TEXT NOT NULL, local_path TEXT NOT NULL,
            created_at TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS ai_memories (
            id TEXT PRIMARY KEY, memory_type TEXT NOT NULL, title TEXT NOT NULL, content TEXT NOT NULL,
            user_confirmed INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS time_capsules (
            id TEXT PRIMARY KEY, title TEXT NOT NULL, content TEXT NOT NULL, media_path TEXT DEFAULT '',
            open_date TEXT NOT NULL, is_private INTEGER NOT NULL DEFAULT 0, encrypted_payload TEXT,
            is_opened INTEGER NOT NULL DEFAULT 0, opened_at TEXT, sync_version INTEGER NOT NULL DEFAULT 1,
            device_id TEXT NOT NULL, created_at TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS anniversaries (
            id TEXT PRIMARY KEY, title TEXT NOT NULL, category TEXT NOT NULL DEFAULT 'custom',
            date_mmdd TEXT NOT NULL, origin_year INTEGER, notes TEXT DEFAULT '',
            sync_version INTEGER NOT NULL DEFAULT 1, device_id TEXT NOT NULL, created_at TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS digital_exhibitions (
            id TEXT PRIMARY KEY, title TEXT NOT NULL, subtitle TEXT DEFAULT '', theme TEXT NOT NULL DEFAULT '成长',
            cover_media_path TEXT DEFAULT '', item_ids_json TEXT NOT NULL DEFAULT '[]',
            sort_order INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS daily_covers (
            date_ymd TEXT PRIMARY KEY, media_path TEXT DEFAULT '', custom_title TEXT DEFAULT '',
            hide_private INTEGER NOT NULL DEFAULT 1, created_at TEXT NOT NULL
        );
        """)
        ensureColumn(table: "media_assets", column: "deleted_at", definition: "TEXT")
        ensureColumn(table: "anniversaries", column: "deleted_at", definition: "TEXT")
        ensureColumn(table: "time_capsules", column: "deleted_at", definition: "TEXT")
        ensureColumn(table: "digital_exhibitions", column: "deleted_at", definition: "TEXT")
        ensureColumn(table: "ai_memories", column: "deleted_at", definition: "TEXT")
        ensureColumn(table: "observer_insights", column: "deleted_at", definition: "TEXT")
        execSQL("CREATE INDEX IF NOT EXISTS idx_media_assets_record_id ON media_assets(record_id);")
        backfillReliableMediaLinks()
    }

    /// 仅在时间窗口内存在唯一匹配记录时，才为历史孤立媒体补全 record_id；无法可靠匹配的保持 NULL。
    private func backfillReliableMediaLinks() {
        var orphans: [(id: String, createdAt: String)] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id, created_at FROM media_assets WHERE record_id IS NULL", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                orphans.append((colStr(stmt, 0), colStr(stmt, 1)))
            }
        }
        sqlite3_finalize(stmt)
        guard !orphans.isEmpty else { return }

        let iso = ISO8601DateFormatter()
        for orphan in orphans {
            guard let mediaDate = iso.date(from: orphan.createdAt) else { continue }
            var matchedRecordIds: [String] = []
            var rStmt: OpaquePointer?
            if sqlite3_prepare_v2(db, "SELECT id, created_at FROM records WHERE deleted_at IS NULL", -1, &rStmt, nil) == SQLITE_OK {
                while sqlite3_step(rStmt) == SQLITE_ROW {
                    let rid = colStr(rStmt, 0)
                    if let rDate = iso.date(from: colStr(rStmt, 1)), abs(rDate.timeIntervalSince(mediaDate)) <= 120 {
                        matchedRecordIds.append(rid)
                    }
                }
            }
            sqlite3_finalize(rStmt)
            if matchedRecordIds.count == 1, let uniqueId = matchedRecordIds.first {
                var uStmt: OpaquePointer?
                if sqlite3_prepare_v2(db, "UPDATE media_assets SET record_id = ? WHERE id = ? AND record_id IS NULL", -1, &uStmt, nil) == SQLITE_OK {
                    sqlite3_bind_text(uStmt, 1, uniqueId, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(uStmt, 2, orphan.id, -1, SQLITE_TRANSIENT)
                    sqlite3_step(uStmt)
                }
                sqlite3_finalize(uStmt)
            }
        }
    }

    private func ensureColumn(table: String, column: String, definition: String) {
        var stmt: OpaquePointer?
        var exists = false
        if sqlite3_prepare_v2(db, "PRAGMA table_info(\(table))", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                if colStr(stmt, 1) == column {
                    exists = true
                    break
                }
            }
        }
        sqlite3_finalize(stmt)
        if !exists {
            execSQL("ALTER TABLE \(table) ADD COLUMN \(column) \(definition)")
        }
    }

    func execSQL(_ sql: String) {
        var err: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &err) != SQLITE_OK {
            if let err = err {
                print("SQLite error: \(String(cString: err))")
                sqlite3_free(err)
            }
        }
    }

    func nextSyncVersion() -> Int {
        let cur = UserDefaults.standard.integer(forKey: "mimi_sync_counter")
        let next = cur + 1
        UserDefaults.standard.set(next, forKey: "mimi_sync_counter")
        return next
    }

    static func nowISO() -> String {
        ISO8601DateFormatter().string(from: Date())
    }

    static func sha256(_ text: String) -> String {
        let digest = SHA256.hash(data: Data(text.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    func reloadAll() {
        loadRecords()
        loadMediaAssets()
        loadPeople()
        loadHealth()
        loadFinance()
        loadAssets()
        loadTrips()
        loadDocuments()
        loadButler()
        loadQA()
        loadAIMemories()
        loadTimeCapsules()
        loadAnniversaries()
        loadExhibitions()
        loadTodayCover()
        loadDeletedArchiveItems()
    }

    @discardableResult
    func saveMediaAsset(mediaType: String, fileName: String, data: Data, localPath: String, recordId: String? = nil) -> MediaAsset? {
        let sha = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        // Deduplicate active (non-deleted) assets by SHA-256
        var checkStmt: OpaquePointer?
        var existingId: String?
        if sqlite3_prepare_v2(db, "SELECT id FROM media_assets WHERE sha256 = ? AND deleted_at IS NULL LIMIT 1", -1, &checkStmt, nil) == SQLITE_OK {
            sqlite3_bind_text(checkStmt, 1, sha, -1, SQLITE_TRANSIENT)
            if sqlite3_step(checkStmt) == SQLITE_ROW { existingId = colStr(checkStmt, 0) }
        }
        sqlite3_finalize(checkStmt)
        if let eid = existingId {
            return mediaAssets.first { $0.id == eid }
        }

        let id = UUID().uuidString
        let now = Self.nowISO()
        let sql = "INSERT INTO media_assets (id, record_id, media_type, file_name, file_size, sha256, local_path, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)"
        var stmt: OpaquePointer?
        var inserted = false
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
            if let rid = recordId { sqlite3_bind_text(stmt, 2, rid, -1, SQLITE_TRANSIENT) } else { sqlite3_bind_null(stmt, 2) }
            sqlite3_bind_text(stmt, 3, mediaType, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 4, fileName, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(stmt, 5, Int64(data.count))
            sqlite3_bind_text(stmt, 6, sha, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 7, localPath, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 8, now, -1, SQLITE_TRANSIENT)
            inserted = (sqlite3_step(stmt) == SQLITE_DONE && sqlite3_changes(db) > 0)
        }
        sqlite3_finalize(stmt)
        guard inserted else { return nil }
        loadMediaAssets()
        return MediaAsset(id: id, recordId: recordId, mediaType: mediaType, fileName: fileName, fileSize: Int64(data.count), sha256: sha, localPath: localPath, createdAt: now, deletedAt: nil)
    }

    func mediaForRecord(id: String) -> [MediaAsset] {
        mediaAssets.filter { $0.recordId == id }
    }

    func deletedMediaForRecord(id: String) -> [MediaAsset] {
        deletedMediaAssets.filter { $0.recordId == id }
    }

    func loadMediaAssets() {
        mediaAssets = queryMediaAssets(deleted: false)
        deletedMediaAssets = queryMediaAssets(deleted: true)
        mediaCount = mediaAssets.count
    }

    private func queryMediaAssets(deleted: Bool) -> [MediaAsset] {
        var list: [MediaAsset] = []
        var stmt: OpaquePointer?
        let orderCol = deleted ? "deleted_at" : "created_at"
        let sql = "SELECT id, record_id, media_type, file_name, file_size, sha256, local_path, created_at, deleted_at FROM media_assets WHERE \(deleted ? "deleted_at IS NOT NULL" : "deleted_at IS NULL") ORDER BY \(orderCol) DESC LIMIT 200"
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                list.append(MediaAsset(
                    id: colStr(stmt, 0),
                    recordId: sqlite3_column_type(stmt, 1) == SQLITE_NULL ? nil : colStr(stmt, 1),
                    mediaType: colStr(stmt, 2),
                    fileName: colStr(stmt, 3),
                    fileSize: sqlite3_column_int64(stmt, 4),
                    sha256: colStr(stmt, 5),
                    localPath: colStr(stmt, 6),
                    createdAt: colStr(stmt, 7),
                    deletedAt: sqlite3_column_type(stmt, 8) == SQLITE_NULL ? nil : colStr(stmt, 8)
                ))
            }
        }
        sqlite3_finalize(stmt)
        return list
    }

    func saveAIAnnotation(targetId: String, summary: String, generatedTitle: String, suggestedCategory: String, tagsJson: String, modelName: String) {
        let id = UUID().uuidString; let now = Self.nowISO()
        let sql = "INSERT INTO ai_annotations (id, target_type, target_id, summary, generated_title, suggested_category, suggested_tags_json, model_name, created_at, updated_at) VALUES (?, 'record', ?, ?, ?, ?, ?, ?, ?, ?)"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, targetId, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, summary, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 4, generatedTitle, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 5, suggestedCategory, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 6, tagsJson, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 7, modelName, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 8, now, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 9, now, -1, SQLITE_TRANSIENT)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func annotationsForRecord(id: String) -> [AIAnnotation] {
        var list: [AIAnnotation] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id, target_id, summary, generated_title, suggested_category, suggested_tags_json, model_name, created_at FROM ai_annotations WHERE target_id = ? ORDER BY created_at DESC", -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
            while sqlite3_step(stmt) == SQLITE_ROW {
                list.append(AIAnnotation(id: colStr(stmt, 0), targetId: colStr(stmt, 1), summary: colStr(stmt, 2), generatedTitle: colStr(stmt, 3), suggestedCategory: colStr(stmt, 4), suggestedTagsJson: colStr(stmt, 5), modelName: colStr(stmt, 6), createdAt: colStr(stmt, 7)))
            }
        }
        sqlite3_finalize(stmt)
        return list
    }

    func saveAIMemory(type: String, title: String, content: String, confirmed: Bool = false) {
        let id = UUID().uuidString; let now = Self.nowISO()
        let sql = "INSERT INTO ai_memories (id, memory_type, title, content, user_confirmed, created_at) VALUES (?, ?, ?, ?, ?, ?)"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, type, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, title, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 4, content, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 5, confirmed ? 1 : 0)
            sqlite3_bind_text(stmt, 6, now, -1, SQLITE_TRANSIENT)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
        loadAIMemories()
    }

    func confirmAIMemory(id: String) {
        execSQL("UPDATE ai_memories SET user_confirmed = 1 WHERE id = '\(esc(id))'")
        loadAIMemories()
    }

    func deleteAIMemory(id: String) {
        _ = softDeleteEntity(kind: .aiMemory, id: id)
    }

    func loadAIMemories() {
        var list: [AIMemoryItem] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id, memory_type, title, content, user_confirmed, created_at FROM ai_memories WHERE deleted_at IS NULL ORDER BY created_at DESC LIMIT 100", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                list.append(AIMemoryItem(id: colStr(stmt, 0), memoryType: colStr(stmt, 1), title: colStr(stmt, 2), content: colStr(stmt, 3), userConfirmed: sqlite3_column_int(stmt, 4) == 1, createdAt: colStr(stmt, 5)))
            }
        }
        sqlite3_finalize(stmt)
        aiMemories = list
    }

    @discardableResult
    func permanentDeleteRecord(id: String) -> String? {
        // 1. Collect associated media paths & ids before transaction
        var mediaRows: [(id: String, path: String, sha: String)] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id, local_path, sha256 FROM media_assets WHERE record_id = ?", -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
            while sqlite3_step(stmt) == SQLITE_ROW {
                mediaRows.append((colStr(stmt, 0), colStr(stmt, 1), colStr(stmt, 2)))
            }
        }
        sqlite3_finalize(stmt)

        // 2. Transactional DB cleanup with row-count verification
        execSQL("BEGIN IMMEDIATE TRANSACTION;")
        var delMediaStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "DELETE FROM media_assets WHERE record_id = ?", -1, &delMediaStmt, nil) == SQLITE_OK {
            sqlite3_bind_text(delMediaStmt, 1, id, -1, SQLITE_TRANSIENT)
            if sqlite3_step(delMediaStmt) != SQLITE_DONE {
                let err = String(cString: sqlite3_errmsg(db))
                sqlite3_finalize(delMediaStmt)
                execSQL("ROLLBACK;")
                return err
            }
        }
        sqlite3_finalize(delMediaStmt)

        let safeId = esc(id)
        execSQL("DELETE FROM ai_annotations WHERE target_id = '\(safeId)'")
        execSQL("DELETE FROM record_versions WHERE record_id = '\(safeId)'")

        var delRecStmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "DELETE FROM records WHERE id = ?", -1, &delRecStmt, nil) == SQLITE_OK else {
            let err = String(cString: sqlite3_errmsg(db))
            execSQL("ROLLBACK;")
            return err
        }
        sqlite3_bind_text(delRecStmt, 1, id, -1, SQLITE_TRANSIENT)
        let rc = sqlite3_step(delRecStmt)
        let affected = sqlite3_changes(db)
        sqlite3_finalize(delRecStmt)
        guard rc == SQLITE_DONE, affected > 0 else {
            let err = rc != SQLITE_DONE ? String(cString: sqlite3_errmsg(db)) : "未找到需要永久删除的记录"
            execSQL("ROLLBACK;")
            return err
        }
        execSQL("COMMIT;")

        // 3. Remove unreferenced sandbox files & caches, tracking any cleanup errors
        var fileErrors: [String] = []
        for row in mediaRows where !row.path.isEmpty {
            var refCount = 0
            var refStmt: OpaquePointer?
            if sqlite3_prepare_v2(db, "SELECT COUNT(*) FROM media_assets WHERE local_path = ?", -1, &refStmt, nil) == SQLITE_OK {
                sqlite3_bind_text(refStmt, 1, row.path, -1, SQLITE_TRANSIENT)
                if sqlite3_step(refStmt) == SQLITE_ROW {
                    refCount = Int(sqlite3_column_int(refStmt, 0))
                }
            }
            sqlite3_finalize(refStmt)
            if refCount == 0 {
                if FileManager.default.fileExists(atPath: row.path) {
                    do {
                        try FileManager.default.removeItem(atPath: row.path)
                    } catch {
                        fileErrors.append(error.localizedDescription)
                    }
                }
                cleanupMediaCaches(assetId: row.id, sha256: row.sha, localPath: row.path)
                if todayCover?.mediaPath == row.path {
                    _ = clearTodayCover()
                }
            }
        }

        reloadAll()
        return fileErrors.isEmpty ? nil : "数据库记录已删除，但部分本地文件清理失败：\(fileErrors.joined(separator: "; "))"
    }

    @discardableResult
    func softDeleteMediaAsset(id: String) -> String? {
        let now = Self.nowISO()
        let sql = "UPDATE media_assets SET deleted_at = ? WHERE id = ?"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return String(cString: sqlite3_errmsg(db))
        }
        sqlite3_bind_text(stmt, 1, now, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 2, id, -1, SQLITE_TRANSIENT)
        let rc = sqlite3_step(stmt)
        sqlite3_finalize(stmt)
        guard rc == SQLITE_DONE else {
            return String(cString: sqlite3_errmsg(db))
        }
        loadMediaAssets()
        return nil
    }

    @discardableResult
    func restoreMediaAsset(id: String) -> String? {
        let sql = "UPDATE media_assets SET deleted_at = NULL WHERE id = ?"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return String(cString: sqlite3_errmsg(db))
        }
        sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
        let rc = sqlite3_step(stmt)
        sqlite3_finalize(stmt)
        guard rc == SQLITE_DONE else {
            return String(cString: sqlite3_errmsg(db))
        }
        loadMediaAssets()
        return nil
    }

    @discardableResult
    func permanentDeleteMediaAsset(id: String) -> String? {
        var path = ""
        var sha = ""
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT local_path, sha256 FROM media_assets WHERE id = ? LIMIT 1", -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
            if sqlite3_step(stmt) == SQLITE_ROW {
                path = colStr(stmt, 0)
                sha = colStr(stmt, 1)
            }
        }
        sqlite3_finalize(stmt)

        var delStmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "DELETE FROM media_assets WHERE id = ?", -1, &delStmt, nil) == SQLITE_OK else {
            return String(cString: sqlite3_errmsg(db))
        }
        sqlite3_bind_text(delStmt, 1, id, -1, SQLITE_TRANSIENT)
        let rc = sqlite3_step(delStmt)
        sqlite3_finalize(delStmt)
        guard rc == SQLITE_DONE else {
            return String(cString: sqlite3_errmsg(db))
        }

        // Only remove sandbox file & cached thumbnails if no other media_assets row references this path
        if !path.isEmpty {
            var refCount = 0
            var refStmt: OpaquePointer?
            if sqlite3_prepare_v2(db, "SELECT COUNT(*) FROM media_assets WHERE local_path = ?", -1, &refStmt, nil) == SQLITE_OK {
                sqlite3_bind_text(refStmt, 1, path, -1, SQLITE_TRANSIENT)
                if sqlite3_step(refStmt) == SQLITE_ROW {
                    refCount = Int(sqlite3_column_int(refStmt, 0))
                }
            }
            sqlite3_finalize(refStmt)
            if refCount == 0 {
                if FileManager.default.fileExists(atPath: path) {
                    try? FileManager.default.removeItem(atPath: path)
                }
                cleanupMediaCaches(assetId: id, sha256: sha, localPath: path)
            }
        }
        loadMediaAssets()
        return nil
    }

    private func cleanupMediaCaches(assetId: String, sha256: String, localPath: String) {
        let fm = FileManager.default
        let fileStem = URL(fileURLWithPath: localPath).deletingPathExtension().lastPathComponent
        let thumbSidecar = mediaDir.appendingPathComponent("\(fileStem)_thumb.jpg")
        if fm.fileExists(atPath: thumbSidecar.path) {
            try? fm.removeItem(at: thumbSidecar)
        }
        if let cachesDir = fm.urls(for: .cachesDirectory, in: .userDomainMask).first {
            let thumbDir = cachesDir.appendingPathComponent("MimiThumbnails", isDirectory: true)
            for key in [assetId, sha256, fileStem] where !key.isEmpty {
                let candidate = thumbDir.appendingPathComponent("\(key).jpg")
                if fm.fileExists(atPath: candidate.path) {
                    try? fm.removeItem(at: candidate)
                }
            }
        }
    }

    func deleteMediaAsset(id: String) {
        softDeleteMediaAsset(id: id)
    }

    // MARK: - 3.0 Time Capsules, Anniversaries, Exhibitions & Daily Cover
    func addTimeCapsule(title: String, content: String, mediaPath: String = "", openDate: String, isPrivate: Bool = false) {
        let id = UUID().uuidString; let now = Self.nowISO()
        let sql = "INSERT INTO time_capsules (id, title, content, media_path, open_date, is_private, is_opened, sync_version, device_id, created_at) VALUES (?, ?, ?, ?, ?, ?, 0, ?, ?, ?)"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, title, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, content, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 4, mediaPath, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 5, openDate, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 6, isPrivate ? 1 : 0)
            sqlite3_bind_int(stmt, 7, Int32(nextSyncVersion()))
            sqlite3_bind_text(stmt, 8, deviceId, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 9, now, -1, SQLITE_TRANSIENT)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
        loadTimeCapsules()
    }

    func openTimeCapsule(id: String) {
        let now = Self.nowISO()
        execSQL("UPDATE time_capsules SET is_opened = 1, opened_at = '\(now)' WHERE id = '\(esc(id))'")
        loadTimeCapsules()
    }

    func loadTimeCapsules() {
        var list: [TimeCapsuleItem] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id, title, content, media_path, open_date, is_private, is_opened, opened_at, created_at FROM time_capsules WHERE deleted_at IS NULL ORDER BY open_date ASC", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                list.append(TimeCapsuleItem(
                    id: colStr(stmt, 0), title: colStr(stmt, 1), content: colStr(stmt, 2),
                    mediaPath: colStr(stmt, 3), openDate: colStr(stmt, 4),
                    isPrivate: sqlite3_column_int(stmt, 5) == 1,
                    isOpened: sqlite3_column_int(stmt, 6) == 1,
                    openedAt: sqlite3_column_type(stmt, 7) == SQLITE_NULL ? nil : colStr(stmt, 7),
                    createdAt: colStr(stmt, 8)
                ))
            }
        }
        sqlite3_finalize(stmt)
        timeCapsules = list
    }

    func addAnniversary(title: String, category: String, dateMmdd: String, originYear: Int?, notes: String) {
        let id = UUID().uuidString; let now = Self.nowISO()
        let sql = "INSERT INTO anniversaries (id, title, category, date_mmdd, origin_year, notes, sync_version, device_id, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, title, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, category, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 4, dateMmdd, -1, SQLITE_TRANSIENT)
            if let yr = originYear { sqlite3_bind_int(stmt, 5, Int32(yr)) } else { sqlite3_bind_null(stmt, 5) }
            sqlite3_bind_text(stmt, 6, notes, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 7, Int32(nextSyncVersion()))
            sqlite3_bind_text(stmt, 8, deviceId, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 9, now, -1, SQLITE_TRANSIENT)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
        loadAnniversaries()
    }

    func loadAnniversaries() {
        var list: [AnniversaryItem] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id, title, category, date_mmdd, origin_year, notes FROM anniversaries WHERE deleted_at IS NULL ORDER BY date_mmdd ASC", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                list.append(AnniversaryItem(
                    id: colStr(stmt, 0), title: colStr(stmt, 1), category: colStr(stmt, 2),
                    dateMmdd: colStr(stmt, 3),
                    originYear: sqlite3_column_type(stmt, 4) == SQLITE_NULL ? nil : Int(sqlite3_column_int(stmt, 4)),
                    notes: colStr(stmt, 5)
                ))
            }
        }
        sqlite3_finalize(stmt)
        anniversaries = list
    }

    func addExhibition(title: String, subtitle: String, theme: String, coverPath: String, itemIds: [String]) {
        let id = UUID().uuidString; let now = Self.nowISO()
        let idsJson = (try? String(data: JSONEncoder().encode(itemIds), encoding: .utf8)) ?? "[]"
        let sql = "INSERT INTO digital_exhibitions (id, title, subtitle, theme, cover_media_path, item_ids_json, sort_order, created_at) VALUES (?, ?, ?, ?, ?, ?, 0, ?)"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, title, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, subtitle, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 4, theme, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 5, coverPath, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 6, idsJson, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 7, now, -1, SQLITE_TRANSIENT)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
        loadExhibitions()
    }

    func loadExhibitions() {
        var list: [DigitalExhibition] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id, title, subtitle, theme, cover_media_path, item_ids_json, created_at FROM digital_exhibitions WHERE deleted_at IS NULL ORDER BY created_at DESC", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                list.append(DigitalExhibition(
                    id: colStr(stmt, 0), title: colStr(stmt, 1), subtitle: colStr(stmt, 2),
                    theme: colStr(stmt, 3), coverMediaPath: colStr(stmt, 4),
                    itemIdsJson: colStr(stmt, 5), createdAt: colStr(stmt, 6)
                ))
            }
        }
        sqlite3_finalize(stmt)
        exhibitions = list
    }

    func saveTodayCover(mediaPath: String, customTitle: String, hidePrivate: Bool = true) {
        let today = String(Self.nowISO().prefix(10)); let now = Self.nowISO()
        let sql = "INSERT INTO daily_covers (date_ymd, media_path, custom_title, hide_private, created_at) VALUES (?, ?, ?, ?, ?) ON CONFLICT(date_ymd) DO UPDATE SET media_path = excluded.media_path, custom_title = excluded.custom_title, hide_private = excluded.hide_private"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, today, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, mediaPath, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, customTitle, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 4, hidePrivate ? 1 : 0)
            sqlite3_bind_text(stmt, 5, now, -1, SQLITE_TRANSIENT)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
        loadTodayCover()
    }

    func loadTodayCover() {
        let today = String(Self.nowISO().prefix(10))
        var stmt: OpaquePointer?
        var cover: DailyCoverConfig? = nil
        if sqlite3_prepare_v2(db, "SELECT date_ymd, media_path, custom_title, hide_private FROM daily_covers WHERE date_ymd = ?", -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, today, -1, SQLITE_TRANSIENT)
            if sqlite3_step(stmt) == SQLITE_ROW {
                cover = DailyCoverConfig(dateYmd: colStr(stmt, 0), mediaPath: colStr(stmt, 1), customTitle: colStr(stmt, 2), hidePrivate: sqlite3_column_int(stmt, 3) == 1)
            }
        }
        sqlite3_finalize(stmt)
        todayCover = cover
    }

    @discardableResult
    func clearTodayCover() -> String? {
        let today = String(Self.nowISO().prefix(10))
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "DELETE FROM daily_covers WHERE date_ymd = ?", -1, &stmt, nil) == SQLITE_OK else {
            return String(cString: sqlite3_errmsg(db))
        }
        sqlite3_bind_text(stmt, 1, today, -1, SQLITE_TRANSIENT)
        let rc = sqlite3_step(stmt)
        sqlite3_finalize(stmt)
        guard rc == SQLITE_DONE else {
            return String(cString: sqlite3_errmsg(db))
        }
        todayCover = nil
        loadTodayCover()
        return nil
    }

    // MARK: - Records CRUD
    @discardableResult
    func addRecord(type: RecordType, title: String, content: String, location: String, latitude: Double? = nil, longitude: Double? = nil, category: String, mood: String, isPrivate: Bool = false, passphrase: String = "", occurredAt: Date? = nil, attachmentIds: [String] = []) -> String? {
        let id = UUID().uuidString
        let now = Self.nowISO()
        let occurredISO = occurredAt.map { ISO8601DateFormatter().string(from: $0) } ?? now
        let syncVer = nextSyncVersion()
        var storedTitle = title
        var storedContent = content
        var encryptedPayload: String? = nil

        if isPrivate, !passphrase.isEmpty, let enc = try? SecurityManager.encrypt(text: "\(title)\n\(content)", password: passphrase) {
            storedTitle = "[私密记录]"
            storedContent = "[已加密]"
            encryptedPayload = enc
        }

        let checksum = Self.sha256("\(id)|\(storedTitle)|\(storedContent)|\(now)")
        let sql = """
        INSERT INTO records (id, record_type, title, content, occurred_at, location_name, latitude, longitude, tags_json, category, mood, is_favorite, is_private, encrypted_payload, version, sync_version, device_id, checksum, created_at, updated_at)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, '[]', ?, ?, 0, ?, ?, 1, ?, ?, ?, ?, ?)
        """
        execSQL("BEGIN IMMEDIATE TRANSACTION;")
        var stmt: OpaquePointer?
        var inserted = false
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, type.rawValue, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, storedTitle, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 4, storedContent, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 5, occurredISO, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 6, location, -1, SQLITE_TRANSIENT)
            if let lat = latitude { sqlite3_bind_double(stmt, 7, lat) } else { sqlite3_bind_null(stmt, 7) }
            if let lon = longitude { sqlite3_bind_double(stmt, 8, lon) } else { sqlite3_bind_null(stmt, 8) }
            sqlite3_bind_text(stmt, 9, category, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 10, mood, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 11, isPrivate ? 1 : 0)
            if let ep = encryptedPayload { sqlite3_bind_text(stmt, 12, ep, -1, SQLITE_TRANSIENT) } else { sqlite3_bind_null(stmt, 12) }
            sqlite3_bind_int(stmt, 13, Int32(syncVer))
            sqlite3_bind_text(stmt, 14, deviceId, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 15, checksum, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 16, now, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 17, now, -1, SQLITE_TRANSIENT)
            inserted = (sqlite3_step(stmt) == SQLITE_DONE && sqlite3_changes(db) > 0)
        }
        sqlite3_finalize(stmt)
        guard inserted else {
            execSQL("ROLLBACK;")
            return nil
        }

        for aid in attachmentIds {
            var bindStmt: OpaquePointer?
            if sqlite3_prepare_v2(db, "UPDATE media_assets SET record_id = ? WHERE id = ?", -1, &bindStmt, nil) == SQLITE_OK {
                sqlite3_bind_text(bindStmt, 1, id, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(bindStmt, 2, aid, -1, SQLITE_TRANSIENT)
                sqlite3_step(bindStmt)
            }
            sqlite3_finalize(bindStmt)
        }
        execSQL("COMMIT;")
        reloadAll()
        return id
    }

    func toggleFavorite(id: String, current: Bool) {
        let now = Self.nowISO()
        let sql = "UPDATE records SET is_favorite = ?, updated_at = ?, sync_version = ? WHERE id = ?"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int(stmt, 1, current ? 0 : 1)
            sqlite3_bind_text(stmt, 2, now, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 3, Int32(nextSyncVersion()))
            sqlite3_bind_text(stmt, 4, id, -1, SQLITE_TRANSIENT)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
        loadRecords()
    }

    @discardableResult
    func softDeleteRecord(id: String) -> String? {
        let now = Self.nowISO()
        let syncVer = Int32(nextSyncVersion())
        execSQL("BEGIN IMMEDIATE TRANSACTION;")

        let sql = "UPDATE records SET deleted_at = ?, updated_at = ?, sync_version = ? WHERE id = ? AND deleted_at IS NULL"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            let err = String(cString: sqlite3_errmsg(db))
            execSQL("ROLLBACK;")
            return err
        }
        sqlite3_bind_text(stmt, 1, now, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 2, now, -1, SQLITE_TRANSIENT)
        sqlite3_bind_int(stmt, 3, syncVer)
        sqlite3_bind_text(stmt, 4, id, -1, SQLITE_TRANSIENT)
        let rc = sqlite3_step(stmt)
        let affected = sqlite3_changes(db)
        sqlite3_finalize(stmt)
        guard rc == SQLITE_DONE, affected > 0 else {
            let err = rc != SQLITE_DONE ? String(cString: sqlite3_errmsg(db)) : "记录不存在或已在回收站中"
            execSQL("ROLLBACK;")
            return err
        }

        // Cascade soft-delete to all bound media attachments
        var mStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "UPDATE media_assets SET deleted_at = ? WHERE record_id = ? AND deleted_at IS NULL", -1, &mStmt, nil) == SQLITE_OK {
            sqlite3_bind_text(mStmt, 1, now, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(mStmt, 2, id, -1, SQLITE_TRANSIENT)
            if sqlite3_step(mStmt) != SQLITE_DONE {
                let err = String(cString: sqlite3_errmsg(db))
                sqlite3_finalize(mStmt)
                execSQL("ROLLBACK;")
                return err
            }
        }
        sqlite3_finalize(mStmt)
        execSQL("COMMIT;")
        reloadAll()
        return nil
    }

    @discardableResult
    func restoreRecord(id: String) -> String? {
        let now = Self.nowISO()
        let syncVer = Int32(nextSyncVersion())
        execSQL("BEGIN IMMEDIATE TRANSACTION;")

        let sql = "UPDATE records SET deleted_at = NULL, updated_at = ?, sync_version = ? WHERE id = ?"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            let err = String(cString: sqlite3_errmsg(db))
            execSQL("ROLLBACK;")
            return err
        }
        sqlite3_bind_text(stmt, 1, now, -1, SQLITE_TRANSIENT)
        sqlite3_bind_int(stmt, 2, syncVer)
        sqlite3_bind_text(stmt, 3, id, -1, SQLITE_TRANSIENT)
        let rc = sqlite3_step(stmt)
        let affected = sqlite3_changes(db)
        sqlite3_finalize(stmt)
        guard rc == SQLITE_DONE, affected > 0 else {
            let err = rc != SQLITE_DONE ? String(cString: sqlite3_errmsg(db)) : "记录不存在"
            execSQL("ROLLBACK;")
            return err
        }

        // Restore all bound media attachments with the record
        var mStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "UPDATE media_assets SET deleted_at = NULL WHERE record_id = ?", -1, &mStmt, nil) == SQLITE_OK {
            sqlite3_bind_text(mStmt, 1, id, -1, SQLITE_TRANSIENT)
            if sqlite3_step(mStmt) != SQLITE_DONE {
                let err = String(cString: sqlite3_errmsg(db))
                sqlite3_finalize(mStmt)
                execSQL("ROLLBACK;")
                return err
            }
        }
        sqlite3_finalize(mStmt)
        execSQL("COMMIT;")
        reloadAll()
        return nil
    }

    func updateRecord(id: String, title: String, content: String, location: String, category: String, mood: String, occurredAt: Date? = nil, attachmentIds: [String]? = nil) {
        let now = Self.nowISO()
        let checksum = Self.sha256("\(id)|\(title)|\(content)|\(now)")
        let occurredISO = occurredAt.map { ISO8601DateFormatter().string(from: $0) }
        let sql = occurredISO != nil
            ? "UPDATE records SET title = ?, content = ?, location_name = ?, category = ?, mood = ?, occurred_at = ?, version = version + 1, sync_version = ?, checksum = ?, updated_at = ? WHERE id = ?"
            : "UPDATE records SET title = ?, content = ?, location_name = ?, category = ?, mood = ?, version = version + 1, sync_version = ?, checksum = ?, updated_at = ? WHERE id = ?"
        execSQL("BEGIN IMMEDIATE TRANSACTION;")
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, title, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, content, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, location, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 4, category, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 5, mood, -1, SQLITE_TRANSIENT)
            if let occ = occurredISO {
                sqlite3_bind_text(stmt, 6, occ, -1, SQLITE_TRANSIENT)
                sqlite3_bind_int(stmt, 7, Int32(nextSyncVersion()))
                sqlite3_bind_text(stmt, 8, checksum, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 9, now, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 10, id, -1, SQLITE_TRANSIENT)
            } else {
                sqlite3_bind_int(stmt, 6, Int32(nextSyncVersion()))
                sqlite3_bind_text(stmt, 7, checksum, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 8, now, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 9, id, -1, SQLITE_TRANSIENT)
            }
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
        if let attachmentIds {
            for aid in attachmentIds {
                var bindStmt: OpaquePointer?
                if sqlite3_prepare_v2(db, "UPDATE media_assets SET record_id = ? WHERE id = ?", -1, &bindStmt, nil) == SQLITE_OK {
                    sqlite3_bind_text(bindStmt, 1, id, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(bindStmt, 2, aid, -1, SQLITE_TRANSIENT)
                    sqlite3_step(bindStmt)
                }
                sqlite3_finalize(bindStmt)
            }
        }
        execSQL("COMMIT;")
        reloadAll()
    }

    func applyPulledRecord(_ payload: [String: Any]) {
        guard let id = payload["id"] as? String else { return }
        let recordType = payload["record_type"] as? String ?? "text"
        let title = payload["title"] as? String ?? ""
        let content = payload["content"] as? String ?? ""
        let occurredAt = payload["occurred_at"] as? String ?? Self.nowISO()
        let location = payload["location_name"] as? String ?? ""
        let tagsJson = payload["tags_json"] as? String ?? "[]"
        let category = payload["category"] as? String ?? "日常"
        let mood = payload["mood"] as? String ?? ""
        let isFav = (payload["is_favorite"] as? Int ?? 0)
        let isPriv = (payload["is_private"] as? Int ?? 0)
        let version = (payload["version"] as? Int ?? 1)
        let syncVer = (payload["sync_version"] as? Int ?? nextSyncVersion())
        let devId = payload["device_id"] as? String ?? "windows"
        let checksum = payload["checksum"] as? String ?? Self.sha256("\(id)|\(title)|\(content)")
        let createdAt = payload["created_at"] as? String ?? occurredAt
        let updatedAt = payload["updated_at"] as? String ?? occurredAt
        let deletedAt = payload["deleted_at"] as? String

        let sql = """
        INSERT INTO records (id, record_type, title, content, occurred_at, location_name, tags_json, category, mood, is_favorite, is_private, version, sync_version, device_id, checksum, created_at, updated_at, deleted_at)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
          title = excluded.title, content = excluded.content, location_name = excluded.location_name,
          category = excluded.category, mood = excluded.mood, is_favorite = excluded.is_favorite,
          version = excluded.version, sync_version = excluded.sync_version, checksum = excluded.checksum,
          updated_at = excluded.updated_at, deleted_at = excluded.deleted_at
        """
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, recordType, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, title, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 4, content, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 5, occurredAt, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 6, location, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 7, tagsJson, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 8, category, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 9, mood, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 10, Int32(isFav))
            sqlite3_bind_int(stmt, 11, Int32(isPriv))
            sqlite3_bind_int(stmt, 12, Int32(version))
            sqlite3_bind_int(stmt, 13, Int32(syncVer))
            sqlite3_bind_text(stmt, 14, devId, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 15, checksum, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 16, createdAt, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 17, updatedAt, -1, SQLITE_TRANSIENT)
            if let del = deletedAt { sqlite3_bind_text(stmt, 18, del, -1, SQLITE_TRANSIENT) } else { sqlite3_bind_null(stmt, 18) }
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func loadRecords() {
        records = queryRecords(deleted: false)
        deletedRecords = queryRecords(deleted: true)
    }

    private func queryRecords(deleted: Bool) -> [LifeRecord] {
        var list: [LifeRecord] = []
        let sql = "SELECT id, record_type, title, content, occurred_at, location_name, latitude, longitude, tags_json, category, mood, is_favorite, is_private, encrypted_payload, version, sync_version, device_id, checksum, created_at, updated_at, deleted_at FROM records WHERE \(deleted ? "deleted_at IS NOT NULL" : "deleted_at IS NULL") ORDER BY occurred_at DESC LIMIT 200"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                list.append(LifeRecord(
                    id: colStr(stmt, 0), recordType: colStr(stmt, 1), title: colStr(stmt, 2), content: colStr(stmt, 3),
                    occurredAt: colStr(stmt, 4), locationName: colStr(stmt, 5),
                    latitude: sqlite3_column_type(stmt, 6) == SQLITE_NULL ? nil : sqlite3_column_double(stmt, 6),
                    longitude: sqlite3_column_type(stmt, 7) == SQLITE_NULL ? nil : sqlite3_column_double(stmt, 7),
                    tagsJson: colStr(stmt, 8),
                    category: colStr(stmt, 9), mood: colStr(stmt, 10), isFavorite: sqlite3_column_int(stmt, 11) == 1,
                    isPrivate: sqlite3_column_int(stmt, 12) == 1,
                    encryptedPayload: sqlite3_column_type(stmt, 13) == SQLITE_NULL ? nil : colStr(stmt, 13),
                    version: Int(sqlite3_column_int(stmt, 14)), syncVersion: Int(sqlite3_column_int(stmt, 15)),
                    deviceId: colStr(stmt, 16), checksum: colStr(stmt, 17),
                    createdAt: colStr(stmt, 18), updatedAt: colStr(stmt, 19),
                    deletedAt: sqlite3_column_type(stmt, 20) == SQLITE_NULL ? nil : colStr(stmt, 20)
                ))
            }
        }
        sqlite3_finalize(stmt)
        return list
    }

    // MARK: - Phase 2 Centers
    func addHealthMetric(type: String, value: Double, unit: String, source: String = "manual", notes: String = "") {
        let id = UUID().uuidString
        let now = Self.nowISO()
        let sql = "INSERT INTO health_metrics (id, metric_type, value_num, unit, recorded_at, source, notes, sync_version, device_id, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, type, -1, SQLITE_TRANSIENT)
            sqlite3_bind_double(stmt, 3, value)
            sqlite3_bind_text(stmt, 4, unit, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 5, now, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 6, source, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 7, notes, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 8, Int32(nextSyncVersion()))
            sqlite3_bind_text(stmt, 9, deviceId, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 10, now, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 11, now, -1, SQLITE_TRANSIENT)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
        loadHealth()
    }

    func loadHealth() {
        var list: [HealthMetric] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id, metric_type, value_num, unit, recorded_at, source, notes FROM health_metrics WHERE deleted_at IS NULL ORDER BY recorded_at DESC LIMIT 100", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                list.append(HealthMetric(id: colStr(stmt, 0), metricType: colStr(stmt, 1), valueNum: sqlite3_column_double(stmt, 2), unit: colStr(stmt, 3), recordedAt: colStr(stmt, 4), source: colStr(stmt, 5), notes: colStr(stmt, 6)))
            }
        }
        sqlite3_finalize(stmt)
        healthMetrics = list
    }

    func addPerson(name: String, relationship: String, isFamily: Bool, birthday: String, phone: String) {
        let id = UUID().uuidString
        let now = Self.nowISO()
        let sql = "INSERT INTO people (id, name, relationship, is_family, birthday, phone, sync_version, device_id, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, name, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, relationship, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 4, isFamily ? 1 : 0)
            sqlite3_bind_text(stmt, 5, birthday, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 6, phone, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 7, Int32(nextSyncVersion()))
            sqlite3_bind_text(stmt, 8, deviceId, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 9, now, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 10, now, -1, SQLITE_TRANSIENT)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
        loadPeople()
    }

    func loadPeople() {
        var list: [PersonProfile] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id, name, relationship, is_family, birthday, phone, notes FROM people WHERE deleted_at IS NULL ORDER BY is_family DESC, name ASC", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                list.append(PersonProfile(id: colStr(stmt, 0), name: colStr(stmt, 1), relationship: colStr(stmt, 2), isFamily: sqlite3_column_int(stmt, 3) == 1, birthday: colStr(stmt, 4), phone: colStr(stmt, 5), notes: colStr(stmt, 6)))
            }
        }
        sqlite3_finalize(stmt)
        people = list
    }

    func addFinanceAccount(name: String, type: String, balance: Double) {
        let id = UUID().uuidString
        let now = Self.nowISO()
        let sql = "INSERT INTO finance_accounts (id, name, account_type, balance, sync_version, device_id, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, name, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, type, -1, SQLITE_TRANSIENT)
            sqlite3_bind_double(stmt, 4, balance)
            sqlite3_bind_int(stmt, 5, Int32(nextSyncVersion()))
            sqlite3_bind_text(stmt, 6, deviceId, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 7, now, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 8, now, -1, SQLITE_TRANSIENT)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
        loadFinance()
    }

    func addTransaction(accountId: String, txType: String, amount: Double, category: String) {
        let id = UUID().uuidString
        let now = Self.nowISO()
        let sql = "INSERT INTO finance_transactions (id, account_id, tx_type, amount, category, occurred_at, sync_version, device_id, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, accountId, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, txType, -1, SQLITE_TRANSIENT)
            sqlite3_bind_double(stmt, 4, amount)
            sqlite3_bind_text(stmt, 5, category, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 6, now, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 7, Int32(nextSyncVersion()))
            sqlite3_bind_text(stmt, 8, deviceId, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 9, now, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 10, now, -1, SQLITE_TRANSIENT)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
        let delta = txType == "income" ? amount : -amount
        execSQL("UPDATE finance_accounts SET balance = balance + \(delta) WHERE id = '\(accountId)'")
        loadFinance()
    }

    func loadFinance() {
        var accs: [FinanceAccount] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id, name, account_type, balance FROM finance_accounts WHERE deleted_at IS NULL", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                accs.append(FinanceAccount(id: colStr(stmt, 0), name: colStr(stmt, 1), accountType: colStr(stmt, 2), balance: sqlite3_column_double(stmt, 3)))
            }
        }
        sqlite3_finalize(stmt)
        financeAccounts = accs

        var txs: [FinanceTransaction] = []
        if sqlite3_prepare_v2(db, "SELECT id, account_id, tx_type, amount, category, occurred_at FROM finance_transactions WHERE deleted_at IS NULL ORDER BY occurred_at DESC LIMIT 100", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                txs.append(FinanceTransaction(id: colStr(stmt, 0), accountId: colStr(stmt, 1), txType: colStr(stmt, 2), amount: sqlite3_column_double(stmt, 3), category: colStr(stmt, 4), occurredAt: colStr(stmt, 5)))
            }
        }
        sqlite3_finalize(stmt)
        financeTransactions = txs
    }

    func loadAssets() {
        var list: [AssetItem] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id, name, category, purchase_price, warranty_until, location_name FROM assets WHERE deleted_at IS NULL ORDER BY created_at DESC", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                list.append(AssetItem(id: colStr(stmt, 0), name: colStr(stmt, 1), category: colStr(stmt, 2), purchasePrice: sqlite3_column_double(stmt, 3), warrantyUntil: colStr(stmt, 4), locationName: colStr(stmt, 5)))
            }
        }
        sqlite3_finalize(stmt)
        assets = list
    }

    func addAsset(name: String, category: String, price: Double, location: String) {
        let id = UUID().uuidString
        let now = Self.nowISO()
        let sql = "INSERT INTO assets (id, name, category, purchase_price, location_name, sync_version, device_id, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, name, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, category, -1, SQLITE_TRANSIENT)
            sqlite3_bind_double(stmt, 4, price)
            sqlite3_bind_text(stmt, 5, location, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 6, Int32(nextSyncVersion()))
            sqlite3_bind_text(stmt, 7, deviceId, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 8, now, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 9, now, -1, SQLITE_TRANSIENT)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
        loadAssets()
    }

    func loadTrips() {
        var list: [TripItem] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id, title, destination, start_date, total_cost, diary FROM trips WHERE deleted_at IS NULL ORDER BY start_date DESC", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                list.append(TripItem(id: colStr(stmt, 0), title: colStr(stmt, 1), destination: colStr(stmt, 2), startDate: colStr(stmt, 3), totalCost: sqlite3_column_double(stmt, 4), diary: colStr(stmt, 5)))
            }
        }
        sqlite3_finalize(stmt)
        trips = list
    }

    func addTrip(title: String, destination: String, cost: Double, diary: String) {
        let id = UUID().uuidString
        let now = Self.nowISO()
        let sql = "INSERT INTO trips (id, title, destination, start_date, total_cost, diary, sync_version, device_id, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, title, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, destination, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 4, String(now.prefix(10)), -1, SQLITE_TRANSIENT)
            sqlite3_bind_double(stmt, 5, cost)
            sqlite3_bind_text(stmt, 6, diary, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 7, Int32(nextSyncVersion()))
            sqlite3_bind_text(stmt, 8, deviceId, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 9, now, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 10, now, -1, SQLITE_TRANSIENT)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
        loadTrips()
    }

    func loadDocuments() {
        var list: [DocumentItem] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id, title, doc_category, expires_at, ocr_text FROM documents WHERE deleted_at IS NULL ORDER BY created_at DESC", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                list.append(DocumentItem(id: colStr(stmt, 0), title: colStr(stmt, 1), docCategory: colStr(stmt, 2), expiresAt: colStr(stmt, 3), ocrText: colStr(stmt, 4)))
            }
        }
        sqlite3_finalize(stmt)
        documents = list
    }

    func addDocument(title: String, category: String, expiresAt: String, ocrText: String) {
        let id = UUID().uuidString
        let now = Self.nowISO()
        let sql = "INSERT INTO documents (id, title, doc_category, expires_at, ocr_text, sync_version, device_id, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, title, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, category, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 4, expiresAt, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 5, ocrText, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 6, Int32(nextSyncVersion()))
            sqlite3_bind_text(stmt, 7, deviceId, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 8, now, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 9, now, -1, SQLITE_TRANSIENT)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
        loadDocuments()
    }

    // MARK: - Phase 5 Butler
    func loadButler() {
        var g: [GoalItem] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id, title, horizon, progress_pct, status FROM goals WHERE deleted_at IS NULL ORDER BY created_at DESC", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                g.append(GoalItem(id: colStr(stmt, 0), title: colStr(stmt, 1), horizon: colStr(stmt, 2), progressPct: sqlite3_column_double(stmt, 3), status: colStr(stmt, 4)))
            }
        }
        sqlite3_finalize(stmt)
        goals = g

        var h: [HabitItem] = []
        if sqlite3_prepare_v2(db, "SELECT id, title, current_streak, best_streak FROM habits WHERE deleted_at IS NULL ORDER BY created_at DESC", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                h.append(HabitItem(id: colStr(stmt, 0), title: colStr(stmt, 1), currentStreak: Int(sqlite3_column_int(stmt, 2)), bestStreak: Int(sqlite3_column_int(stmt, 3))))
            }
        }
        sqlite3_finalize(stmt)
        habits = h

        var t: [TaskItem] = []
        if sqlite3_prepare_v2(db, "SELECT id, title, priority, status FROM tasks WHERE deleted_at IS NULL ORDER BY status ASC, created_at DESC", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                t.append(TaskItem(id: colStr(stmt, 0), title: colStr(stmt, 1), priority: colStr(stmt, 2), status: colStr(stmt, 3)))
            }
        }
        sqlite3_finalize(stmt)
        tasks = t
    }

    func addGoal(title: String) {
        let id = UUID().uuidString; let now = Self.nowISO()
        execSQL("INSERT INTO goals (id, title, horizon, progress_pct, status, sync_version, device_id, created_at, updated_at) VALUES ('\(id)', '\(esc(title))', 'monthly', 0, 'active', \(nextSyncVersion()), '\(deviceId)', '\(now)', '\(now)')")
        loadButler()
    }

    func addHabit(title: String) {
        let id = UUID().uuidString; let now = Self.nowISO()
        execSQL("INSERT INTO habits (id, title, current_streak, best_streak, sync_version, device_id, created_at, updated_at) VALUES ('\(id)', '\(esc(title))', 0, 0, \(nextSyncVersion()), '\(deviceId)', '\(now)', '\(now)')")
        loadButler()
    }

    func checkinHabit(id: String) {
        execSQL("UPDATE habits SET current_streak = current_streak + 1, best_streak = MAX(best_streak, current_streak + 1), updated_at = '\(Self.nowISO())' WHERE id = '\(id)'")
        loadButler()
    }

    func addTask(title: String) {
        let id = UUID().uuidString; let now = Self.nowISO()
        execSQL("INSERT INTO tasks (id, title, priority, status, sync_version, device_id, created_at, updated_at) VALUES ('\(id)', '\(esc(title))', 'medium', 'todo', \(nextSyncVersion()), '\(deviceId)', '\(now)', '\(now)')")
        loadButler()
    }

    func toggleTask(id: String, currentStatus: String) {
        let next = currentStatus == "done" ? "todo" : "done"
        execSQL("UPDATE tasks SET status = '\(next)', updated_at = '\(Self.nowISO())' WHERE id = '\(id)'")
        loadButler()
    }

    // MARK: - AI QA & Annotations
    func saveQASession(question: String, answer: String, modelName: String) {
        let id = UUID().uuidString; let now = Self.nowISO()
        let sql = "INSERT INTO ai_qa_sessions (id, question, answer, model_name, created_at) VALUES (?, ?, ?, ?, ?)"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, question, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, answer, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 4, modelName, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 5, now, -1, SQLITE_TRANSIENT)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
        loadQA()
    }

    func loadQA() {
        var list: [QASession] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id, question, answer, model_name, created_at FROM ai_qa_sessions ORDER BY created_at DESC LIMIT 30", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                list.append(QASession(id: colStr(stmt, 0), question: colStr(stmt, 1), answer: colStr(stmt, 2), modelName: colStr(stmt, 3), createdAt: colStr(stmt, 4)))
            }
        }
        sqlite3_finalize(stmt)
        qaSessions = list
    }

    func exportEncryptedBackup(password: String) throws -> String {
        let data = try JSONEncoder().encode(records)
        let jsonStr = String(data: data, encoding: .utf8) ?? "[]"
        return try SecurityManager.encrypt(text: jsonStr, password: password)
    }

    // MARK: - People Relationship Updates & Generic Recycle Bin (All Pavilions + AI)
    func updatePerson(id: String, name: String, relationship: String, isFamily: Bool, birthday: String, phone: String, notes: String) {
        let now = Self.nowISO()
        let sql = "UPDATE people SET name = ?, relationship = ?, is_family = ?, birthday = ?, phone = ?, notes = ?, sync_version = ?, updated_at = ? WHERE id = ?"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, name, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, relationship, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 3, isFamily ? 1 : 0)
            sqlite3_bind_text(stmt, 4, birthday, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 5, phone, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 6, notes, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 7, Int32(nextSyncVersion()))
            sqlite3_bind_text(stmt, 8, now, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 9, id, -1, SQLITE_TRANSIENT)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
        loadPeople()
    }

    /// 仅解除家庭/亲友关系标签，保留双方人物档案与生活记录
    @discardableResult
    func clearPersonRelationship(id: String) -> String? {
        let now = Self.nowISO()
        let sql = "UPDATE people SET relationship = '', is_family = 0, sync_version = ?, updated_at = ? WHERE id = ?"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return String(cString: sqlite3_errmsg(db))
        }
        sqlite3_bind_int(stmt, 1, Int32(nextSyncVersion()))
        sqlite3_bind_text(stmt, 2, now, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 3, id, -1, SQLITE_TRANSIENT)
        let rc = sqlite3_step(stmt)
        sqlite3_finalize(stmt)
        guard rc == SQLITE_DONE else {
            return String(cString: sqlite3_errmsg(db))
        }
        loadPeople()
        return nil
    }

    @discardableResult
    func softDeleteEntity(kind: ArchiveEntityKind, id: String) -> String? {
        let now = Self.nowISO()
        let sql: String = kind.hasSyncVersion
            ? "UPDATE \(kind.tableName) SET deleted_at = ?, updated_at = ?, sync_version = ? WHERE id = ? AND deleted_at IS NULL"
            : "UPDATE \(kind.tableName) SET deleted_at = ? WHERE id = ? AND deleted_at IS NULL"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return String(cString: sqlite3_errmsg(db))
        }
        if kind.hasSyncVersion {
            sqlite3_bind_text(stmt, 1, now, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, now, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 3, Int32(nextSyncVersion()))
            sqlite3_bind_text(stmt, 4, id, -1, SQLITE_TRANSIENT)
        } else {
            sqlite3_bind_text(stmt, 1, now, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, id, -1, SQLITE_TRANSIENT)
        }
        let rc = sqlite3_step(stmt)
        let affected = sqlite3_changes(db)
        sqlite3_finalize(stmt)
        guard rc == SQLITE_DONE, affected > 0 else {
            return rc != SQLITE_DONE ? String(cString: sqlite3_errmsg(db)) : "条目不存在或已在回收站中"
        }
        reloadAll()
        return nil
    }

    @discardableResult
    func restoreEntity(kind: ArchiveEntityKind, id: String) -> String? {
        let now = Self.nowISO()
        let sql: String = kind.hasSyncVersion
            ? "UPDATE \(kind.tableName) SET deleted_at = NULL, updated_at = ?, sync_version = ? WHERE id = ?"
            : "UPDATE \(kind.tableName) SET deleted_at = NULL WHERE id = ?"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return String(cString: sqlite3_errmsg(db))
        }
        if kind.hasSyncVersion {
            sqlite3_bind_text(stmt, 1, now, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 2, Int32(nextSyncVersion()))
            sqlite3_bind_text(stmt, 3, id, -1, SQLITE_TRANSIENT)
        } else {
            sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
        }
        let rc = sqlite3_step(stmt)
        sqlite3_finalize(stmt)
        guard rc == SQLITE_DONE else {
            return String(cString: sqlite3_errmsg(db))
        }
        reloadAll()
        return nil
    }

    @discardableResult
    func permanentDeleteEntity(kind: ArchiveEntityKind, id: String) -> String? {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "DELETE FROM \(kind.tableName) WHERE id = ?", -1, &stmt, nil) == SQLITE_OK else {
            return String(cString: sqlite3_errmsg(db))
        }
        sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
        let rc = sqlite3_step(stmt)
        sqlite3_finalize(stmt)
        guard rc == SQLITE_DONE else {
            return String(cString: sqlite3_errmsg(db))
        }
        reloadAll()
        return nil
    }

    func deleteQASession(id: String) {
        execSQL("DELETE FROM ai_qa_sessions WHERE id = '\(esc(id))'")
        loadQA()
    }

    func loadDeletedArchiveItems() {
        var items: [DeletedArchiveItem] = []
        let queries: [(ArchiveEntityKind, String)] = [
            (.healthMetric, "SELECT id, metric_type || ' ' || printf('%.1f', value_num) || ' ' || unit, substr(recorded_at, 1, 10), deleted_at FROM health_metrics WHERE deleted_at IS NOT NULL"),
            (.person, "SELECT id, name, relationship, deleted_at FROM people WHERE deleted_at IS NOT NULL"),
            (.financeAccount, "SELECT id, name, printf('¥%.2f', balance), deleted_at FROM finance_accounts WHERE deleted_at IS NOT NULL"),
            (.financeTransaction, "SELECT id, category || ' ¥' || printf('%.2f', amount), substr(occurred_at, 1, 10), deleted_at FROM finance_transactions WHERE deleted_at IS NOT NULL"),
            (.asset, "SELECT id, name, location_name, deleted_at FROM assets WHERE deleted_at IS NOT NULL"),
            (.trip, "SELECT id, title, destination, deleted_at FROM trips WHERE deleted_at IS NOT NULL"),
            (.document, "SELECT id, title, doc_category, deleted_at FROM documents WHERE deleted_at IS NOT NULL"),
            (.goal, "SELECT id, title, horizon, deleted_at FROM goals WHERE deleted_at IS NOT NULL"),
            (.habit, "SELECT id, title, '连续 ' || current_streak || ' 天', deleted_at FROM habits WHERE deleted_at IS NOT NULL"),
            (.task, "SELECT id, title, status, deleted_at FROM tasks WHERE deleted_at IS NOT NULL"),
            (.anniversary, "SELECT id, title, date_mmdd, deleted_at FROM anniversaries WHERE deleted_at IS NOT NULL"),
            (.timeCapsule, "SELECT id, title, '开启日 ' || open_date, deleted_at FROM time_capsules WHERE deleted_at IS NOT NULL"),
            (.exhibition, "SELECT id, title, theme, deleted_at FROM digital_exhibitions WHERE deleted_at IS NOT NULL"),
            (.aiMemory, "SELECT id, title, memory_type, deleted_at FROM ai_memories WHERE deleted_at IS NOT NULL"),
            (.observerInsight, "SELECT id, title, substr(created_at, 1, 10), deleted_at FROM observer_insights WHERE deleted_at IS NOT NULL")
        ]
        for (kind, sql) in queries {
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                while sqlite3_step(stmt) == SQLITE_ROW {
                    items.append(DeletedArchiveItem(
                        id: colStr(stmt, 0),
                        kind: kind,
                        title: colStr(stmt, 1),
                        subtitle: colStr(stmt, 2),
                        deletedAt: colStr(stmt, 3)
                    ))
                }
            }
            sqlite3_finalize(stmt)
        }
        deletedArchiveItems = items.sorted { $0.deletedAt > $1.deletedAt }
    }

    private func colStr(_ stmt: OpaquePointer?, _ idx: Int32) -> String {
        guard let c = sqlite3_column_text(stmt, idx) else { return "" }
        return String(cString: c)
    }

    private func esc(_ s: String) -> String {
        s.replacingOccurrences(of: "'", with: "''")
    }
}

-- 咪咪 AI 人生档案 1.0 - 索引与全文检索 (FTS5)

CREATE INDEX IF NOT EXISTS idx_records_occurred_at ON records(occurred_at DESC);
CREATE INDEX IF NOT EXISTS idx_records_type ON records(record_type);
CREATE INDEX IF NOT EXISTS idx_records_category ON records(category);
CREATE INDEX IF NOT EXISTS idx_records_deleted ON records(deleted_at);
CREATE INDEX IF NOT EXISTS idx_records_sync_version ON records(sync_version);

CREATE INDEX IF NOT EXISTS idx_media_record_id ON media_assets(record_id);
CREATE INDEX IF NOT EXISTS idx_media_sha256 ON media_assets(sha256);
CREATE INDEX IF NOT EXISTS idx_media_type ON media_assets(media_type);

CREATE INDEX IF NOT EXISTS idx_ai_annotations_target ON ai_annotations(target_type, target_id);
CREATE INDEX IF NOT EXISTS idx_health_metrics_type_time ON health_metrics(metric_type, recorded_at DESC);
CREATE INDEX IF NOT EXISTS idx_finance_tx_time ON finance_transactions(occurred_at DESC);
CREATE INDEX IF NOT EXISTS idx_tasks_status_due ON tasks(status, due_at);

-- 全文检索虚拟表 (覆盖标题、正文、地点、标签、分类)
CREATE VIRTUAL TABLE IF NOT EXISTS records_fts USING fts5(
    record_id UNINDEXED,
    title,
    content,
    location_name,
    tags_json,
    category
);

-- 咪咪 AI 人生档案 1.0 - 统一 SQLite 数据库结构 (第一至第五阶段)
-- Unified SQLite Schema for iPhone (Swift) & Windows (Tauri / Node)

PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;

CREATE TABLE IF NOT EXISTS schema_migrations (
    version INTEGER PRIMARY KEY,
    name TEXT NOT NULL,
    applied_at TEXT NOT NULL
);

-- 1. 核心人生记录表 (支持 16 种以上记录类型、软删除、版本、同步)
CREATE TABLE IF NOT EXISTS records (
    id TEXT PRIMARY KEY,
    record_type TEXT NOT NULL, -- text, photo, video, voice, file, location, event, mood, inspiration, work, family, expense, exercise, diet, sleep, custom
    custom_type TEXT,
    title TEXT NOT NULL DEFAULT '',
    content TEXT NOT NULL DEFAULT '',
    occurred_at TEXT NOT NULL,
    location_name TEXT DEFAULT '',
    latitude REAL,
    longitude REAL,
    tags_json TEXT NOT NULL DEFAULT '[]',
    category TEXT NOT NULL DEFAULT '日常',
    mood TEXT DEFAULT '',
    mood_score INTEGER, -- 1-10
    people_ids_json TEXT NOT NULL DEFAULT '[]',
    event_id TEXT,
    metadata_json TEXT NOT NULL DEFAULT '{}',
    is_favorite INTEGER NOT NULL DEFAULT 0,
    is_private INTEGER NOT NULL DEFAULT 0,
    encrypted_payload TEXT, -- 私密记录加密后存储于此
    version INTEGER NOT NULL DEFAULT 1,
    sync_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    checksum TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    deleted_at TEXT
);

-- 记录历史版本表
CREATE TABLE IF NOT EXISTS record_versions (
    id TEXT PRIMARY KEY,
    record_id TEXT NOT NULL,
    version INTEGER NOT NULL,
    snapshot_json TEXT NOT NULL,
    edited_by_device TEXT NOT NULL,
    created_at TEXT NOT NULL,
    FOREIGN KEY (record_id) REFERENCES records(id) ON DELETE CASCADE
);

-- 2. 媒体记忆库表
CREATE TABLE IF NOT EXISTS media_assets (
    id TEXT PRIMARY KEY,
    record_id TEXT,
    media_type TEXT NOT NULL, -- photo, video, voice, file
    file_name TEXT NOT NULL,
    mime_type TEXT NOT NULL,
    file_size INTEGER NOT NULL DEFAULT 0,
    sha256 TEXT NOT NULL,
    local_path TEXT NOT NULL,
    thumbnail_path TEXT,
    duration_sec REAL,
    width INTEGER,
    height INTEGER,
    ocr_text TEXT DEFAULT '',
    exif_json TEXT NOT NULL DEFAULT '{}',
    keyframe_paths_json TEXT NOT NULL DEFAULT '[]',
    is_duplicate_of TEXT,
    is_favorite INTEGER NOT NULL DEFAULT 0,
    is_private INTEGER NOT NULL DEFAULT 0,
    sync_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    deleted_at TEXT,
    FOREIGN KEY (record_id) REFERENCES records(id) ON DELETE SET NULL
);

-- 3. AI 自动整理与分析结果表 (严格与用户原始记录分离保存)
CREATE TABLE IF NOT EXISTS ai_annotations (
    id TEXT PRIMARY KEY,
    target_type TEXT NOT NULL, -- record, media
    target_id TEXT NOT NULL,
    summary TEXT DEFAULT '',
    generated_title TEXT DEFAULT '',
    suggested_category TEXT DEFAULT '',
    suggested_tags_json TEXT NOT NULL DEFAULT '[]',
    suggested_people_json TEXT NOT NULL DEFAULT '[]',
    extracted_location TEXT DEFAULT '',
    extracted_time TEXT DEFAULT '',
    ocr_text TEXT DEFAULT '',
    transcript TEXT DEFAULT '',
    keyframe_analysis TEXT DEFAULT '',
    model_name TEXT NOT NULL DEFAULT '',
    confidence REAL DEFAULT 0.0,
    user_confirmed INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

-- 4. 家庭与人物关系中心
CREATE TABLE IF NOT EXISTS people (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    relationship TEXT NOT NULL DEFAULT '朋友', -- 家人, 配偶, 父母, 子女, 朋友, 同事, 其他
    is_family INTEGER NOT NULL DEFAULT 0,
    phone TEXT DEFAULT '',
    email TEXT DEFAULT '',
    birthday TEXT DEFAULT '',
    anniversary TEXT DEFAULT '',
    avatar_media_id TEXT,
    notes TEXT DEFAULT '',
    bio TEXT DEFAULT '',
    sync_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    deleted_at TEXT
);

-- 5. 健康中心
CREATE TABLE IF NOT EXISTS health_metrics (
    id TEXT PRIMARY KEY,
    metric_type TEXT NOT NULL, -- weight, body_fat, waist, blood_pressure, blood_glucose, heart_rate, sleep, exercise, diet, water, medication, supplement, checkup, lab, symptom
    value_num REAL,
    value_num2 REAL, -- 如血压舒张压
    unit TEXT DEFAULT '',
    value_text TEXT DEFAULT '',
    recorded_at TEXT NOT NULL,
    source TEXT NOT NULL DEFAULT 'manual', -- manual, healthkit, ocr
    attachment_media_id TEXT,
    notes TEXT DEFAULT '',
    sync_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    deleted_at TEXT
);

CREATE TABLE IF NOT EXISTS health_goals (
    id TEXT PRIMARY KEY,
    metric_type TEXT NOT NULL,
    target_value REAL NOT NULL,
    unit TEXT NOT NULL DEFAULT '',
    target_date TEXT DEFAULT '',
    status TEXT NOT NULL DEFAULT 'active', -- active, achieved, paused
    notes TEXT DEFAULT '',
    sync_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    deleted_at TEXT
);

-- 6. 财务中心
CREATE TABLE IF NOT EXISTS finance_accounts (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    account_type TEXT NOT NULL, -- cash, bank, card, investment, debt, loan
    balance REAL NOT NULL DEFAULT 0.0,
    currency TEXT NOT NULL DEFAULT 'CNY',
    institution TEXT DEFAULT '',
    notes TEXT DEFAULT '',
    sync_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    deleted_at TEXT
);

CREATE TABLE IF NOT EXISTS finance_transactions (
    id TEXT PRIMARY KEY,
    account_id TEXT NOT NULL,
    tx_type TEXT NOT NULL, -- income, expense, transfer, repayment, investment
    amount REAL NOT NULL,
    category TEXT NOT NULL DEFAULT '日常消费',
    merchant TEXT DEFAULT '',
    occurred_at TEXT NOT NULL,
    notes TEXT DEFAULT '',
    attachment_media_id TEXT,
    sync_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    deleted_at TEXT,
    FOREIGN KEY (account_id) REFERENCES finance_accounts(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS finance_budgets (
    id TEXT PRIMARY KEY,
    category TEXT NOT NULL,
    monthly_limit REAL NOT NULL,
    period_ym TEXT NOT NULL, -- YYYY-MM
    notes TEXT DEFAULT '',
    sync_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    deleted_at TEXT
);

-- 7. 物品与资产中心
CREATE TABLE IF NOT EXISTS assets (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    category TEXT NOT NULL DEFAULT 'home_item', -- home_item, electronics, vehicle, document, other
    purchase_date TEXT DEFAULT '',
    purchase_price REAL DEFAULT 0.0,
    warranty_until TEXT DEFAULT '',
    expiry_date TEXT DEFAULT '',
    location_name TEXT DEFAULT '',
    serial_number TEXT DEFAULT '',
    status TEXT NOT NULL DEFAULT 'in_use', -- in_use, stored, repairing, retired
    photo_media_id TEXT,
    notes TEXT DEFAULT '',
    maintenance_logs_json TEXT NOT NULL DEFAULT '[]',
    sync_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    deleted_at TEXT
);

-- 8. 旅行中心
CREATE TABLE IF NOT EXISTS trips (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    destination TEXT NOT NULL,
    start_date TEXT NOT NULL,
    end_date TEXT DEFAULT '',
    route_json TEXT NOT NULL DEFAULT '[]',
    total_cost REAL NOT NULL DEFAULT 0.0,
    companion_ids_json TEXT NOT NULL DEFAULT '[]',
    cover_media_id TEXT,
    diary TEXT DEFAULT '',
    ai_report TEXT DEFAULT '',
    sync_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    deleted_at TEXT
);

CREATE TABLE IF NOT EXISTS trip_items (
    id TEXT PRIMARY KEY,
    trip_id TEXT NOT NULL,
    item_type TEXT NOT NULL, -- spot, hotel, transport, expense, note
    title TEXT NOT NULL,
    location_name TEXT DEFAULT '',
    latitude REAL,
    longitude REAL,
    start_time TEXT DEFAULT '',
    cost REAL DEFAULT 0.0,
    notes TEXT DEFAULT '',
    media_ids_json TEXT NOT NULL DEFAULT '[]',
    sync_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    deleted_at TEXT,
    FOREIGN KEY (trip_id) REFERENCES trips(id) ON DELETE CASCADE
);

-- 9. 文件中心
CREATE TABLE IF NOT EXISTS documents (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    doc_category TEXT NOT NULL DEFAULT 'other', -- identity, contract, receipt, certificate, medical, family, work, other
    doc_number TEXT DEFAULT '',
    issued_at TEXT DEFAULT '',
    expires_at TEXT DEFAULT '',
    media_id TEXT,
    ocr_text TEXT DEFAULT '',
    related_person_id TEXT,
    notes TEXT DEFAULT '',
    sync_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    deleted_at TEXT
);

-- 10. 第三阶段：AI 模型系统、长期记忆与问答
CREATE TABLE IF NOT EXISTS ai_models (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    provider TEXT NOT NULL, -- deepseek, ollama, openai_compat, local
    base_url TEXT NOT NULL,
    api_key_encrypted TEXT DEFAULT '',
    model_id TEXT NOT NULL,
    is_default INTEGER NOT NULL DEFAULT 0,
    allow_private_data INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS ai_call_logs (
    id TEXT PRIMARY KEY,
    model_id TEXT NOT NULL,
    task_type TEXT NOT NULL,
    prompt_tokens INTEGER NOT NULL DEFAULT 0,
    completion_tokens INTEGER NOT NULL DEFAULT 0,
    estimated_cost_usd REAL NOT NULL DEFAULT 0.0,
    latency_ms INTEGER NOT NULL DEFAULT 0,
    status TEXT NOT NULL, -- success, failed
    error_message TEXT DEFAULT '',
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS ai_memories (
    id TEXT PRIMARY KEY,
    memory_type TEXT NOT NULL, -- person, place, event, habit, interest, decision, goal, lesson
    title TEXT NOT NULL,
    content TEXT NOT NULL,
    source_record_ids_json TEXT NOT NULL DEFAULT '[]',
    confidence REAL NOT NULL DEFAULT 0.8,
    user_confirmed INTEGER NOT NULL DEFAULT 0,
    user_corrected INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    deleted_at TEXT
);

CREATE TABLE IF NOT EXISTS ai_qa_sessions (
    id TEXT PRIMARY KEY,
    question TEXT NOT NULL,
    answer TEXT NOT NULL,
    cited_record_ids_json TEXT NOT NULL DEFAULT '[]',
    facts_vs_inference_json TEXT NOT NULL DEFAULT '{}',
    model_name TEXT NOT NULL DEFAULT '',
    created_at TEXT NOT NULL
);

-- 11. 第四阶段：人生记忆博物馆 & AI 纪录片
CREATE TABLE IF NOT EXISTS life_documentaries (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    period_start TEXT NOT NULL,
    period_end TEXT NOT NULL,
    theme TEXT DEFAULT '',
    script_text TEXT NOT NULL DEFAULT '',
    narration_text TEXT NOT NULL DEFAULT '',
    timeline_json TEXT NOT NULL DEFAULT '[]',
    selected_media_ids_json TEXT NOT NULL DEFAULT '[]',
    edit_plan_json TEXT NOT NULL DEFAULT '[]',
    status TEXT NOT NULL DEFAULT 'draft', -- draft, ready, exported
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    deleted_at TEXT
);

-- 12. 第五阶段：AI 人生管家 (目标、习惯、任务、决策、主动观察员、自动化)
CREATE TABLE IF NOT EXISTS goals (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    horizon TEXT NOT NULL DEFAULT 'monthly', -- long_term, yearly, monthly, daily
    parent_goal_id TEXT,
    progress_pct REAL NOT NULL DEFAULT 0.0,
    target_date TEXT DEFAULT '',
    status TEXT NOT NULL DEFAULT 'active', -- active, completed, paused
    ai_advice TEXT DEFAULT '',
    sync_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    deleted_at TEXT
);

CREATE TABLE IF NOT EXISTS habits (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    frequency TEXT NOT NULL DEFAULT 'daily',
    reminder_time TEXT DEFAULT '',
    current_streak INTEGER NOT NULL DEFAULT 0,
    best_streak INTEGER NOT NULL DEFAULT 0,
    active INTEGER NOT NULL DEFAULT 1,
    ai_advice TEXT DEFAULT '',
    sync_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    deleted_at TEXT
);

CREATE TABLE IF NOT EXISTS habit_logs (
    id TEXT PRIMARY KEY,
    habit_id TEXT NOT NULL,
    logged_date TEXT NOT NULL, -- YYYY-MM-DD
    completed INTEGER NOT NULL DEFAULT 1,
    notes TEXT DEFAULT '',
    sync_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    FOREIGN KEY (habit_id) REFERENCES habits(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS tasks (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    project_name TEXT DEFAULT '日常',
    priority TEXT NOT NULL DEFAULT 'medium', -- low, medium, high, urgent
    due_at TEXT DEFAULT '',
    is_recurring INTEGER NOT NULL DEFAULT 0,
    recurrence_rule TEXT DEFAULT '',
    status TEXT NOT NULL DEFAULT 'todo', -- todo, in_progress, done
    completed_at TEXT,
    notes TEXT DEFAULT '',
    sync_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    deleted_at TEXT
);

CREATE TABLE IF NOT EXISTS decisions (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    problem_description TEXT NOT NULL,
    background TEXT DEFAULT '',
    similar_record_ids_json TEXT NOT NULL DEFAULT '[]',
    options_json TEXT NOT NULL DEFAULT '[]',
    pros_cons_json TEXT NOT NULL DEFAULT '{}',
    risk_analysis TEXT DEFAULT '',
    cost_analysis TEXT DEFAULT '',
    chosen_option TEXT DEFAULT '',
    outcome_review TEXT DEFAULT '',
    status TEXT NOT NULL DEFAULT 'analyzing', -- analyzing, decided, reviewed
    sync_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    deleted_at TEXT
);

CREATE TABLE IF NOT EXISTS observer_insights (
    id TEXT PRIMARY KEY,
    insight_type TEXT NOT NULL, -- habit_change, goal_stalled, spending_anomaly, exercise_change, sleep_trend, anniversary, backup_reminder, duplicate_files
    title TEXT NOT NULL,
    evidence_summary TEXT NOT NULL,
    cited_record_ids_json TEXT NOT NULL DEFAULT '[]',
    is_inference INTEGER NOT NULL DEFAULT 1,
    status TEXT NOT NULL DEFAULT 'new', -- new, acknowledged, dismissed
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS automation_jobs (
    id TEXT PRIMARY KEY,
    job_key TEXT UNIQUE NOT NULL,
    name TEXT NOT NULL,
    schedule_cron TEXT NOT NULL,
    enabled INTEGER NOT NULL DEFAULT 1,
    last_run_at TEXT,
    next_run_at TEXT,
    config_json TEXT NOT NULL DEFAULT '{}',
    updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS automation_logs (
    id TEXT PRIMARY KEY,
    job_key TEXT NOT NULL,
    status TEXT NOT NULL, -- success, failed, skipped
    summary TEXT NOT NULL,
    details TEXT DEFAULT '',
    started_at TEXT NOT NULL,
    finished_at TEXT NOT NULL
);

-- 13. 双端同步与冲突处理
CREATE TABLE IF NOT EXISTS sync_devices (
    id TEXT PRIMARY KEY,
    device_name TEXT NOT NULL,
    platform TEXT NOT NULL, -- ios, windows
    pairing_token_hash TEXT NOT NULL,
    last_ip TEXT DEFAULT '',
    last_port INTEGER DEFAULT 0,
    last_sync_at TEXT,
    last_sync_version INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS sync_logs (
    id TEXT PRIMARY KEY,
    device_id TEXT NOT NULL,
    direction TEXT NOT NULL, -- push, pull, bidirectional
    records_pushed INTEGER NOT NULL DEFAULT 0,
    records_pulled INTEGER NOT NULL DEFAULT 0,
    media_transferred INTEGER NOT NULL DEFAULT 0,
    conflicts_count INTEGER NOT NULL DEFAULT 0,
    status TEXT NOT NULL, -- success, partial, failed
    error_message TEXT DEFAULT '',
    started_at TEXT NOT NULL,
    finished_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS record_conflicts (
    id TEXT PRIMARY KEY,
    table_name TEXT NOT NULL,
    record_id TEXT NOT NULL,
    local_payload_json TEXT NOT NULL,
    remote_payload_json TEXT NOT NULL,
    resolved INTEGER NOT NULL DEFAULT 0,
    resolution_choice TEXT DEFAULT '', -- keep_local, keep_remote, keep_both
    created_at TEXT NOT NULL,
    resolved_at TEXT
);

CREATE TABLE IF NOT EXISTS app_settings (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

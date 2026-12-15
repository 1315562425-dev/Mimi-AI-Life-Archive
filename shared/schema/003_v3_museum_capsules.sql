-- 咪咪 AI 人生档案 3.0 - 数字人生博物馆增量迁移 (Migration v3)

CREATE TABLE IF NOT EXISTS time_capsules (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    content TEXT NOT NULL,
    media_path TEXT DEFAULT '',
    open_date TEXT NOT NULL, -- YYYY-MM-DD
    is_private INTEGER NOT NULL DEFAULT 0,
    encrypted_payload TEXT,
    is_opened INTEGER NOT NULL DEFAULT 0,
    opened_at TEXT,
    sync_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS anniversaries (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    category TEXT NOT NULL DEFAULT 'custom', -- birthday, wedding, family, travel, milestone, custom
    date_mmdd TEXT NOT NULL, -- MM-DD
    origin_year INTEGER,
    notes TEXT DEFAULT '',
    sync_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS digital_exhibitions (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    subtitle TEXT DEFAULT '',
    theme TEXT NOT NULL DEFAULT '成长',
    cover_media_path TEXT DEFAULT '',
    item_ids_json TEXT NOT NULL DEFAULT '[]',
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS daily_covers (
    date_ymd TEXT PRIMARY KEY,
    media_path TEXT DEFAULT '',
    custom_title TEXT DEFAULT '',
    hide_private INTEGER NOT NULL DEFAULT 1,
    created_at TEXT NOT NULL
);

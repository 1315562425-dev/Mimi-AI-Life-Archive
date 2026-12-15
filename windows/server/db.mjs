import { DatabaseSync } from 'node:sqlite';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT_DIR = path.resolve(__dirname, '..', '..');
const SCHEMA_DIR = process.env.MIMI_SCHEMA_DIR || path.join(ROOT_DIR, 'shared', 'schema');

export function computeChecksum(obj) {
  const normalized = JSON.stringify(obj, Object.keys(obj).sort());
  return crypto.createHash('sha256').update(normalized).digest('hex');
}

export function sha256Buffer(buf) {
  return crypto.createHash('sha256').update(buf).digest('hex');
}

export function nowIso() {
  return new Date().toISOString();
}

export function newId() {
  return crypto.randomUUID();
}

export class MimiDatabase {
  constructor(dbPath, mediaDir) {
    this.dbPath = dbPath;
    this.mediaDir = mediaDir;
    fs.mkdirSync(path.dirname(dbPath), { recursive: true });
    fs.mkdirSync(mediaDir, { recursive: true });
    this.db = new DatabaseSync(dbPath);
    this.migrate();
    this.ensureDefaults();
  }

  migrate() {
    this.db.exec('PRAGMA foreign_keys = ON;');
    this.db.exec('PRAGMA journal_mode = WAL;');

    const sql1 = fs.readFileSync(path.join(SCHEMA_DIR, '001_initial.sql'), 'utf8');
    this.db.exec(sql1);

    const applied = new Set(
      this.db.prepare('SELECT version FROM schema_migrations').all().map((r) => r.version)
    );

    if (!applied.has(1)) {
      this.db
        .prepare('INSERT INTO schema_migrations (version, name, applied_at) VALUES (?, ?, ?)')
        .run(1, '001_initial.sql', nowIso());
    }

    if (!applied.has(2)) {
      const sql2 = fs.readFileSync(path.join(SCHEMA_DIR, '002_fts_and_indexes.sql'), 'utf8');
      this.db.exec(sql2);
      this.db
        .prepare('INSERT INTO schema_migrations (version, name, applied_at) VALUES (?, ?, ?)')
        .run(2, '002_fts_and_indexes.sql', nowIso());
    }

    if (!applied.has(3)) {
      const v3Path = path.join(SCHEMA_DIR, '003_v3_museum_capsules.sql');
      if (fs.existsSync(v3Path)) {
        const sql3 = fs.readFileSync(v3Path, 'utf8');
        this.db.exec(sql3);
        this.db
          .prepare('INSERT INTO schema_migrations (version, name, applied_at) VALUES (?, ?, ?)')
          .run(3, '003_v3_museum_capsules.sql', nowIso());
      }
    }
  }

  ensureDefaults() {
    const now = nowIso();
    let deviceId = this.getSetting('device_id');
    if (!deviceId) {
      deviceId = newId();
      this.setSetting('device_id', deviceId);
    }
    if (!this.getSetting('device_name')) {
      this.setSetting('device_name', 'Windows 桌面端');
    }
    if (!this.getSetting('sync_counter')) {
      this.setSetting('sync_counter', '1');
    }
    if (!this.getSetting('theme')) {
      this.setSetting('theme', 'system');
    }

    const defaultJobs = [
      { key: 'daily_organize', name: '每日记录自动整理', cron: '0 22 * * *' },
      { key: 'weekly_report', name: '每周生活报告生成', cron: '0 20 * * 0' },
      { key: 'monthly_report', name: '每月生活报告生成', cron: '0 20 1 * *' },
      { key: 'auto_backup', name: '自动本地加密备份', cron: '0 3 * * *' },
      { key: 'integrity_check', name: '数据库与媒体完整性校验', cron: '0 4 * * *' },
      { key: 'duplicate_scan', name: '重复媒体文件扫描', cron: '30 4 * * *' },
      { key: 'observer_scan', name: 'AI 主动观察员扫描', cron: '0 */6 * * *' },
    ];

    const insertJob = this.db.prepare(`
      INSERT OR IGNORE INTO automation_jobs (id, job_key, name, schedule_cron, enabled, config_json, updated_at)
      VALUES (?, ?, ?, ?, 1, '{}', ?)
    `);
    for (const j of defaultJobs) {
      insertJob.run(newId(), j.key, j.name, j.cron, now);
    }

    // Seed default DeepSeek & Ollama model definitions (without API key)
    const modelCount = this.db.prepare('SELECT COUNT(*) as c FROM ai_models').get().c;
    if (modelCount === 0) {
      const insModel = this.db.prepare(`
        INSERT INTO ai_models (id, name, provider, base_url, api_key_encrypted, model_id, is_default, allow_private_data, created_at, updated_at)
        VALUES (?, ?, ?, ?, '', ?, ?, 0, ?, ?)
      `);
      insModel.run(newId(), 'DeepSeek Chat', 'deepseek', 'https://api.deepseek.com/v1', 'deepseek-chat', 1, now, now);
      insModel.run(newId(), 'DeepSeek Reasoner', 'deepseek', 'https://api.deepseek.com/v1', 'deepseek-reasoner', 0, now, now);
      insModel.run(newId(), '本地 Ollama (Qwen2.5)', 'ollama', 'http://127.0.0.1:11434/v1', 'qwen2.5:7b', 0, now, now);
    }
  }

  getSetting(key) {
    const row = this.db.prepare('SELECT value FROM app_settings WHERE key = ?').get(key);
    return row ? row.value : null;
  }

  setSetting(key, value) {
    this.db
      .prepare(
        'INSERT INTO app_settings (key, value, updated_at) VALUES (?, ?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at'
      )
      .run(key, String(value), nowIso());
  }

  nextSyncVersion() {
    const cur = parseInt(this.getSetting('sync_counter') || '1', 10);
    const next = cur + 1;
    this.setSetting('sync_counter', String(next));
    return next;
  }

  getDeviceId() {
    return this.getSetting('device_id');
  }

  syncFtsForRecord(record) {
    this.db.prepare('DELETE FROM records_fts WHERE record_id = ?').run(record.id);
    if (!record.deleted_at && !record.is_private) {
      this.db
        .prepare(
          'INSERT INTO records_fts (record_id, title, content, location_name, tags_json, category) VALUES (?, ?, ?, ?, ?, ?)'
        )
        .run(
          record.id,
          record.title || '',
          record.content || '',
          record.location_name || '',
          record.tags_json || '[]',
          record.category || ''
        );
    }
  }

  saveRecordVersion(record) {
    this.db
      .prepare(
        'INSERT INTO record_versions (id, record_id, version, snapshot_json, edited_by_device, created_at) VALUES (?, ?, ?, ?, ?, ?)'
      )
      .run(newId(), record.id, record.version, JSON.stringify(record), record.device_id, nowIso());
  }

  close() {
    this.db.close();
  }
}

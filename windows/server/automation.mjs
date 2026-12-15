import fs from 'node:fs';
import path from 'node:path';
import { newId, nowIso, sha256Buffer } from './db.mjs';
import { organizeRecord, runProactiveObserver } from './ai.mjs';
import { createEncryptedBackup } from './crypto.mjs';

export async function runAutomationJob(mimiDb, jobKey) {
  const db = mimiDb.db;
  const started = nowIso();
  const job = db.prepare('SELECT * FROM automation_jobs WHERE job_key = ?').get(jobKey);
  if (!job) throw new Error(`未知自动化任务: ${jobKey}`);

  let status = 'success';
  let summary = '';
  let details = '';

  try {
    if (jobKey === 'daily_organize') {
      const pending = db
        .prepare(
          `SELECT r.* FROM records r LEFT JOIN ai_annotations a ON a.target_type = 'record' AND a.target_id = r.id
           WHERE r.deleted_at IS NULL AND a.id IS NULL ORDER BY r.occurred_at DESC LIMIT 10`
        )
        .all();
      for (const r of pending) {
        await organizeRecord(db, r);
      }
      summary = `已完成 ${pending.length} 条未整理记录的自动摘要与分类`;
    } else if (jobKey === 'duplicate_scan') {
      const groups = db
        .prepare(`SELECT sha256, GROUP_CONCAT(id) as ids FROM media_assets WHERE deleted_at IS NULL GROUP BY sha256 HAVING COUNT(*) > 1`)
        .all();
      let marked = 0;
      for (const g of groups) {
        const ids = g.ids.split(',');
        const primary = ids[0];
        for (let i = 1; i < ids.length; i++) {
          db.prepare('UPDATE media_assets SET is_duplicate_of = ?, updated_at = ? WHERE id = ?').run(primary, nowIso(), ids[i]);
          marked++;
        }
      }
      summary = `扫描完成，发现 ${groups.length} 组重复文件，已标记 ${marked} 个副本`;
    } else if (jobKey === 'integrity_check') {
      const pragma = db.prepare('PRAGMA integrity_check').get();
      const assets = db.prepare('SELECT id, local_path, sha256 FROM media_assets WHERE deleted_at IS NULL').all();
      let missing = 0;
      let corrupted = 0;
      for (const a of assets) {
        if (!fs.existsSync(a.local_path)) {
          missing++;
          continue;
        }
        const buf = fs.readFileSync(a.local_path);
        if (sha256Buffer(buf) !== a.sha256) corrupted++;
      }
      summary = `SQLite: ${pragma.integrity_check}; 媒体文件共 ${assets.length} 个，缺失 ${missing} 个，损坏 ${corrupted} 个`;
      if (missing > 0 || corrupted > 0) status = 'failed';
    } else if (jobKey === 'observer_scan') {
      const created = await runProactiveObserver(db);
      summary = `主动观察员扫描完成，新增 ${created.length} 条洞察提醒`;
    } else if (jobKey === 'auto_backup') {
      const backupDir = path.join(path.dirname(mimiDb.dbPath), 'backups');
      fs.mkdirSync(backupDir, { recursive: true });
      const bundle = exportAllData(db);
      const pass = mimiDb.getSetting('auto_backup_password') || 'mimi-default-local-backup';
      const encrypted = createEncryptedBackup(bundle, pass);
      const outPath = path.join(backupDir, `mimi-auto-${started.slice(0, 10)}.mimi-backup`);
      fs.writeFileSync(outPath, encrypted, 'utf8');
      mimiDb.setSetting('last_backup_at', nowIso());
      summary = `已生成加密备份：${path.basename(outPath)}`;
    } else if (jobKey === 'weekly_report' || jobKey === 'monthly_report') {
      const days = jobKey === 'weekly_report' ? 7 : 30;
      const since = new Date(Date.now() - days * 86400000).toISOString();
      const recCount = db.prepare('SELECT COUNT(*) as c FROM records WHERE deleted_at IS NULL AND occurred_at >= ?').get(since).c;
      const expSum = db.prepare(`SELECT COALESCE(SUM(amount), 0) as s FROM finance_transactions WHERE deleted_at IS NULL AND tx_type = 'expense' AND occurred_at >= ?`).get(since).s;
      summary = `近 ${days} 天共记录 ${recCount} 条生活动态，累计支出 ¥${expSum.toFixed(2)}`;
    }
  } catch (err) {
    status = 'failed';
    summary = `任务执行失败: ${err.message}`;
    details = String(err.stack || err);
  }

  const finished = nowIso();
  db.prepare('UPDATE automation_jobs SET last_run_at = ?, updated_at = ? WHERE job_key = ?').run(finished, finished, jobKey);
  const logId = newId();
  db.prepare(`
    INSERT INTO automation_logs (id, job_key, status, summary, details, started_at, finished_at)
    VALUES (?, ?, ?, ?, ?, ?, ?)
  `).run(logId, jobKey, status, summary, details, started, finished);

  return { log_id: logId, job_key: jobKey, status, summary, started_at: started, finished_at: finished };
}

export function exportAllData(db) {
  const tables = [
    'records', 'record_versions', 'media_assets', 'ai_annotations', 'people',
    'health_metrics', 'health_goals', 'finance_accounts', 'finance_transactions',
    'finance_budgets', 'assets', 'trips', 'trip_items', 'documents',
    'ai_memories', 'ai_qa_sessions', 'life_documentaries', 'goals', 'habits',
    'habit_logs', 'tasks', 'decisions', 'observer_insights', 'app_settings'
  ];
  const data = {};
  for (const t of tables) {
    data[t] = db.prepare(`SELECT * FROM ${t}`).all();
  }
  return { exported_at: nowIso(), schema_version: 2, tables: data };
}

export function restoreAllData(mimiDb, bundle) {
  const db = mimiDb.db;
  if (!bundle || !bundle.tables) throw new Error('无效的备份数据结构');
  db.exec('BEGIN IMMEDIATE');
  try {
    for (const [table, rows] of Object.entries(bundle.tables)) {
      if (!Array.isArray(rows) || rows.length === 0) continue;
      const cols = db.prepare(`PRAGMA table_info(${table})`).all().map((c) => c.name);
      const validCols = cols.filter((c) => rows[0][c] !== undefined);
      const placeholders = validCols.map(() => '?').join(', ');
      const stmt = db.prepare(`INSERT OR REPLACE INTO ${table} (${validCols.join(', ')}) VALUES (${placeholders})`);
      for (const row of rows) {
        stmt.run(...validCols.map((c) => row[c]));
      }
      if (table === 'records') {
        for (const r of rows) mimiDb.syncFtsForRecord(r);
      }
    }
    db.exec('COMMIT');
  } catch (err) {
    db.exec('ROLLBACK');
    throw err;
  }
}

export function startAutomationScheduler(mimiDb) {
  // Lightweight interval check every 5 minutes for enabled jobs
  return setInterval(() => {
    const jobs = mimiDb.db.prepare('SELECT * FROM automation_jobs WHERE enabled = 1').all();
    const now = Date.now();
    for (const j of jobs) {
      const last = j.last_run_at ? new Date(j.last_run_at).getTime() : 0;
      // Run at most once per 12 hours automatically
      if (now - last > 12 * 3600 * 1000) {
        runAutomationJob(mimiDb, j.job_key).catch(() => {});
      }
    }
  }, 5 * 60 * 1000);
}

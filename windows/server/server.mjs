import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { fileURLToPath } from 'node:url';
import { MimiDatabase, computeChecksum, newId, nowIso, sha256Buffer } from './db.mjs';
import { createEncryptedBackup, decryptText, encryptText, parseEncryptedBackup } from './crypto.mjs';
import { answerLifeQuestion, callLLM, organizeRecord, runProactiveObserver } from './ai.mjs';
import {
  authenticateSyncDevice,
  generatePairingPin,
  handleMediaChunkUpload,
  pairDevice,
  processDeltaSync,
} from './sync.mjs';
import { exportAllData, restoreAllData, runAutomationJob, startAutomationScheduler } from './automation.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const WINDOWS_DIR = path.resolve(__dirname, '..');
const DIST_DIR = path.join(WINDOWS_DIR, 'dist');
const MODEL_SECRET_SALT = 'mimi-local-model-key-guard';

function readBody(req, maxBytes = 50 * 1024 * 1024) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let total = 0;
    req.on('data', (c) => {
      total += c.length;
      if (total > maxBytes) {
        reject(new Error('请求体过大'));
        req.destroy();
        return;
      }
      chunks.push(c);
    });
    req.on('end', () => resolve(Buffer.concat(chunks)));
    req.on('error', reject);
  });
}

async function readJson(req) {
  const buf = await readBody(req);
  if (!buf.length) return {};
  return JSON.parse(buf.toString('utf8'));
}

function json(res, status, data) {
  const body = JSON.stringify(data);
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization, X-Mimi-Device-Id, X-Mimi-Sync-Token, X-Media-Sha256, Content-Range',
  });
  res.end(body);
}

function getLocalIPs() {
  const nets = os.networkInterfaces();
  const ips = [];
  for (const name of Object.keys(nets)) {
    for (const net of nets[name] || []) {
      if (net.family === 'IPv4' && !net.internal) ips.push(net.address);
    }
  }
  return ips;
}

export function createMimiServer({ dbPath, mediaDir, port = 19527 } = {}) {
  const defaultDataDir = process.env.MIMI_DATA_DIR || path.join(WINDOWS_DIR, 'data');
  const mimiDb = new MimiDatabase(
    dbPath || path.join(defaultDataDir, 'mimi-life-archive.db'),
    mediaDir || path.join(defaultDataDir, 'media')
  );
  const db = mimiDb.db;

  const server = http.createServer(async (req, res) => {
    if (req.method === 'OPTIONS') {
      res.writeHead(204, {
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
        'Access-Control-Allow-Headers': 'Content-Type, Authorization, X-Mimi-Device-Id, X-Mimi-Sync-Token, X-Media-Sha256, Content-Range',
      });
      res.end();
      return;
    }

    const url = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
    const pathname = url.pathname;
    const method = req.method;

    try {
      // Health check
      if (pathname === '/api/healthz' && method === 'GET') {
        return json(res, 200, { ok: true, device_id: mimiDb.getDeviceId(), time: nowIso() });
      }

      // ======================== 1. DASHBOARD ========================
      if (pathname === '/api/dashboard' && method === 'GET') {
        const today = nowIso().slice(0, 10);
        const mmdd = today.slice(5, 10);
        const weekAgo = new Date(Date.now() - 7 * 86400000).toISOString();
        const monthStart = today.slice(0, 7);

        const todayRecords = db.prepare(`SELECT COUNT(*) as c FROM records WHERE deleted_at IS NULL AND occurred_at LIKE ?`).get(`${today}%`).c;
        const todayMedia = db.prepare(`SELECT COUNT(*) as c FROM media_assets WHERE deleted_at IS NULL AND created_at LIKE ?`).get(`${today}%`).c;
        const todayExpense = db.prepare(`SELECT COALESCE(SUM(amount), 0) as s FROM finance_transactions WHERE deleted_at IS NULL AND tx_type = 'expense' AND occurred_at LIKE ?`).get(`${today}%`).s;
        const todayTasks = db.prepare(`SELECT * FROM tasks WHERE deleted_at IS NULL AND status != 'done' ORDER BY CASE priority WHEN 'urgent' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END, due_at ASC LIMIT 8`).all();
        const recentRecords = db.prepare(`SELECT * FROM records WHERE deleted_at IS NULL AND is_private = 0 ORDER BY occurred_at DESC LIMIT 8`).all();
        const onThisDay = db.prepare(`SELECT * FROM records WHERE deleted_at IS NULL AND is_private = 0 AND substr(occurred_at, 6, 5) = ? AND substr(occurred_at, 1, 10) != ? ORDER BY occurred_at DESC LIMIT 10`).all(mmdd, today);
        const latestSleep = db.prepare(`SELECT * FROM health_metrics WHERE deleted_at IS NULL AND metric_type = 'sleep' ORDER BY recorded_at DESC LIMIT 1`).get();
        const latestExercise = db.prepare(`SELECT * FROM health_metrics WHERE deleted_at IS NULL AND metric_type = 'exercise' ORDER BY recorded_at DESC LIMIT 1`).get();
        const latestWeight = db.prepare(`SELECT * FROM health_metrics WHERE deleted_at IS NULL AND metric_type = 'weight' ORDER BY recorded_at DESC LIMIT 1`).get();
        const insights = db.prepare(`SELECT * FROM observer_insights WHERE status = 'new' ORDER BY created_at DESC LIMIT 5`).all();
        const weekRecords = db.prepare(`SELECT COUNT(*) as c FROM records WHERE deleted_at IS NULL AND occurred_at >= ?`).get(weekAgo).c;
        const monthRecords = db.prepare(`SELECT COUNT(*) as c FROM records WHERE deleted_at IS NULL AND occurred_at LIKE ?`).get(`${monthStart}%`).c;
        const monthExpense = db.prepare(`SELECT COALESCE(SUM(amount), 0) as s FROM finance_transactions WHERE deleted_at IS NULL AND tx_type = 'expense' AND occurred_at LIKE ?`).get(`${monthStart}%`).s;

        return json(res, 200, {
          today,
          weather: { status: '接口已预留', temp_c: null, city: mimiDb.getSetting('city') || '本地' },
          today_records_count: todayRecords,
          today_media_count: todayMedia,
          today_expense: todayExpense,
          today_tasks: todayTasks,
          recent_records: recentRecords,
          on_this_day: onThisDay,
          health_summary: { sleep: latestSleep || null, exercise: latestExercise || null, weight: latestWeight || null },
          ai_insights: insights,
          week_overview: { records_count: weekRecords },
          month_overview: { records_count: monthRecords, expense_total: monthExpense },
        });
      }

      // ======================== 2. RECORDS CRUD & VERSIONS ========================
      if (pathname === '/api/records' && method === 'GET') {
        const type = url.searchParams.get('type');
        const category = url.searchParams.get('category');
        const person = url.searchParams.get('person_id');
        const favorite = url.searchParams.get('favorite');
        const q = url.searchParams.get('q');
        const from = url.searchParams.get('from');
        const to = url.searchParams.get('to');
        const includeDeleted = url.searchParams.get('deleted') === '1';

        const where = [includeDeleted ? 'deleted_at IS NOT NULL' : 'deleted_at IS NULL'];
        const params = [];
        if (type) { where.push('record_type = ?'); params.push(type); }
        if (category) { where.push('category = ?'); params.push(category); }
        if (favorite === '1') { where.push('is_favorite = 1'); }
        if (person) { where.push('people_ids_json LIKE ?'); params.push(`%${person}%`); }
        if (from) { where.push('occurred_at >= ?'); params.push(from); }
        if (to) { where.push('occurred_at <= ?'); params.push(to); }
        if (q) {
          where.push('(title LIKE ? OR content LIKE ? OR location_name LIKE ? OR tags_json LIKE ?)');
          params.push(`%${q}%`, `%${q}%`, `%${q}%`, `%${q}%`);
        }

        const rows = db.prepare(`SELECT * FROM records WHERE ${where.join(' AND ')} ORDER BY occurred_at DESC LIMIT 200`).all(...params);
        return json(res, 200, { items: rows });
      }

      if (pathname === '/api/records' && method === 'POST') {
        const body = await readJson(req);
        const now = nowIso();
        const id = body.id || newId();
        const deviceId = mimiDb.getDeviceId();
        const syncVer = mimiDb.nextSyncVersion();
        const isPrivate = body.is_private ? 1 : 0;
        let content = body.content || '';
        let encryptedPayload = null;
        if (isPrivate && body.private_passphrase) {
          encryptedPayload = encryptText(JSON.stringify({ title: body.title || '', content }), body.private_passphrase);
          content = '[已加密私密记录]';
        }

        const record = {
          id,
          record_type: body.record_type || 'text',
          custom_type: body.custom_type || null,
          title: isPrivate && body.private_passphrase ? '[私密记录]' : (body.title || ''),
          content,
          occurred_at: body.occurred_at || now,
          location_name: body.location_name || '',
          latitude: body.latitude ?? null,
          longitude: body.longitude ?? null,
          tags_json: JSON.stringify(body.tags || []),
          category: body.category || '日常',
          mood: body.mood || '',
          mood_score: body.mood_score ?? null,
          people_ids_json: JSON.stringify(body.people_ids || []),
          event_id: body.event_id || null,
          metadata_json: JSON.stringify(body.metadata || {}),
          is_favorite: body.is_favorite ? 1 : 0,
          is_private: isPrivate,
          encrypted_payload: encryptedPayload,
          version: 1,
          sync_version: syncVer,
          device_id: deviceId,
          created_at: now,
          updated_at: now,
          deleted_at: null,
        };
        record.checksum = computeChecksum(record);

        db.prepare(`
          INSERT INTO records (
            id, record_type, custom_type, title, content, occurred_at, location_name, latitude, longitude,
            tags_json, category, mood, mood_score, people_ids_json, event_id, metadata_json,
            is_favorite, is_private, encrypted_payload, version, sync_version, device_id, checksum,
            created_at, updated_at, deleted_at
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL)
        `).run(
          record.id, record.record_type, record.custom_type, record.title, record.content,
          record.occurred_at, record.location_name, record.latitude, record.longitude,
          record.tags_json, record.category, record.mood, record.mood_score,
          record.people_ids_json, record.event_id, record.metadata_json,
          record.is_favorite, record.is_private, record.encrypted_payload,
          record.version, record.sync_version, record.device_id, record.checksum,
          record.created_at, record.updated_at
        );

        mimiDb.saveRecordVersion(record);
        mimiDb.syncFtsForRecord(record);
        return json(res, 201, record);
      }

      const recDetailMatch = pathname.match(/^\/api\/records\/([^/]+)$/);
      if (recDetailMatch && method === 'GET') {
        const id = recDetailMatch[1];
        const record = db.prepare('SELECT * FROM records WHERE id = ?').get(id);
        if (!record) return json(res, 404, { error: '记录不存在' });
        const annotations = db.prepare(`SELECT * FROM ai_annotations WHERE target_type = 'record' AND target_id = ? ORDER BY created_at DESC`).all(id);
        const versions = db.prepare(`SELECT * FROM record_versions WHERE record_id = ? ORDER BY version DESC`).all(id);
        const media = db.prepare(`SELECT * FROM media_assets WHERE record_id = ? AND deleted_at IS NULL`).all(id);
        return json(res, 200, { record, annotations, versions, media });
      }

      if (recDetailMatch && method === 'PUT') {
        const id = recDetailMatch[1];
        const existing = db.prepare('SELECT * FROM records WHERE id = ?').get(id);
        if (!existing) return json(res, 404, { error: '记录不存在' });
        const body = await readJson(req);
        const now = nowIso();
        const nextVer = existing.version + 1;
        const syncVer = mimiDb.nextSyncVersion();

        const updated = {
          ...existing,
          record_type: body.record_type ?? existing.record_type,
          title: body.title ?? existing.title,
          content: body.content ?? existing.content,
          occurred_at: body.occurred_at ?? existing.occurred_at,
          location_name: body.location_name ?? existing.location_name,
          latitude: body.latitude !== undefined ? body.latitude : existing.latitude,
          longitude: body.longitude !== undefined ? body.longitude : existing.longitude,
          tags_json: body.tags ? JSON.stringify(body.tags) : existing.tags_json,
          category: body.category ?? existing.category,
          mood: body.mood ?? existing.mood,
          mood_score: body.mood_score !== undefined ? body.mood_score : existing.mood_score,
          people_ids_json: body.people_ids ? JSON.stringify(body.people_ids) : existing.people_ids_json,
          is_favorite: body.is_favorite !== undefined ? (body.is_favorite ? 1 : 0) : existing.is_favorite,
          version: nextVer,
          sync_version: syncVer,
          device_id: mimiDb.getDeviceId(),
          updated_at: now,
        };
        updated.checksum = computeChecksum(updated);

        db.prepare(`
          UPDATE records SET
            record_type = ?, title = ?, content = ?, occurred_at = ?, location_name = ?,
            latitude = ?, longitude = ?, tags_json = ?, category = ?, mood = ?, mood_score = ?,
            people_ids_json = ?, is_favorite = ?, version = ?, sync_version = ?, device_id = ?,
            checksum = ?, updated_at = ?
          WHERE id = ?
        `).run(
          updated.record_type, updated.title, updated.content, updated.occurred_at, updated.location_name,
          updated.latitude, updated.longitude, updated.tags_json, updated.category, updated.mood, updated.mood_score,
          updated.people_ids_json, updated.is_favorite, updated.version, updated.sync_version, updated.device_id,
          updated.checksum, updated.updated_at, id
        );
        mimiDb.saveRecordVersion(updated);
        mimiDb.syncFtsForRecord(updated);
        return json(res, 200, updated);
      }

      if (recDetailMatch && method === 'DELETE') {
        const id = recDetailMatch[1];
        const permanent = url.searchParams.get('permanent') === '1';
        if (permanent) {
          db.prepare('DELETE FROM records WHERE id = ?').run(id);
          db.prepare('DELETE FROM records_fts WHERE record_id = ?').run(id);
          return json(res, 200, { deleted: true, permanent: true });
        }
        const now = nowIso();
        db.prepare('UPDATE records SET deleted_at = ?, updated_at = ?, sync_version = ? WHERE id = ?').run(
          now, now, mimiDb.nextSyncVersion(), id
        );
        db.prepare('DELETE FROM records_fts WHERE record_id = ?').run(id);
        return json(res, 200, { deleted: true, soft: true });
      }

      const recRestoreMatch = pathname.match(/^\/api\/records\/([^/]+)\/restore$/);
      if (recRestoreMatch && method === 'POST') {
        const id = recRestoreMatch[1];
        const now = nowIso();
        db.prepare('UPDATE records SET deleted_at = NULL, updated_at = ?, sync_version = ? WHERE id = ?').run(
          now, mimiDb.nextSyncVersion(), id
        );
        const rec = db.prepare('SELECT * FROM records WHERE id = ?').get(id);
        if (rec) mimiDb.syncFtsForRecord(rec);
        return json(res, 200, { restored: true, record: rec });
      }

      const recUnlockMatch = pathname.match(/^\/api\/records\/([^/]+)\/unlock$/);
      if (recUnlockMatch && method === 'POST') {
        const id = recUnlockMatch[1];
        const { passphrase } = await readJson(req);
        const rec = db.prepare('SELECT * FROM records WHERE id = ?').get(id);
        if (!rec || !rec.encrypted_payload) return json(res, 404, { error: '未找到加密记录' });
        try {
          const decrypted = JSON.parse(decryptText(rec.encrypted_payload, passphrase));
          return json(res, 200, { unlocked: true, ...decrypted });
        } catch {
          return json(res, 403, { error: '私密密码错误' });
        }
      }

      // ======================== 3. FULL-TEXT SEARCH ========================
      if (pathname === '/api/search' && method === 'GET') {
        const q = (url.searchParams.get('q') || '').trim();
        if (!q) return json(res, 200, { records: [], people: [], documents: [], assets: [] });

        let records = [];
        try {
          records = db
            .prepare(
              `SELECT r.* FROM records_fts f JOIN records r ON f.record_id = r.id
               WHERE records_fts MATCH ? AND r.deleted_at IS NULL ORDER BY r.occurred_at DESC LIMIT 50`
            )
            .all(`${q.replace(/["*]/g, '')}*`);
        } catch {
          records = db
            .prepare(`SELECT * FROM records WHERE deleted_at IS NULL AND (title LIKE ? OR content LIKE ? OR location_name LIKE ?) LIMIT 50`)
            .all(`%${q}%`, `%${q}%`, `%${q}%`);
        }
        const people = db.prepare(`SELECT * FROM people WHERE deleted_at IS NULL AND (name LIKE ? OR notes LIKE ?)`).all(`%${q}%`, `%${q}%`);
        const documents = db.prepare(`SELECT * FROM documents WHERE deleted_at IS NULL AND (title LIKE ? OR ocr_text LIKE ?)`).all(`%${q}%`, `%${q}%`);
        const assets = db.prepare(`SELECT * FROM assets WHERE deleted_at IS NULL AND (name LIKE ? OR notes LIKE ?)`).all(`%${q}%`, `%${q}%`);

        return json(res, 200, { records, people, documents, assets });
      }

      // ======================== 4. MEDIA LIBRARY ========================
      if (pathname === '/api/media' && method === 'GET') {
        const type = url.searchParams.get('type');
        const where = ['deleted_at IS NULL'];
        const params = [];
        if (type) { where.push('media_type = ?'); params.push(type); }
        const items = db.prepare(`SELECT * FROM media_assets WHERE ${where.join(' AND ')} ORDER BY created_at DESC LIMIT 200`).all(...params);
        return json(res, 200, { items });
      }

      if (pathname === '/api/media/upload' && method === 'POST') {
        const body = await readJson(req);
        const buf = Buffer.from(body.base64 || '', 'base64');
        const sha = sha256Buffer(buf);
        const id = newId();
        const ext = path.extname(body.file_name || '') || '.bin';
        const localPath = path.join(mimiDb.mediaDir, `${id}${ext}`);
        fs.writeFileSync(localPath, buf);

        const existingDup = db.prepare('SELECT id FROM media_assets WHERE sha256 = ? AND deleted_at IS NULL LIMIT 1').get(sha);
        const now = nowIso();
        db.prepare(`
          INSERT INTO media_assets (
            id, record_id, media_type, file_name, mime_type, file_size, sha256, local_path,
            ocr_text, is_duplicate_of, sync_version, device_id, created_at, updated_at
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        `).run(
          id, body.record_id || null, body.media_type || 'file', body.file_name || `${id}${ext}`,
          body.mime_type || 'application/octet-stream', buf.length, sha, localPath,
          body.ocr_text || '', existingDup ? existingDup.id : null, mimiDb.nextSyncVersion(), mimiDb.getDeviceId(), now, now
        );
        return json(res, 201, db.prepare('SELECT * FROM media_assets WHERE id = ?').get(id));
      }

      const mediaFileMatch = pathname.match(/^\/api\/media\/([^/]+)\/file$/);
      if (mediaFileMatch && method === 'GET') {
        const asset = db.prepare('SELECT * FROM media_assets WHERE id = ?').get(mediaFileMatch[1]);
        if (!asset || !fs.existsSync(asset.local_path)) return json(res, 404, { error: '媒体文件不存在' });
        const stat = fs.statSync(asset.local_path);
        const range = req.headers.range;
        if (range) {
          const [s, e] = range.replace(/bytes=/, '').split('-');
          const start = parseInt(s, 10);
          const end = e ? parseInt(e, 10) : stat.size - 1;
          res.writeHead(206, {
            'Content-Range': `bytes ${start}-${end}/${stat.size}`,
            'Accept-Ranges': 'bytes',
            'Content-Length': end - start + 1,
            'Content-Type': asset.mime_type,
            'Access-Control-Allow-Origin': '*',
          });
          fs.createReadStream(asset.local_path, { start, end }).pipe(res);
          return;
        }
        res.writeHead(200, {
          'Content-Type': asset.mime_type,
          'Content-Length': stat.size,
          'Access-Control-Allow-Origin': '*',
        });
        fs.createReadStream(asset.local_path).pipe(res);
        return;
      }

      // ======================== 5. PHASE 2 LIFE CENTERS (GENERIC + SPECIFIC) ========================
      // Health
      if (pathname === '/api/health/metrics' && method === 'GET') {
        const type = url.searchParams.get('type');
        const items = type
          ? db.prepare('SELECT * FROM health_metrics WHERE deleted_at IS NULL AND metric_type = ? ORDER BY recorded_at DESC LIMIT 200').all(type)
          : db.prepare('SELECT * FROM health_metrics WHERE deleted_at IS NULL ORDER BY recorded_at DESC LIMIT 200').all();
        const goals = db.prepare('SELECT * FROM health_goals WHERE deleted_at IS NULL').all();
        return json(res, 200, { items, goals });
      }
      if (pathname === '/api/health/metrics' && method === 'POST') {
        const b = await readJson(req);
        const id = newId();
        const now = nowIso();
        db.prepare(`
          INSERT INTO health_metrics (id, metric_type, value_num, value_num2, unit, value_text, recorded_at, source, notes, sync_version, device_id, created_at, updated_at)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        `).run(id, b.metric_type, b.value_num ?? null, b.value_num2 ?? null, b.unit || '', b.value_text || '', b.recorded_at || now, b.source || 'manual', b.notes || '', mimiDb.nextSyncVersion(), mimiDb.getDeviceId(), now, now);
        return json(res, 201, db.prepare('SELECT * FROM health_metrics WHERE id = ?').get(id));
      }
      if (pathname === '/api/health/goals' && method === 'POST') {
        const b = await readJson(req);
        const id = newId();
        const now = nowIso();
        db.prepare(`
          INSERT INTO health_goals (id, metric_type, target_value, unit, target_date, status, notes, sync_version, device_id, created_at, updated_at)
          VALUES (?, ?, ?, ?, ?, 'active', ?, ?, ?, ?, ?)
        `).run(id, b.metric_type, b.target_value, b.unit || '', b.target_date || '', b.notes || '', mimiDb.nextSyncVersion(), mimiDb.getDeviceId(), now, now);
        return json(res, 201, db.prepare('SELECT * FROM health_goals WHERE id = ?').get(id));
      }

      // People & Family
      if (pathname === '/api/people' && method === 'GET') {
        const items = db.prepare('SELECT * FROM people WHERE deleted_at IS NULL ORDER BY is_family DESC, name ASC').all();
        return json(res, 200, { items });
      }
      if (pathname === '/api/people' && method === 'POST') {
        const b = await readJson(req);
        const id = newId();
        const now = nowIso();
        db.prepare(`
          INSERT INTO people (id, name, relationship, is_family, phone, email, birthday, anniversary, notes, bio, sync_version, device_id, created_at, updated_at)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        `).run(id, b.name, b.relationship || '朋友', b.is_family ? 1 : 0, b.phone || '', b.email || '', b.birthday || '', b.anniversary || '', b.notes || '', b.bio || '', mimiDb.nextSyncVersion(), mimiDb.getDeviceId(), now, now);
        return json(res, 201, db.prepare('SELECT * FROM people WHERE id = ?').get(id));
      }

      // Finance
      if (pathname === '/api/finance/summary' && method === 'GET') {
        const accounts = db.prepare('SELECT * FROM finance_accounts WHERE deleted_at IS NULL').all();
        const transactions = db.prepare('SELECT * FROM finance_transactions WHERE deleted_at IS NULL ORDER BY occurred_at DESC LIMIT 200').all();
        const budgets = db.prepare('SELECT * FROM finance_budgets WHERE deleted_at IS NULL').all();
        const month = nowIso().slice(0, 7);
        const monthIncome = db.prepare(`SELECT COALESCE(SUM(amount), 0) as s FROM finance_transactions WHERE deleted_at IS NULL AND tx_type = 'income' AND occurred_at LIKE ?`).get(`${month}%`).s;
        const monthExpense = db.prepare(`SELECT COALESCE(SUM(amount), 0) as s FROM finance_transactions WHERE deleted_at IS NULL AND tx_type = 'expense' AND occurred_at LIKE ?`).get(`${month}%`).s;
        return json(res, 200, { accounts, transactions, budgets, month_income: monthIncome, month_expense: monthExpense });
      }
      if (pathname === '/api/finance/accounts' && method === 'POST') {
        const b = await readJson(req);
        const id = newId();
        const now = nowIso();
        db.prepare(`
          INSERT INTO finance_accounts (id, name, account_type, balance, currency, institution, notes, sync_version, device_id, created_at, updated_at)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        `).run(id, b.name, b.account_type || 'bank', Number(b.balance || 0), b.currency || 'CNY', b.institution || '', b.notes || '', mimiDb.nextSyncVersion(), mimiDb.getDeviceId(), now, now);
        return json(res, 201, db.prepare('SELECT * FROM finance_accounts WHERE id = ?').get(id));
      }
      if (pathname === '/api/finance/transactions' && method === 'POST') {
        const b = await readJson(req);
        const id = newId();
        const now = nowIso();
        const amt = Number(b.amount || 0);
        db.exec('BEGIN');
        try {
          db.prepare(`
            INSERT INTO finance_transactions (id, account_id, tx_type, amount, category, merchant, occurred_at, notes, sync_version, device_id, created_at, updated_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
          `).run(id, b.account_id, b.tx_type || 'expense', amt, b.category || '日常消费', b.merchant || '', b.occurred_at || now, b.notes || '', mimiDb.nextSyncVersion(), mimiDb.getDeviceId(), now, now);
          const delta = b.tx_type === 'income' ? amt : (b.tx_type === 'expense' ? -amt : 0);
          if (delta !== 0) {
            db.prepare('UPDATE finance_accounts SET balance = balance + ?, updated_at = ? WHERE id = ?').run(delta, now, b.account_id);
          }
          db.exec('COMMIT');
        } catch (e) {
          db.exec('ROLLBACK');
          throw e;
        }
        return json(res, 201, db.prepare('SELECT * FROM finance_transactions WHERE id = ?').get(id));
      }

      // Assets
      if (pathname === '/api/assets' && method === 'GET') {
        return json(res, 200, { items: db.prepare('SELECT * FROM assets WHERE deleted_at IS NULL ORDER BY created_at DESC').all() });
      }
      if (pathname === '/api/assets' && method === 'POST') {
        const b = await readJson(req);
        const id = newId();
        const now = nowIso();
        db.prepare(`
          INSERT INTO assets (id, name, category, purchase_date, purchase_price, warranty_until, expiry_date, location_name, serial_number, status, notes, sync_version, device_id, created_at, updated_at)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        `).run(id, b.name, b.category || 'home_item', b.purchase_date || '', Number(b.purchase_price || 0), b.warranty_until || '', b.expiry_date || '', b.location_name || '', b.serial_number || '', b.status || 'in_use', b.notes || '', mimiDb.nextSyncVersion(), mimiDb.getDeviceId(), now, now);
        return json(res, 201, db.prepare('SELECT * FROM assets WHERE id = ?').get(id));
      }

      // Travel
      if (pathname === '/api/trips' && method === 'GET') {
        const trips = db.prepare('SELECT * FROM trips WHERE deleted_at IS NULL ORDER BY start_date DESC').all();
        const items = db.prepare('SELECT * FROM trip_items WHERE deleted_at IS NULL').all();
        return json(res, 200, { trips, trip_items: items });
      }
      if (pathname === '/api/trips' && method === 'POST') {
        const b = await readJson(req);
        const id = newId();
        const now = nowIso();
        db.prepare(`
          INSERT INTO trips (id, title, destination, start_date, end_date, total_cost, diary, sync_version, device_id, created_at, updated_at)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        `).run(id, b.title, b.destination, b.start_date || now.slice(0, 10), b.end_date || '', Number(b.total_cost || 0), b.diary || '', mimiDb.nextSyncVersion(), mimiDb.getDeviceId(), now, now);
        return json(res, 201, db.prepare('SELECT * FROM trips WHERE id = ?').get(id));
      }

      // Documents
      if (pathname === '/api/documents' && method === 'GET') {
        return json(res, 200, { items: db.prepare('SELECT * FROM documents WHERE deleted_at IS NULL ORDER BY created_at DESC').all() });
      }
      if (pathname === '/api/documents' && method === 'POST') {
        const b = await readJson(req);
        const id = newId();
        const now = nowIso();
        db.prepare(`
          INSERT INTO documents (id, title, doc_category, doc_number, issued_at, expires_at, media_id, ocr_text, notes, sync_version, device_id, created_at, updated_at)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        `).run(id, b.title, b.doc_category || 'other', b.doc_number || '', b.issued_at || '', b.expires_at || '', b.media_id || null, b.ocr_text || '', b.notes || '', mimiDb.nextSyncVersion(), mimiDb.getDeviceId(), now, now);
        return json(res, 201, db.prepare('SELECT * FROM documents WHERE id = ?').get(id));
      }

      // ======================== 6. PHASE 3 AI BRAIN ========================
      if (pathname === '/api/ai/models' && method === 'GET') {
        const models = db.prepare('SELECT id, name, provider, base_url, model_id, is_default, allow_private_data, (api_key_encrypted != "") as has_key, updated_at FROM ai_models').all();
        const logs = db.prepare('SELECT * FROM ai_call_logs ORDER BY created_at DESC LIMIT 50').all();
        const stats = db.prepare('SELECT COUNT(*) as total_calls, COALESCE(SUM(estimated_cost_usd), 0) as total_cost FROM ai_call_logs').get();
        return json(res, 200, { models, logs, stats });
      }

      if (pathname === '/api/ai/models' && method === 'POST') {
        const b = await readJson(req);
        const now = nowIso();
        if (b.is_default) db.prepare('UPDATE ai_models SET is_default = 0').run();
        const encKey = b.api_key ? encryptText(b.api_key, MODEL_SECRET_SALT) : '';
        if (b.id) {
          if (b.api_key) {
            db.prepare('UPDATE ai_models SET name=?, provider=?, base_url=?, model_id=?, api_key_encrypted=?, is_default=?, allow_private_data=?, updated_at=? WHERE id=?')
              .run(b.name, b.provider, b.base_url, b.model_id, encKey, b.is_default ? 1 : 0, b.allow_private_data ? 1 : 0, now, b.id);
          } else {
            db.prepare('UPDATE ai_models SET name=?, provider=?, base_url=?, model_id=?, is_default=?, allow_private_data=?, updated_at=? WHERE id=?')
              .run(b.name, b.provider, b.base_url, b.model_id, b.is_default ? 1 : 0, b.allow_private_data ? 1 : 0, now, b.id);
          }
          return json(res, 200, { updated: true });
        } else {
          const id = newId();
          db.prepare('INSERT INTO ai_models (id, name, provider, base_url, api_key_encrypted, model_id, is_default, allow_private_data, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)')
            .run(id, b.name, b.provider, b.base_url, encKey, b.model_id, b.is_default ? 1 : 0, b.allow_private_data ? 1 : 0, now, now);
          return json(res, 201, { id });
        }
      }

      const orgMatch = pathname.match(/^\/api\/ai\/organize\/([^/]+)$/);
      if (orgMatch && method === 'POST') {
        const rec = db.prepare('SELECT * FROM records WHERE id = ?').get(orgMatch[1]);
        if (!rec) return json(res, 404, { error: '记录不存在' });
        const annotation = await organizeRecord(db, rec);
        return json(res, 201, annotation);
      }

      if (pathname === '/api/ai/qa' && method === 'GET') {
        return json(res, 200, { sessions: db.prepare('SELECT * FROM ai_qa_sessions ORDER BY created_at DESC LIMIT 30').all() });
      }
      if (pathname === '/api/ai/qa' && method === 'POST') {
        const { question } = await readJson(req);
        if (!question) return json(res, 400, { error: '请输入问题' });
        const session = await answerLifeQuestion(db, question);
        return json(res, 201, session);
      }

      if (pathname === '/api/ai/memories' && method === 'GET') {
        return json(res, 200, { items: db.prepare('SELECT * FROM ai_memories WHERE deleted_at IS NULL ORDER BY updated_at DESC').all() });
      }
      if (pathname === '/api/ai/memories' && method === 'POST') {
        const b = await readJson(req);
        const id = newId();
        const now = nowIso();
        db.prepare(`
          INSERT INTO ai_memories (id, memory_type, title, content, source_record_ids_json, confidence, user_confirmed, user_corrected, created_at, updated_at)
          VALUES (?, ?, ?, ?, ?, ?, ?, 0, ?, ?)
        `).run(id, b.memory_type || 'event', b.title, b.content, JSON.stringify(b.source_record_ids || []), b.confidence ?? 0.9, b.user_confirmed ? 1 : 0, now, now);
        return json(res, 201, db.prepare('SELECT * FROM ai_memories WHERE id = ?').get(id));
      }
      const memConfirmMatch = pathname.match(/^\/api\/ai\/memories\/([^/]+)\/confirm$/);
      if (memConfirmMatch && method === 'POST') {
        const b = await readJson(req);
        const now = nowIso();
        db.prepare('UPDATE ai_memories SET user_confirmed = 1, content = COALESCE(?, content), user_corrected = ?, updated_at = ? WHERE id = ?')
          .run(b.content ?? null, b.content ? 1 : 0, now, memConfirmMatch[1]);
        return json(res, 200, db.prepare('SELECT * FROM ai_memories WHERE id = ?').get(memConfirmMatch[1]));
      }

      // ======================== 7. PHASE 4 LIFE MUSEUM & DOCUMENTARIES ========================
      if (pathname === '/api/museum/overview' && method === 'GET') {
        const milestones = db.prepare(`SELECT * FROM records WHERE deleted_at IS NULL AND (is_favorite = 1 OR record_type = 'event') ORDER BY occurred_at DESC LIMIT 30`).all();
        const places = db.prepare(`SELECT location_name, latitude, longitude, COUNT(*) as count FROM records WHERE deleted_at IS NULL AND location_name != '' GROUP BY location_name`).all();
        const photos = db.prepare(`SELECT * FROM media_assets WHERE deleted_at IS NULL AND media_type = 'photo' ORDER BY created_at DESC LIMIT 60`).all();
        const documentaries = db.prepare(`SELECT * FROM life_documentaries WHERE deleted_at IS NULL ORDER BY created_at DESC`).all();
        return json(res, 200, { milestones, places, photos, documentaries });
      }

      if (pathname === '/api/museum/documentaries' && method === 'POST') {
        const b = await readJson(req);
        const id = newId();
        const now = nowIso();
        const recs = db.prepare(`SELECT title, content, occurred_at, location_name FROM records WHERE deleted_at IS NULL AND is_private = 0 AND occurred_at >= ? AND occurred_at <= ? ORDER BY occurred_at ASC LIMIT 30`)
          .all(b.period_start || '2000-01-01', b.period_end || '2099-12-31');

        const llm = await callLLM(db, {
          taskType: 'documentary_script',
          systemPrompt: '你是人生纪录片导演，请根据用户真实生活记录撰写温暖真诚的纪录片脚本与旁白。',
          userPrompt: `主题：${b.title}\n时间段：${b.period_start} 至 ${b.period_end}\n真实记录：${JSON.stringify(recs)}`,
        });

        const scriptText = llm.ok
          ? llm.text
          : `【${b.title}】\n时间跨度：${b.period_start} ~ ${b.period_end}\n共收录 ${recs.length} 段人生记忆：\n` +
            recs.map((r, i) => `${i + 1}. [${r.occurred_at.slice(0, 10)}] ${r.title || '日常片段'}：${(r.content || '').slice(0, 80)}`).join('\n');

        const narrationText = recs.length
          ? `在 ${b.period_start} 到 ${b.period_end} 这段时光里，我们留下了 ${recs.length} 份珍贵印记。`
          : '这段时光等待你继续记录更多故事。';

        db.prepare(`
          INSERT INTO life_documentaries (id, title, period_start, period_end, theme, script_text, narration_text, timeline_json, selected_media_ids_json, edit_plan_json, status, created_at, updated_at)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, '[]', '[]', 'draft', ?, ?)
        `).run(id, b.title, b.period_start || '', b.period_end || '', b.theme || '年度回忆', scriptText, narrationText, JSON.stringify(recs), now, now);
        return json(res, 201, db.prepare('SELECT * FROM life_documentaries WHERE id = ?').get(id));
      }

      // ======================== 8. PHASE 5 LIFE BUTLER ========================
      if (pathname === '/api/goals' && method === 'GET') {
        return json(res, 200, { items: db.prepare('SELECT * FROM goals WHERE deleted_at IS NULL ORDER BY created_at DESC').all() });
      }
      if (pathname === '/api/goals' && method === 'POST') {
        const b = await readJson(req);
        const id = newId();
        const now = nowIso();
        db.prepare(`
          INSERT INTO goals (id, title, horizon, target_date, progress_pct, status, ai_advice, sync_version, device_id, created_at, updated_at)
          VALUES (?, ?, ?, ?, ?, 'active', ?, ?, ?, ?, ?)
        `).run(id, b.title, b.horizon || 'monthly', b.target_date || '', Number(b.progress_pct || 0), b.ai_advice || '', mimiDb.nextSyncVersion(), mimiDb.getDeviceId(), now, now);
        return json(res, 201, db.prepare('SELECT * FROM goals WHERE id = ?').get(id));
      }
      const goalMatch = pathname.match(/^\/api\/goals\/([^/]+)$/);
      if (goalMatch && method === 'PATCH') {
        const b = await readJson(req);
        const now = nowIso();
        const pct = Math.min(100, Math.max(0, Number(b.progress_pct ?? 0)));
        const status = pct >= 100 ? 'completed' : (b.status || 'active');
        db.prepare('UPDATE goals SET progress_pct = ?, status = ?, updated_at = ?, sync_version = ? WHERE id = ?')
          .run(pct, status, now, mimiDb.nextSyncVersion(), goalMatch[1]);
        return json(res, 200, db.prepare('SELECT * FROM goals WHERE id = ?').get(goalMatch[1]));
      }

      if (pathname === '/api/habits' && method === 'GET') {
        const habits = db.prepare('SELECT * FROM habits WHERE deleted_at IS NULL ORDER BY created_at DESC').all();
        const logs = db.prepare('SELECT * FROM habit_logs ORDER BY logged_date DESC LIMIT 200').all();
        return json(res, 200, { habits, logs });
      }
      if (pathname === '/api/habits' && method === 'POST') {
        const b = await readJson(req);
        const id = newId();
        const now = nowIso();
        db.prepare(`
          INSERT INTO habits (id, title, frequency, reminder_time, current_streak, best_streak, active, sync_version, device_id, created_at, updated_at)
          VALUES (?, ?, ?, ?, 0, 0, 1, ?, ?, ?, ?)
        `).run(id, b.title, b.frequency || 'daily', b.reminder_time || '', mimiDb.nextSyncVersion(), mimiDb.getDeviceId(), now, now);
        return json(res, 201, db.prepare('SELECT * FROM habits WHERE id = ?').get(id));
      }
      const habitCheckMatch = pathname.match(/^\/api\/habits\/([^/]+)\/checkin$/);
      if (habitCheckMatch && method === 'POST') {
        const hid = habitCheckMatch[1];
        const today = nowIso().slice(0, 10);
        const existing = db.prepare('SELECT * FROM habit_logs WHERE habit_id = ? AND logged_date = ?').get(hid, today);
        if (!existing) {
          db.prepare("INSERT INTO habit_logs (id, habit_id, logged_date, completed, notes, sync_version, device_id, created_at) VALUES (?, ?, ?, 1, '', ?, ?, ?)")
            .run(newId(), hid, today, mimiDb.nextSyncVersion(), mimiDb.getDeviceId(), nowIso());
          const h = db.prepare('SELECT * FROM habits WHERE id = ?').get(hid);
          if (h) {
            const nextStreak = h.current_streak + 1;
            const best = Math.max(h.best_streak, nextStreak);
            db.prepare('UPDATE habits SET current_streak = ?, best_streak = ?, updated_at = ? WHERE id = ?').run(nextStreak, best, nowIso(), hid);
          }
        }
        return json(res, 200, db.prepare('SELECT * FROM habits WHERE id = ?').get(hid));
      }

      if (pathname === '/api/tasks' && method === 'GET') {
        return json(res, 200, { items: db.prepare('SELECT * FROM tasks WHERE deleted_at IS NULL ORDER BY status ASC, created_at DESC').all() });
      }
      if (pathname === '/api/tasks' && method === 'POST') {
        const b = await readJson(req);
        const id = newId();
        const now = nowIso();
        db.prepare(`
          INSERT INTO tasks (id, title, project_name, priority, due_at, status, notes, sync_version, device_id, created_at, updated_at)
          VALUES (?, ?, ?, ?, ?, 'todo', ?, ?, ?, ?, ?)
        `).run(id, b.title, b.project_name || '日常', b.priority || 'medium', b.due_at || '', b.notes || '', mimiDb.nextSyncVersion(), mimiDb.getDeviceId(), now, now);
        return json(res, 201, db.prepare('SELECT * FROM tasks WHERE id = ?').get(id));
      }
      const taskMatch = pathname.match(/^\/api\/tasks\/([^/]+)$/);
      if (taskMatch && method === 'PATCH') {
        const b = await readJson(req);
        const now = nowIso();
        const completedAt = b.status === 'done' ? now : null;
        db.prepare('UPDATE tasks SET status = ?, completed_at = ?, updated_at = ?, sync_version = ? WHERE id = ?')
          .run(b.status, completedAt, now, mimiDb.nextSyncVersion(), taskMatch[1]);
        return json(res, 200, db.prepare('SELECT * FROM tasks WHERE id = ?').get(taskMatch[1]));
      }

      if (pathname === '/api/decisions' && method === 'GET') {
        return json(res, 200, { items: db.prepare('SELECT * FROM decisions WHERE deleted_at IS NULL ORDER BY created_at DESC').all() });
      }
      if (pathname === '/api/decisions' && method === 'POST') {
        const b = await readJson(req);
        const id = newId();
        const now = nowIso();
        const llm = await callLLM(db, {
          taskType: 'decision_analysis',
          systemPrompt: '你是理性的人生决策参谋，请对比方案优缺点、风险和成本。',
          userPrompt: `决策问题：${b.title}\n描述：${b.problem_description}\n备选方案：${JSON.stringify(b.options || [])}`,
        });
        db.prepare(`
          INSERT INTO decisions (id, title, problem_description, background, options_json, pros_cons_json, risk_analysis, cost_analysis, status, sync_version, device_id, created_at, updated_at)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'analyzing', ?, ?, ?, ?)
        `).run(
          id, b.title, b.problem_description || '', b.background || '', JSON.stringify(b.options || []),
          JSON.stringify({ ai_summary: llm.ok ? llm.text : '本地离线记录：建议列出各方案的长期收益与最坏情况成本。' }),
          b.risk_analysis || '', b.cost_analysis || '', mimiDb.nextSyncVersion(), mimiDb.getDeviceId(), now, now
        );
        return json(res, 201, db.prepare('SELECT * FROM decisions WHERE id = ?').get(id));
      }

      if (pathname === '/api/observer/insights' && method === 'GET') {
        return json(res, 200, { items: db.prepare('SELECT * FROM observer_insights ORDER BY created_at DESC LIMIT 50').all() });
      }
      if (pathname === '/api/observer/scan' && method === 'POST') {
        const created = await runProactiveObserver(db);
        return json(res, 200, { created_count: created.length, created });
      }

      if (pathname === '/api/automation/jobs' && method === 'GET') {
        const jobs = db.prepare('SELECT * FROM automation_jobs ORDER BY job_key ASC').all();
        const logs = db.prepare('SELECT * FROM automation_logs ORDER BY started_at DESC LIMIT 50').all();
        return json(res, 200, { jobs, logs });
      }
      const jobRunMatch = pathname.match(/^\/api\/automation\/jobs\/([^/]+)\/run$/);
      if (jobRunMatch && method === 'POST') {
        const result = await runAutomationJob(mimiDb, jobRunMatch[1]);
        return json(res, 200, result);
      }
      const jobToggleMatch = pathname.match(/^\/api\/automation\/jobs\/([^/]+)$/);
      if (jobToggleMatch && method === 'PATCH') {
        const b = await readJson(req);
        db.prepare('UPDATE automation_jobs SET enabled = COALESCE(?, enabled), schedule_cron = COALESCE(?, schedule_cron), updated_at = ? WHERE job_key = ?')
          .run(b.enabled !== undefined ? (b.enabled ? 1 : 0) : null, b.schedule_cron ?? null, nowIso(), jobToggleMatch[1]);
        return json(res, 200, db.prepare('SELECT * FROM automation_jobs WHERE job_key = ?').get(jobToggleMatch[1]));
      }

      // ======================== 9. SYNC, BACKUP & SETTINGS ========================
      if (pathname === '/api/sync/pairing-info' && method === 'GET') {
        const { pin, expires_at } = generatePairingPin();
        return json(res, 200, {
          device_id: mimiDb.getDeviceId(),
          device_name: mimiDb.getSetting('device_name'),
          ips: getLocalIPs(),
          port,
          pin,
          expires_at,
        });
      }

      if (pathname === '/api/sync/pair' && method === 'POST') {
        const b = await readJson(req);
        const result = pairDevice(mimiDb, b);
        return json(res, 200, result);
      }

      if (pathname === '/api/sync/delta' && method === 'POST') {
        const devId = req.headers['x-mimi-device-id'];
        const token = req.headers['x-mimi-sync-token'];
        const dev = authenticateSyncDevice(db, devId, token);
        if (!dev) return json(res, 401, { error: '设备未配对或同步令牌无效' });
        const b = await readJson(req);
        const result = processDeltaSync(mimiDb, dev.id, b);
        return json(res, 200, result);
      }

      const syncMediaUploadMatch = pathname.match(/^\/api\/sync\/media\/([^/]+)\/chunk$/);
      if (syncMediaUploadMatch && method === 'PUT') {
        const dev = authenticateSyncDevice(db, req.headers['x-mimi-device-id'], req.headers['x-mimi-sync-token']);
        if (!dev) return json(res, 401, { error: '未授权同步设备' });
        const range = req.headers['content-range'] || '';
        const m = range.match(/bytes (\d+)-(\d+)\/(\d+)/);
        const offset = m ? parseInt(m[1], 10) : 0;
        const total = m ? parseInt(m[3], 10) : 0;
        const buf = await readBody(req);
        const result = handleMediaChunkUpload(mimiDb, syncMediaUploadMatch[1], offset, total || buf.length, req.headers['x-media-sha256'], buf);
        return json(res, 200, result);
      }

      if (pathname === '/api/sync/status' && method === 'GET') {
        const devices = db.prepare('SELECT id, device_name, platform, last_ip, last_port, last_sync_at, last_sync_version, created_at FROM sync_devices').all();
        const logs = db.prepare('SELECT * FROM sync_logs ORDER BY started_at DESC LIMIT 30').all();
        const conflicts = db.prepare('SELECT * FROM record_conflicts WHERE resolved = 0').all();
        return json(res, 200, { devices, logs, conflicts });
      }

      const conflictResolveMatch = pathname.match(/^\/api\/sync\/conflicts\/([^/]+)\/resolve$/);
      if (conflictResolveMatch && method === 'POST') {
        const { choice } = await readJson(req);
        const c = db.prepare('SELECT * FROM record_conflicts WHERE id = ?').get(conflictResolveMatch[1]);
        if (!c) return json(res, 404, { error: '冲突记录不存在' });
        if (choice === 'keep_remote') {
          const remote = JSON.parse(c.remote_payload_json);
          const cols = db.prepare(`PRAGMA table_info(${c.table_name})`).all().map((col) => col.name);
          const keys = cols.filter((k) => k !== 'id' && remote[k] !== undefined);
          db.prepare(`UPDATE ${c.table_name} SET ${keys.map((k) => `${k} = ?`).join(', ')} WHERE id = ?`)
            .run(...keys.map((k) => remote[k]), c.record_id);
        }
        db.prepare('UPDATE record_conflicts SET resolved = 1, resolution_choice = ?, resolved_at = ? WHERE id = ?')
          .run(choice || 'keep_local', nowIso(), c.id);
        return json(res, 200, { resolved: true });
      }

      if (pathname === '/api/backup/export' && method === 'POST') {
        const { password } = await readJson(req);
        if (!password || password.length < 4) return json(res, 400, { error: '请设置至少 4 位的备份密码' });
        const bundle = exportAllData(db);
        const encrypted = createEncryptedBackup(bundle, password);
        mimiDb.setSetting('last_backup_at', nowIso());
        return json(res, 200, { filename: `mimi-archive-${nowIso().slice(0, 10)}.mimi-backup`, content: encrypted });
      }

      if (pathname === '/api/backup/restore' && method === 'POST') {
        const { password, content } = await readJson(req);
        const bundle = parseEncryptedBackup(content, password);
        restoreAllData(mimiDb, bundle);
        return json(res, 200, { restored: true, exported_at: bundle.exported_at });
      }

      if (pathname === '/api/settings' && method === 'GET') {
        const rows = db.prepare('SELECT key, value FROM app_settings').all();
        return json(res, 200, Object.fromEntries(rows.map((r) => [r.key, r.value])));
      }
      if (pathname === '/api/settings' && method === 'PUT') {
        const b = await readJson(req);
        for (const [k, v] of Object.entries(b)) {
          mimiDb.setSetting(k, v);
        }
        return json(res, 200, { ok: true });
      }

      // ======================== STATIC FRONTEND ========================
      if (!pathname.startsWith('/api/')) {
        if (fs.existsSync(DIST_DIR)) {
          let filePath = path.join(DIST_DIR, pathname === '/' ? 'index.html' : pathname);
          if (!fs.existsSync(filePath) || fs.statSync(filePath).isDirectory()) {
            filePath = path.join(DIST_DIR, 'index.html');
          }
          const ext = path.extname(filePath);
          const mimeMap = {
            '.html': 'text/html; charset=utf-8',
            '.js': 'application/javascript; charset=utf-8',
            '.css': 'text/css; charset=utf-8',
            '.svg': 'image/svg+xml',
            '.png': 'image/png',
            '.json': 'application/json',
          };
          res.writeHead(200, { 'Content-Type': mimeMap[ext] || 'application/octet-stream' });
          fs.createReadStream(filePath).pipe(res);
          return;
        }
      }

      return json(res, 404, { error: '接口不存在', path: pathname });
    } catch (err) {
      return json(res, 500, { error: err.message || '服务器内部错误' });
    }
  });

  const scheduler = startAutomationScheduler(mimiDb);

  return {
    server,
    mimiDb,
    start() {
      return new Promise((resolve) => {
        server.listen(port, '0.0.0.0', () => {
          resolve({ port: server.address().port });
        });
      });
    },
    stop() {
      clearInterval(scheduler);
      return new Promise((resolve) => {
        server.close(() => {
          mimiDb.close();
          resolve();
        });
      });
    },
  };
}

// Run directly when executed as main entry
const isMain = process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isMain) {
  const port = parseInt(process.env.MIMI_PORT || '19527', 10);
  const app = createMimiServer({ port });
  app.start().then(({ port: actualPort }) => {
    console.log(`Mimi AI Life Archive local server running at http://127.0.0.1:${actualPort}`);
  });
}

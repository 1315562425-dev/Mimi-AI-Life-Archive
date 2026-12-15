import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { newId, nowIso, sha256Buffer } from './db.mjs';

export const SYNCABLE_TABLES = [
  'records',
  'media_assets',
  'people',
  'health_metrics',
  'health_goals',
  'finance_accounts',
  'finance_transactions',
  'finance_budgets',
  'assets',
  'trips',
  'trip_items',
  'documents',
  'goals',
  'habits',
  'habit_logs',
  'tasks',
  'decisions',
];

let activePin = null;
let activePinExpiresAt = 0;

export function generatePairingPin() {
  activePin = String(crypto.randomInt(100000, 999999));
  activePinExpiresAt = Date.now() + 10 * 60 * 1000;
  return { pin: activePin, expires_at: new Date(activePinExpiresAt).toISOString() };
}

export function verifyPairingPin(pin) {
  if (!activePin || Date.now() > activePinExpiresAt) return false;
  return String(pin) === activePin;
}

export function hashToken(token) {
  return crypto.createHash('sha256').update(token).digest('hex');
}

export function authenticateSyncDevice(db, deviceId, token) {
  if (!deviceId || !token) return null;
  const device = db.prepare('SELECT * FROM sync_devices WHERE id = ?').get(deviceId);
  if (!device) return null;
  if (device.pairing_token_hash !== hashToken(token)) return null;
  return device;
}

export function pairDevice(mimiDb, { device_id, device_name, platform, pin, ip, port }) {
  const db = mimiDb.db;
  if (!verifyPairingPin(pin)) {
    throw new Error('配对码无效或已过期，请在 Windows 端重新生成');
  }
  const token = crypto.randomBytes(32).toString('hex');
  const tokenHash = hashToken(token);
  const now = nowIso();
  const id = device_id || newId();

  db.prepare(`
    INSERT INTO sync_devices (id, device_name, platform, pairing_token_hash, last_ip, last_port, last_sync_at, last_sync_version, created_at)
    VALUES (?, ?, ?, ?, ?, ?, NULL, 0, ?)
    ON CONFLICT(id) DO UPDATE SET
      device_name = excluded.device_name,
      pairing_token_hash = excluded.pairing_token_hash,
      last_ip = excluded.last_ip,
      last_port = excluded.last_port
  `).run(id, device_name || 'iPhone', platform || 'ios', tokenHash, ip || '', port || 0, now);

  activePin = null;
  return {
    paired_device_id: id,
    host_device_id: mimiDb.getDeviceId(),
    host_device_name: mimiDb.getSetting('device_name'),
    sync_token: token,
  };
}

export function processDeltaSync(mimiDb, remoteDeviceId, { since_sync_version = 0, changes = [] }) {
  const db = mimiDb.db;
  const startedAt = nowIso();
  let pushed = 0;
  let pulled = 0;
  let conflicts = 0;

  const device = db.prepare('SELECT * FROM sync_devices WHERE id = ?').get(remoteDeviceId);
  const lastRemoteSyncVer = device ? device.last_sync_version : 0;

  db.exec('BEGIN IMMEDIATE');
  try {
    for (const ch of changes) {
      if (!SYNCABLE_TABLES.includes(ch.table_name)) continue;
      const cols = db.prepare(`PRAGMA table_info(${ch.table_name})`).all().map((c) => c.name);
      const existing = db.prepare(`SELECT * FROM ${ch.table_name} WHERE id = ?`).get(ch.record_id);

      if (!existing) {
        const keys = cols.filter((k) => ch.payload[k] !== undefined);
        const placeholders = keys.map(() => '?').join(', ');
        const values = keys.map((k) => ch.payload[k]);
        db.prepare(`INSERT INTO ${ch.table_name} (${keys.join(', ')}) VALUES (${placeholders})`).run(...values);
        if (ch.table_name === 'records') mimiDb.syncFtsForRecord(ch.payload);
        pushed++;
      } else {
        const localChangedSinceSync = existing.sync_version > lastRemoteSyncVer;
        const sameData = existing.checksum && ch.checksum && existing.checksum === ch.checksum;
        if (sameData) continue;

        if (localChangedSinceSync && existing.updated_at !== ch.payload.updated_at) {
          // Conflict detected! Record in record_conflicts
          db.prepare(`
            INSERT INTO record_conflicts (id, table_name, record_id, local_payload_json, remote_payload_json, resolved, created_at)
            VALUES (?, ?, ?, ?, ?, 0, ?)
          `).run(newId(), ch.table_name, ch.record_id, JSON.stringify(existing), JSON.stringify(ch.payload), nowIso());
          conflicts++;
        } else {
          const keys = cols.filter((k) => k !== 'id' && ch.payload[k] !== undefined);
          const setSql = keys.map((k) => `${k} = ?`).join(', ');
          const values = keys.map((k) => ch.payload[k]);
          db.prepare(`UPDATE ${ch.table_name} SET ${setSql} WHERE id = ?`).run(...values, ch.record_id);
          if (ch.table_name === 'records') mimiDb.syncFtsForRecord(ch.payload);
          pushed++;
        }
      }
    }

    // Collect changes to send back to remote
    const outbound = [];
    let maxVersion = since_sync_version;
    for (const table of SYNCABLE_TABLES) {
      const rows = db.prepare(`SELECT * FROM ${table} WHERE sync_version > ?`).all(since_sync_version);
      for (const row of rows) {
        outbound.push({
          table_name: table,
          record_id: row.id,
          sync_version: row.sync_version,
          updated_at: row.updated_at || row.created_at,
          checksum: row.checksum || '',
          payload: row,
        });
        if (row.sync_version > maxVersion) maxVersion = row.sync_version;
        pulled++;
      }
    }

    const finishedAt = nowIso();
    db.prepare(`UPDATE sync_devices SET last_sync_at = ?, last_sync_version = ? WHERE id = ?`).run(
      finishedAt,
      maxVersion,
      remoteDeviceId
    );
    db.prepare(`
      INSERT INTO sync_logs (id, device_id, direction, records_pushed, records_pulled, media_transferred, conflicts_count, status, error_message, started_at, finished_at)
      VALUES (?, ?, 'bidirectional', ?, ?, 0, ?, 'success', '', ?, ?)
    `).run(newId(), remoteDeviceId, pushed, pulled, conflicts, startedAt, finishedAt);

    db.exec('COMMIT');
    return { server_sync_version: maxVersion, changes: outbound, pushed, pulled, conflicts };
  } catch (err) {
    db.exec('ROLLBACK');
    throw err;
  }
}

export function handleMediaChunkUpload(mimiDb, mediaId, offset, totalSize, expectedSha256, chunkBuf) {
  const partPath = path.join(mimiDb.mediaDir, `${mediaId}.part`);
  const fd = fs.openSync(partPath, 'a+');
  try {
    fs.writeSync(fd, chunkBuf, 0, chunkBuf.length, offset);
  } finally {
    fs.closeSync(fd);
  }
  const currentSize = fs.statSync(partPath).size;
  if (currentSize >= totalSize) {
    const fullBuf = fs.readFileSync(partPath);
    const actualSha = sha256Buffer(fullBuf);
    if (expectedSha256 && actualSha !== expectedSha256) {
      fs.unlinkSync(partPath);
      throw new Error('媒体文件 SHA-256 校验失败');
    }
    const asset = mimiDb.db.prepare('SELECT file_name FROM media_assets WHERE id = ?').get(mediaId);
    const ext = asset ? path.extname(asset.file_name) : '';
    const finalPath = path.join(mimiDb.mediaDir, `${mediaId}${ext}`);
    fs.renameSync(partPath, finalPath);
    return { completed: true, uploaded_bytes: currentSize, sha256: actualSha, local_path: finalPath };
  }
  return { completed: false, uploaded_bytes: currentSize };
}

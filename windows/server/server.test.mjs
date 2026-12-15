import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createMimiServer } from './server.mjs';

test('Mimi AI Life Archive - Full Phase 1-5 Backend Integration', async () => {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'mimi-test-'));
  const app = createMimiServer({
    dbPath: path.join(tmpDir, 'test.db'),
    mediaDir: path.join(tmpDir, 'media'),
    port: 0,
  });
  const { port } = await app.start();
  const base = `http://127.0.0.1:${port}`;

  const api = async (p, opts = {}) => {
    const res = await fetch(`${base}${p}`, {
      headers: { 'Content-Type': 'application/json', ...(opts.headers || {}) },
      ...opts,
    });
    const data = await res.json();
    return { status: res.status, data };
  };

  try {
    // 1. Healthz
    const hz = await api('/api/healthz');
    assert.equal(hz.status, 200);
    assert.equal(hz.data.ok, true);

    // 2. Records CRUD + Version History + Soft Delete + Restore + FTS5 Search
    const created = await api('/api/records', {
      method: 'POST',
      body: JSON.stringify({
        record_type: 'mood',
        title: '西湖晨跑',
        content: '今天在西湖边跑步五公里，心情特别舒畅。',
        location_name: '杭州西湖',
        category: '健康',
        tags: ['跑步', '西湖'],
        mood: '开心',
        mood_score: 9,
      }),
    });
    assert.equal(created.status, 201);
    const recId = created.data.id;

    const updated = await api(`/api/records/${recId}`, {
      method: 'PUT',
      body: JSON.stringify({ content: '今天在西湖边跑步六公里，状态极佳。' }),
    });
    assert.equal(updated.status, 200);
    assert.equal(updated.data.version, 2);

    const detail = await api(`/api/records/${recId}`);
    assert.equal(detail.data.versions.length, 2);

    const search = await api('/api/search?q=' + encodeURIComponent('西湖'));
    assert.equal(search.data.records.length, 1);

    // Soft delete & restore
    await api(`/api/records/${recId}`, { method: 'DELETE' });
    const afterDel = await api('/api/records');
    assert.equal(afterDel.data.items.length, 0);
    const bin = await api('/api/records?deleted=1');
    assert.equal(bin.data.items.length, 1);
    await api(`/api/records/${recId}/restore`, { method: 'POST' });
    const afterRestore = await api('/api/records');
    assert.equal(afterRestore.data.items.length, 1);

    // 3. Private encrypted record
    const priv = await api('/api/records', {
      method: 'POST',
      body: JSON.stringify({
        title: '私密日记',
        content: '银行卡密码提示',
        is_private: true,
        private_passphrase: 'secret-pass-123',
      }),
    });
    assert.equal(priv.data.title, '[私密记录]');
    const badUnlock = await api(`/api/records/${priv.data.id}/unlock`, {
      method: 'POST',
      body: JSON.stringify({ passphrase: 'wrong' }),
    });
    assert.equal(badUnlock.status, 403);
    const goodUnlock = await api(`/api/records/${priv.data.id}/unlock`, {
      method: 'POST',
      body: JSON.stringify({ passphrase: 'secret-pass-123' }),
    });
    assert.equal(goodUnlock.data.content, '银行卡密码提示');

    // 4. Media Upload & Duplicate Detection
    const sampleB64 = Buffer.from('hello-mimi-photo-bytes').toString('base64');
    const m1 = await api('/api/media/upload', {
      method: 'POST',
      body: JSON.stringify({ record_id: recId, media_type: 'photo', file_name: 'a.jpg', mime_type: 'image/jpeg', base64: sampleB64 }),
    });
    assert.equal(m1.status, 201);
    assert.equal(m1.data.is_duplicate_of, null);

    const m2 = await api('/api/media/upload', {
      method: 'POST',
      body: JSON.stringify({ media_type: 'photo', file_name: 'b.jpg', mime_type: 'image/jpeg', base64: sampleB64 }),
    });
    assert.equal(m2.data.is_duplicate_of, m1.data.id);

    // 5. Phase 2 Centers: Health, People, Finance, Assets, Travel, Documents
    await api('/api/health/metrics', { method: 'POST', body: JSON.stringify({ metric_type: 'weight', value_num: 68.5, unit: 'kg' }) });
    await api('/api/people', { method: 'POST', body: JSON.stringify({ name: '妈妈', relationship: '父母', is_family: true, birthday: '1968-12-20' }) });
    const acc = await api('/api/finance/accounts', { method: 'POST', body: JSON.stringify({ name: '招商银行', account_type: 'bank', balance: 10000 }) });
    await api('/api/finance/transactions', { method: 'POST', body: JSON.stringify({ account_id: acc.data.id, tx_type: 'expense', amount: 250, category: '餐饮' }) });
    const fin = await api('/api/finance/summary');
    assert.equal(fin.data.accounts[0].balance, 9750);

    await api('/api/assets', { method: 'POST', body: JSON.stringify({ name: 'iPhone 13 Pro Max', category: 'electronics', purchase_price: 8999 }) });
    await api('/api/trips', { method: 'POST', body: JSON.stringify({ title: '云南大理之旅', destination: '大理', total_cost: 4200 }) });
    await api('/api/documents', { method: 'POST', body: JSON.stringify({ title: '身份证扫描件', doc_category: 'identity' }) });

    // 6. Phase 3 AI Brain (Auto-organize separate from original, Q&A, Memories)
    const org = await api(`/api/ai/organize/${recId}`, { method: 'POST' });
    assert.equal(org.status, 201);
    const recAfterOrg = await api(`/api/records/${recId}`);
    assert.equal(recAfterOrg.data.record.content, '今天在西湖边跑步六公里，状态极佳。'); // Untouched!
    assert.equal(recAfterOrg.data.annotations.length, 1);

    const qa = await api('/api/ai/qa', { method: 'POST', body: JSON.stringify({ question: '我最近在西湖做了什么？' }) });
    assert.equal(qa.status, 201);
    assert.ok(qa.data.answer.includes('西湖') || qa.data.cited_record_ids_json.includes(recId));

    // 7. Phase 4 Museum & Documentary
    const doc = await api('/api/museum/documentaries', {
      method: 'POST',
      body: JSON.stringify({ title: '2026 年度回忆', period_start: '2026-01-01', period_end: '2026-12-31' }),
    });
    assert.equal(doc.status, 201);

    // 8. Phase 5 Life Butler (Goals, Habits, Tasks, Decisions, Observer, Automation)
    const goal = await api('/api/goals', { method: 'POST', body: JSON.stringify({ title: '全年跑步 500 公里', horizon: 'yearly' }) });
    await api(`/api/goals/${goal.data.id}`, { method: 'PATCH', body: JSON.stringify({ progress_pct: 45 }) });
    const habit = await api('/api/habits', { method: 'POST', body: JSON.stringify({ title: '早睡早起' }) });
    const checked = await api(`/api/habits/${habit.data.id}/checkin`, { method: 'POST' });
    assert.equal(checked.data.current_streak, 1);
    await api('/api/tasks', { method: 'POST', body: JSON.stringify({ title: '整理旅行照片', priority: 'high' }) });
    await api('/api/decisions', { method: 'POST', body: JSON.stringify({ title: '是否更换工作', problem_description: '对比现有岗位与新机会', options: ['留下', '跳槽'] }) });

    const obs = await api('/api/observer/scan', { method: 'POST' });
    assert.ok(obs.data.created_count >= 1);
    const integrity = await api('/api/automation/jobs/integrity_check/run', { method: 'POST' });
    assert.equal(integrity.data.status, 'success');

    // 9. LAN Sync Pairing & Delta Sync
    const pairInfo = await api('/api/sync/pairing-info');
    const paired = await api('/api/sync/pair', {
      method: 'POST',
      body: JSON.stringify({
        device_id: 'iphone-test-001',
        device_name: 'Mimi iPhone 13 Pro Max',
        platform: 'ios',
        pin: pairInfo.data.pin,
      }),
    });
    assert.ok(paired.data.sync_token);

    const delta = await api('/api/sync/delta', {
      method: 'POST',
      headers: {
        'X-Mimi-Device-Id': 'iphone-test-001',
        'X-Mimi-Sync-Token': paired.data.sync_token,
      },
      body: JSON.stringify({ since_sync_version: 0, changes: [] }),
    });
    assert.equal(delta.status, 200);
    assert.ok(delta.data.changes.length >= 1);

    // 10. Encrypted Backup & Restore
    const exp = await api('/api/backup/export', { method: 'POST', body: JSON.stringify({ password: 'backup-pw-999' }) });
    assert.equal(exp.status, 200);
    assert.ok(exp.data.content.includes('"v":1'));

    const badRestore = await api('/api/backup/restore', {
      method: 'POST',
      body: JSON.stringify({ password: 'wrong-pw', content: exp.data.content }),
    });
    assert.equal(badRestore.status, 500);

    const goodRestore = await api('/api/backup/restore', {
      method: 'POST',
      body: JSON.stringify({ password: 'backup-pw-999', content: exp.data.content }),
    });
    assert.equal(goodRestore.data.restored, true);
  } finally {
    await app.stop();
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});

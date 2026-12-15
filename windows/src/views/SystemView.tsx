import React, { useEffect, useState } from 'react';
import { api } from '../api/client';
import { EmptyState, ErrorBanner } from '../components/Common';

export function SystemView({ theme, onToggleTheme }: { theme: string; onToggleTheme: () => void }) {
  const [pairing, setPairing] = useState<{ ips: string[]; port: number; pin: string; device_name: string } | null>(null);
  const [syncStatus, setSyncStatus] = useState<{
    devices: Array<{ id: string; device_name: string; platform: string; last_sync_at: string | null }>;
    logs: Array<{ id: string; records_pushed: number; records_pulled: number; conflicts_count: number; status: string; started_at: string }>;
    conflicts: Array<{ id: string; table_name: string; record_id: string }>;
  }>({ devices: [], logs: [], conflicts: [] });
  const [deleted, setDeleted] = useState<Array<{ id: string; title: string; occurred_at: string }>>([]);
  const [backupPw, setBackupPw] = useState('');
  const [restorePw, setRestorePw] = useState('');
  const [msg, setMsg] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  const load = async () => {
    try {
      const [s, del] = await Promise.all([
        api<typeof syncStatus>('/api/sync/status'),
        api<{ items: typeof deleted }>('/api/records?deleted=1'),
      ]);
      setSyncStatus(s);
      setDeleted(del.items);
    } catch (e: unknown) {
      setError((e as Error).message);
    }
  };

  useEffect(() => { load(); }, []);

  const exportBackup = async () => {
    try {
      const res = await api<{ filename: string; content: string }>('/api/backup/export', {
        method: 'POST',
        body: JSON.stringify({ password: backupPw }),
      });
      const blob = new Blob([res.content], { type: 'application/json' });
      const a = document.createElement('a');
      a.href = URL.createObjectURL(blob);
      a.download = res.filename;
      a.click();
      setMsg(`已导出加密备份：${res.filename}`);
    } catch (e: unknown) {
      setError((e as Error).message);
    }
  };

  const restoreBackup = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    const text = await file.text();
    try {
      await api('/api/backup/restore', { method: 'POST', body: JSON.stringify({ password: restorePw, content: text }) });
      setMsg('加密备份恢复成功！');
      load();
    } catch (err: unknown) {
      setError((err as Error).message);
    }
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18 }}>
      <ErrorBanner message={error} onClose={() => setError(null)} />
      {msg && <div className="card" style={{ background: 'var(--accent-soft)', color: 'var(--accent)' }}>{msg}</div>}

      <div className="grid-2">
        <div className="card">
          <div className="card-title">
            <span>局域网双端同步 (iPhone ↔ Windows)</span>
            <button className="btn btn-primary" onClick={async () => setPairing(await api('/api/sync/pairing-info'))}>生成 iPhone 配对码</button>
          </div>
          {pairing && (
            <div style={{ background: 'var(--accent-soft)', padding: 12, borderRadius: 10, marginBottom: 12 }}>
              <div><strong>配对 PIN 码：</strong><span style={{ fontSize: 20, fontWeight: 700 }}>{pairing.pin}</span></div>
              <div style={{ fontSize: 12.5 }}>局域网地址：{pairing.ips.join(' / ') || '127.0.0.1'} : {pairing.port}</div>
            </div>
          )}
          <div style={{ fontSize: 13, fontWeight: 600, marginBottom: 6 }}>已配对设备 ({syncStatus.devices.length})</div>
          {syncStatus.devices.map((d) => (
            <div key={d.id} className="list-row">
              <span>{d.device_name} ({d.platform})</span>
              <span style={{ fontSize: 12, color: 'var(--text-muted)' }}>{d.last_sync_at || '尚未同步'}</span>
            </div>
          ))}
          {syncStatus.conflicts.length > 0 && (
            <div style={{ marginTop: 10 }}>
              <strong>待解决同步冲突 ({syncStatus.conflicts.length})</strong>
              {syncStatus.conflicts.map((c) => (
                <div key={c.id} className="list-row">
                  <span>{c.table_name} · {c.record_id.slice(0, 8)}</span>
                  <div style={{ display: 'flex', gap: 6 }}>
                    <button className="btn" onClick={async () => { await api(`/api/sync/conflicts/${c.id}/resolve`, { method: 'POST', body: JSON.stringify({ choice: 'keep_local' }) }); load(); }}>保留本地</button>
                    <button className="btn" onClick={async () => { await api(`/api/sync/conflicts/${c.id}/resolve`, { method: 'POST', body: JSON.stringify({ choice: 'keep_remote' }) }); load(); }}>保留远端</button>
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>

        <div className="card">
          <div className="card-title">
            <span>加密备份与恢复 (.mimi-backup)</span>
            <button className="btn" onClick={onToggleTheme}>切换主题 ({theme === 'dark' ? '深色' : '浅色'})</button>
          </div>
          <div style={{ display: 'flex', gap: 8, marginBottom: 12 }}>
            <input className="input" type="password" placeholder="设置导出加密密码 (至少4位)" value={backupPw} onChange={(e) => setBackupPw(e.target.value)} />
            <button className="btn btn-primary" onClick={exportBackup}>导出加密备份</button>
          </div>
          <div style={{ display: 'flex', gap: 8, alignItems: 'center' }}>
            <input className="input" type="password" placeholder="输入备份密码以恢复" value={restorePw} onChange={(e) => setRestorePw(e.target.value)} />
            <label className="btn" style={{ cursor: 'pointer', whiteSpace: 'nowrap' }}>
              选择备份恢复
              <input type="file" hidden accept=".mimi-backup" onChange={restoreBackup} />
            </label>
          </div>
        </div>
      </div>

      <div className="card">
        <div className="card-title"><span>回收站 ({deleted.length})</span></div>
        {deleted.length === 0 ? <EmptyState text="回收站为空" /> : deleted.map((r) => (
          <div key={r.id} className="list-row">
            <span>{r.title || '无标题记录'} ({r.occurred_at.slice(0, 10)})</span>
            <div style={{ display: 'flex', gap: 6 }}>
              <button className="btn btn-primary" onClick={async () => { await api(`/api/records/${r.id}/restore`, { method: 'POST' }); load(); }}>恢复</button>
              <button className="btn btn-danger" onClick={async () => { await api(`/api/records/${r.id}?permanent=1`, { method: 'DELETE' }); load(); }}>彻底删除</button>
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}

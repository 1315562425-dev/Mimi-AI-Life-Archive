import React, { useEffect, useState } from 'react';
import { api, RECORD_TYPES } from '../api/client';
import { addOfflineRecord, getCachedRecords, saveCachedRecords } from '../api/localStore';
import { EmptyState, ErrorBanner } from '../components/Common';

interface RecordItem {
  id: string;
  record_type: string;
  title: string;
  content: string;
  occurred_at: string;
  location_name: string;
  tags_json: string;
  category: string;
  mood: string;
  is_favorite: number;
  is_private: number;
  version: number;
}

export function RecordsView() {
  const [records, setRecords] = useState<RecordItem[]>(() => getCachedRecords() as RecordItem[]);
  const [selected, setSelected] = useState<{
    record: RecordItem;
    annotations: Array<{ id: string; summary: string; generated_title: string; suggested_category: string; suggested_tags_json: string; model_name: string }>;
    versions: Array<{ id: string; version: number; created_at: string }>;
  } | null>(null);
  const [filterType, setFilterType] = useState('');
  const [filterQ, setFilterQ] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [unlockPass, setUnlockPass] = useState('');
  const [unlockedText, setUnlockedText] = useState<string | null>(null);

  // Form state
  const [form, setForm] = useState({
    record_type: 'text',
    title: '',
    content: '',
    location_name: '',
    category: '日常',
    tags: '',
    mood: '',
    is_private: false,
    private_passphrase: '',
  });
  const [editingId, setEditingId] = useState<string | null>(null);

  const load = () => {
    const params = new URLSearchParams();
    if (filterType) params.set('type', filterType);
    if (filterQ) params.set('q', filterQ);
    api<{ items: RecordItem[] }>(`/api/records?${params.toString()}`)
      .then((d) => {
        setRecords(d.items);
        if (!filterType && !filterQ) saveCachedRecords(d.items);
      })
      .catch((e) => {
        setError(e.message);
      });
  };

  useEffect(() => { load(); }, [filterType]);

  const openDetail = async (id: string) => {
    try {
      setUnlockedText(null);
      const d = await api<typeof selected>(`/api/records/${id}`);
      setSelected(d);
    } catch (e: unknown) {
      setError((e as Error).message);
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    try {
      const payload = {
        ...form,
        tags: form.tags.split(/[,，\s]+/).filter(Boolean),
      };
      if (editingId) {
        await api(`/api/records/${editingId}`, { method: 'PUT', body: JSON.stringify(payload) });
        setEditingId(null);
      } else {
        try {
          await api('/api/records', { method: 'POST', body: JSON.stringify(payload) });
        } catch {
          const localRec = addOfflineRecord(payload);
          setRecords((prev) => [localRec as RecordItem, ...prev]);
        }
      }
      setForm({ record_type: 'text', title: '', content: '', location_name: '', category: '日常', tags: '', mood: '', is_private: false, private_passphrase: '' });
      load();
    } catch (err: unknown) {
      setError((err as Error).message);
    }
  };

  const handleOrganize = async (id: string) => {
    try {
      await api(`/api/ai/organize/${id}`, { method: 'POST' });
      openDetail(id);
    } catch (err: unknown) {
      setError((err as Error).message);
    }
  };

  const handleDelete = async (id: string) => {
    try {
      await api(`/api/records/${id}`, { method: 'DELETE' });
      if (selected?.record.id === id) setSelected(null);
      load();
    } catch (err: unknown) {
      setError((err as Error).message);
    }
  };

  const handleToggleFav = async (r: RecordItem) => {
    await api(`/api/records/${r.id}`, { method: 'PUT', body: JSON.stringify({ is_favorite: !r.is_favorite }) });
    load();
  };

  const handleUnlock = async (id: string) => {
    try {
      const res = await api<{ title: string; content: string }>(`/api/records/${id}/unlock`, {
        method: 'POST',
        body: JSON.stringify({ passphrase: unlockPass }),
      });
      setUnlockedText(`${res.title}\n${res.content}`);
    } catch (err: unknown) {
      setError((err as Error).message);
    }
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18 }}>
      <ErrorBanner message={error} onClose={() => setError(null)} />

      <div className="grid-2" style={{ alignItems: 'start' }}>
        <div className="card">
          <div className="card-title">
            <span>{editingId ? '编辑记录' : '全能记录中心 · 新增记录'}</span>
            {editingId && <button className="btn" onClick={() => setEditingId(null)}>取消编辑</button>}
          </div>
          <form onSubmit={handleSubmit} style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
            <div className="grid-2">
              <select className="select" value={form.record_type} onChange={(e) => setForm({ ...form, record_type: e.target.value })}>
                {RECORD_TYPES.map((t) => <option key={t.value} value={t.value}>{t.label}</option>)}
              </select>
              <input className="input" placeholder="分类 (如 日常/工作/家庭)" value={form.category} onChange={(e) => setForm({ ...form, category: e.target.value })} />
            </div>
            <input className="input" placeholder="标题" value={form.title} onChange={(e) => setForm({ ...form, title: e.target.value })} />
            <textarea className="textarea" placeholder="记录内容..." value={form.content} onChange={(e) => setForm({ ...form, content: e.target.value })} required />
            <div className="grid-3">
              <input className="input" placeholder="地点" value={form.location_name} onChange={(e) => setForm({ ...form, location_name: e.target.value })} />
              <input className="input" placeholder="心情" value={form.mood} onChange={(e) => setForm({ ...form, mood: e.target.value })} />
              <input className="input" placeholder="标签 (逗号分隔)" value={form.tags} onChange={(e) => setForm({ ...form, tags: e.target.value })} />
            </div>
            {!editingId && (
              <div style={{ display: 'flex', gap: 10, alignItems: 'center' }}>
                <label style={{ fontSize: 13, display: 'flex', alignItems: 'center', gap: 6 }}>
                  <input type="checkbox" checked={form.is_private} onChange={(e) => setForm({ ...form, is_private: e.target.checked })} />
                  设为私密加密记录
                </label>
                {form.is_private && (
                  <input className="input" type="password" placeholder="设置私密解锁密码" value={form.private_passphrase} onChange={(e) => setForm({ ...form, private_passphrase: e.target.value })} required />
                )}
              </div>
            )}
            <button type="submit" className="btn btn-primary">{editingId ? '保存新版本' : '保存记录'}</button>
          </form>
        </div>

        <div className="card">
          <div className="card-title"><span>人生时间轴与详情</span></div>
          {!selected ? (
            <EmptyState text="点击左侧或下方列表中的任意记录查看详情、历史版本与 AI 整理建议。" />
          ) : (
            <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                <h3 style={{ margin: 0 }}>{selected.record.title || '无标题'}</h3>
                <span className="badge">v{selected.record.version}</span>
              </div>
              <div style={{ fontSize: 12.5, color: 'var(--text-muted)' }}>
                {selected.record.occurred_at} · {selected.record.location_name || '无地点'} · {selected.record.category}
              </div>
              <div style={{ whiteSpace: 'pre-wrap', background: 'var(--bg)', padding: 12, borderRadius: 10, fontSize: 14 }}>
                {unlockedText || selected.record.content}
              </div>

              {selected.record.is_private === 1 && !unlockedText && (
                <div style={{ display: 'flex', gap: 8 }}>
                  <input className="input" type="password" placeholder="输入私密密码解锁" value={unlockPass} onChange={(e) => setUnlockPass(e.target.value)} />
                  <button className="btn btn-primary" onClick={() => handleUnlock(selected.record.id)}>解锁</button>
                </div>
              )}

              <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
                <button className="btn btn-primary" onClick={() => handleOrganize(selected.record.id)}>AI 自动整理 (不改原文)</button>
                <button className="btn" onClick={() => {
                  setEditingId(selected.record.id);
                  setForm({
                    record_type: selected.record.record_type,
                    title: selected.record.title,
                    content: selected.record.content,
                    location_name: selected.record.location_name,
                    category: selected.record.category,
                    tags: JSON.parse(selected.record.tags_json || '[]').join(', '),
                    mood: selected.record.mood,
                    is_private: false,
                    private_passphrase: '',
                  });
                }}>编辑</button>
                <button className="btn btn-danger" onClick={() => handleDelete(selected.record.id)}>移入回收站</button>
              </div>

              {selected.annotations.length > 0 && (
                <div style={{ borderTop: '1px solid var(--border)', paddingTop: 10 }}>
                  <div style={{ fontSize: 13, fontWeight: 600, marginBottom: 6 }}>AI 整理结果（独立保存）</div>
                  {selected.annotations.map((a) => (
                    <div key={a.id} style={{ background: 'var(--accent-soft)', padding: 10, borderRadius: 10, fontSize: 13, marginBottom: 6 }}>
                      <div><strong>建议标题：</strong>{a.generated_title} | <strong>分类：</strong>{a.suggested_category}</div>
                      <div><strong>摘要：</strong>{a.summary}</div>
                      <div style={{ fontSize: 11.5, color: 'var(--text-muted)', marginTop: 4 }}>模型：{a.model_name}</div>
                    </div>
                  ))}
                </div>
              )}

              <div style={{ fontSize: 12, color: 'var(--text-muted)' }}>
                历史版本：{selected.versions.map((v) => `v${v.version}`).join(' → ')}
              </div>
            </div>
          )}
        </div>
      </div>

      <div className="card">
        <div className="card-title">
          <span>全部记录 ({records.length})</span>
          <div style={{ display: 'flex', gap: 8 }}>
            <select className="select" style={{ width: 150 }} value={filterType} onChange={(e) => setFilterType(e.target.value)}>
              <option value="">全部类型</option>
              {RECORD_TYPES.map((t) => <option key={t.value} value={t.value}>{t.label}</option>)}
            </select>
            <input className="input" style={{ width: 200 }} placeholder="筛选关键词..." value={filterQ} onChange={(e) => setFilterQ(e.target.value)} onKeyDown={(e) => e.key === 'Enter' && load()} />
            <button className="btn" onClick={load}>筛选</button>
          </div>
        </div>
        {records.length === 0 ? (
          <EmptyState text="暂无符合条件的记录。" />
        ) : (
          records.map((r) => (
            <div key={r.id} className="list-row">
              <div style={{ cursor: 'pointer', flex: 1 }} onClick={() => openDetail(r.id)}>
                <div style={{ fontWeight: 600 }}>
                  {r.is_favorite ? '★ ' : ''}{r.title || '无标题'} <span className="badge">{r.record_type}</span> <span className="badge badge-accent">{r.category}</span>
                </div>
                <div style={{ fontSize: 13, color: 'var(--text-muted)', marginTop: 3 }}>{r.content.slice(0, 120)}</div>
              </div>
              <div style={{ display: 'flex', gap: 6, alignItems: 'center' }}>
                <span style={{ fontSize: 12, color: 'var(--text-muted)' }}>{r.occurred_at.slice(0, 16).replace('T', ' ')}</span>
                <button className="btn" onClick={() => handleToggleFav(r)}>{r.is_favorite ? '取消收藏' : '收藏'}</button>
              </div>
            </div>
          ))
        )}
      </div>
    </div>
  );
}

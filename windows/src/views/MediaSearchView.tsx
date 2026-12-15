import React, { useEffect, useState } from 'react';
import { api, API_BASE } from '../api/client';
import { EmptyState, ErrorBanner } from '../components/Common';

interface MediaItem {
  id: string;
  media_type: string;
  file_name: string;
  mime_type: string;
  file_size: number;
  sha256: string;
  is_duplicate_of: string | null;
  created_at: string;
}

export function MediaSearchView() {
  const [media, setMedia] = useState<MediaItem[]>([]);
  const [mediaType, setMediaType] = useState('');
  const [searchQ, setSearchQ] = useState('');
  const [searchRes, setSearchRes] = useState<{
    records: Array<{ id: string; title: string; content: string; occurred_at: string }>;
    people: Array<{ id: string; name: string; relationship: string }>;
    documents: Array<{ id: string; title: string; doc_category: string }>;
    assets: Array<{ id: string; name: string; category: string }>;
  } | null>(null);
  const [error, setError] = useState<string | null>(null);

  const loadMedia = () => {
    const q = mediaType ? `?type=${mediaType}` : '';
    api<{ items: MediaItem[] }>(`/api/media${q}`)
      .then((d) => setMedia(d.items))
      .catch((e) => setError(e.message));
  };

  useEffect(() => { loadMedia(); }, [mediaType]);

  const handleUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    const reader = new FileReader();
    reader.onload = async () => {
      try {
        const b64 = (reader.result as string).split(',')[1] || '';
        const mType = file.type.startsWith('image/') ? 'photo' : file.type.startsWith('video/') ? 'video' : file.type.startsWith('audio/') ? 'voice' : 'file';
        await api('/api/media/upload', {
          method: 'POST',
          body: JSON.stringify({ file_name: file.name, mime_type: file.type || 'application/octet-stream', media_type: mType, base64: b64 }),
        });
        loadMedia();
      } catch (err: unknown) {
        setError((err as Error).message);
      }
    };
    reader.readAsDataURL(file);
  };

  const runSearch = async () => {
    if (!searchQ.trim()) return;
    try {
      const res = await api<typeof searchRes>(`/api/search?q=${encodeURIComponent(searchQ)}`);
      setSearchRes(res);
    } catch (err: unknown) {
      setError((err as Error).message);
    }
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18 }}>
      <ErrorBanner message={error} onClose={() => setError(null)} />

      <div className="card">
        <div className="card-title"><span>全局全文检索 (FTS5 跨档案搜索)</span></div>
        <div style={{ display: 'flex', gap: 10 }}>
          <input className="input" placeholder="输入关键词搜索记录、人物、证件文件、物品资产..." value={searchQ} onChange={(e) => setSearchQ(e.target.value)} onKeyDown={(e) => e.key === 'Enter' && runSearch()} />
          <button className="btn btn-primary" onClick={runSearch}>搜索</button>
        </div>
        {searchRes && (
          <div style={{ marginTop: 14, display: 'grid', gridTemplateColumns: 'repeat(2, 1fr)', gap: 12 }}>
            <div>
              <strong>记录 ({searchRes.records.length})</strong>
              {searchRes.records.map((r) => (
                <div key={r.id} style={{ fontSize: 13, padding: '4px 0' }}>• {r.title || '无标题'} ({r.occurred_at.slice(0, 10)})</div>
              ))}
            </div>
            <div>
              <strong>人物 ({searchRes.people.length}) / 文件 ({searchRes.documents.length}) / 物品 ({searchRes.assets.length})</strong>
              {searchRes.people.map((p) => <div key={p.id} style={{ fontSize: 13 }}>• 人物：{p.name} ({p.relationship})</div>)}
              {searchRes.documents.map((d) => <div key={d.id} style={{ fontSize: 13 }}>• 文件：{d.title}</div>)}
              {searchRes.assets.map((a) => <div key={a.id} style={{ fontSize: 13 }}>• 物品：{a.name}</div>)}
            </div>
          </div>
        )}
      </div>

      <div className="card">
        <div className="card-title">
          <span>媒体记忆库 ({media.length})</span>
          <div style={{ display: 'flex', gap: 8 }}>
            <select className="select" style={{ width: 130 }} value={mediaType} onChange={(e) => setMediaType(e.target.value)}>
              <option value="">全部媒体</option>
              <option value="photo">照片</option>
              <option value="video">视频</option>
              <option value="voice">语音</option>
              <option value="file">文件</option>
            </select>
            <label className="btn btn-primary" style={{ cursor: 'pointer' }}>
              导入本地文件
              <input type="file" hidden onChange={handleUpload} />
            </label>
          </div>
        </div>
        {media.length === 0 ? (
          <EmptyState text="媒体库为空，点击右上角导入照片、视频、语音或文档。" />
        ) : (
          <div className="grid-3">
            {media.map((m) => (
              <div key={m.id} style={{ border: '1px solid var(--border)', borderRadius: 10, padding: 12 }}>
                {m.media_type === 'photo' && (
                  <img src={`${API_BASE}/api/media/${m.id}/file`} alt={m.file_name} style={{ width: '100%', height: 140, objectFit: 'cover', borderRadius: 8, marginBottom: 8 }} />
                )}
                <div style={{ fontWeight: 600, fontSize: 13.5, wordBreak: 'break-all' }}>{m.file_name}</div>
                <div style={{ fontSize: 12, color: 'var(--text-muted)', marginTop: 4 }}>
                  {m.media_type} · {(m.file_size / 1024).toFixed(1)} KB
                </div>
                {m.is_duplicate_of && <span className="badge" style={{ marginTop: 6, color: 'var(--amber)' }}>重复文件副本</span>}
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
}

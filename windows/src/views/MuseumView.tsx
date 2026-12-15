import React, { useEffect, useState } from 'react';
import { api } from '../api/client';
import { EmptyState, ErrorBanner } from '../components/Common';

export function MuseumView() {
  const [data, setData] = useState<{
    milestones: Array<{ id: string; title: string; content: string; occurred_at: string; location_name: string }>;
    places: Array<{ location_name: string; count: number }>;
    photos: Array<{ id: string; file_name: string }>;
    documentaries: Array<{ id: string; title: string; period_start: string; period_end: string; script_text: string; narration_text: string }>;
  } | null>(null);
  const [docForm, setDocForm] = useState({ title: '2026 年度人生纪录片', period_start: '2026-01-01', period_end: '2026-12-31', theme: '年度成长' });
  const [error, setError] = useState<string | null>(null);

  const load = () => {
    api<NonNullable<typeof data>>('/api/museum/overview').then(setData).catch((e) => setError(e.message));
  };

  useEffect(() => { load(); }, []);

  if (error) return <ErrorBanner message={error} onClose={() => setError(null)} />;
  if (!data) return <EmptyState text="正在加载人生记忆博物馆..." />;

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18 }}>
      <div className="grid-2">
        <div className="card">
          <div className="card-title"><span>人生重要时刻展览 ({data.milestones.length})</span></div>
          {data.milestones.length === 0 ? <EmptyState text="收藏记录或标记为“事件记录”后将在此展出。" /> : data.milestones.map((m) => (
            <div key={m.id} className="list-row">
              <div><strong>{m.title || '重要时刻'}</strong><div style={{ fontSize: 12.5, color: 'var(--text-muted)' }}>{m.content.slice(0, 80)}</div></div>
              <span className="badge">{m.occurred_at.slice(0, 10)}</span>
            </div>
          ))}
        </div>

        <div className="card">
          <div className="card-title"><span>人生地图 · 走过的地点 ({data.places.length})</span></div>
          {data.places.length === 0 ? <EmptyState text="记录中填写地点后自动生成人生足迹。" /> : data.places.map((p) => (
            <div key={p.location_name} className="list-row">
              <span>{p.location_name}</span>
              <span className="badge badge-accent">{p.count} 次足迹</span>
            </div>
          ))}
        </div>
      </div>

      <div className="card">
        <div className="card-title"><span>AI 人生纪录片工坊</span></div>
        <form style={{ display: 'flex', gap: 10, marginBottom: 14, flexWrap: 'wrap' }} onSubmit={async (e) => {
          e.preventDefault();
          await api('/api/museum/documentaries', { method: 'POST', body: JSON.stringify(docForm) });
          load();
        }}>
          <input className="input" style={{ flex: 2 }} placeholder="纪录片标题" value={docForm.title} onChange={(e) => setDocForm({ ...docForm, title: e.target.value })} required />
          <input className="input" style={{ flex: 1 }} placeholder="开始日期" value={docForm.period_start} onChange={(e) => setDocForm({ ...docForm, period_start: e.target.value })} />
          <input className="input" style={{ flex: 1 }} placeholder="结束日期" value={docForm.period_end} onChange={(e) => setDocForm({ ...docForm, period_end: e.target.value })} />
          <button className="btn btn-primary" type="submit">生成纪录片脚本</button>
        </form>
        {data.documentaries.map((d) => (
          <div key={d.id} style={{ background: 'var(--bg)', padding: 14, borderRadius: 10, marginBottom: 10 }}>
            <div style={{ fontWeight: 600, marginBottom: 4 }}>{d.title} ({d.period_start} ~ {d.period_end})</div>
            <div style={{ fontSize: 13, color: 'var(--accent)', marginBottom: 6 }}>旁白：{d.narration_text}</div>
            <pre style={{ whiteSpace: 'pre-wrap', fontFamily: 'inherit', fontSize: 13, margin: 0 }}>{d.script_text}</pre>
          </div>
        ))}
      </div>
    </div>
  );
}

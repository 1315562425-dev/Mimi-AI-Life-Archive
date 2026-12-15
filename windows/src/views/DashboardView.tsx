import React, { useEffect, useState } from 'react';
import { api, checkBackendHealth } from '../api/client';
import { buildLocalFallbackDashboard, getCachedDashboard, saveCachedDashboard } from '../api/localStore';
import { EmptyState } from '../components/Common';

interface DashboardData {
  today: string;
  weather: { status: string; city: string };
  today_records_count: number;
  today_media_count: number;
  today_expense: number;
  today_tasks: Array<{ id: string; title: string; priority: string; status: string }>;
  recent_records: Array<{ id: string; title: string; content: string; record_type: string; occurred_at: string; category: string }>;
  on_this_day: Array<{ id: string; title: string; content: string; occurred_at: string }>;
  health_summary: {
    sleep: { value_num: number; unit: string } | null;
    exercise: { value_num: number; unit: string } | null;
    weight: { value_num: number; unit: string } | null;
  };
  ai_insights: Array<{ id: string; title: string; evidence_summary: string }>;
  week_overview: { records_count: number };
  month_overview: { records_count: number; expense_total: number };
}

export function DashboardView({ onNavigate }: { onNavigate: (tab: string) => void }) {
  const [data, setData] = useState<DashboardData>(() => {
    return getCachedDashboard<DashboardData>() || buildLocalFallbackDashboard();
  });
  const [offlineNote, setOfflineNote] = useState<string | null>(null);
  const [retrying, setRetrying] = useState(false);

  const load = async () => {
    try {
      const fresh = await api<DashboardData>('/api/dashboard');
      setData(fresh);
      saveCachedDashboard(fresh);
      setOfflineNote(null);
    } catch (e: unknown) {
      setOfflineNote((e as Error).message);
    }
  };

  useEffect(() => { load(); }, []);

  const handleRetry = async () => {
    setRetrying(true);
    await checkBackendHealth();
    await load();
    setRetrying(false);
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18 }}>
      {offlineNote && (
        <div className="card" style={{ background: 'var(--surface-2)', display: 'flex', justifyContent: 'space-between', alignItems: 'center', padding: '10px 16px' }}>
          <span style={{ fontSize: 13 }}>
            <strong>离线模式：</strong>{offlineNote}（本地缓存数据可正常浏览与记录）
          </span>
          <button className="btn" onClick={handleRetry} disabled={retrying}>
            {retrying ? '重连中...' : '手动重试'}
          </button>
        </div>
      )}

      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 10 }}>
        <div>
          <h2 style={{ margin: 0, fontSize: 22 }}>今日概览 · {data.today}</h2>
          <p style={{ margin: '4px 0 0', color: 'var(--text-muted)', fontSize: 13 }}>
            {data.weather.city} · 状态：{data.weather.status} · 本周已记录 {data.week_overview.records_count} 条
          </p>
        </div>
        <div style={{ display: 'flex', gap: 8 }}>
          <button className="btn" onClick={() => onNavigate('ai')}>AI 人生助手</button>
          <button className="btn" onClick={() => onNavigate('system')}>同步状态</button>
          <button className="btn btn-primary" onClick={() => onNavigate('records')}>+ 记一条新生活</button>
        </div>
      </div>

      <div className="grid-4">
        <div className="card" style={{ cursor: 'pointer' }} onClick={() => onNavigate('records')}>
          <div className="stat-value">{data.today_records_count}</div>
          <div className="stat-label">今日记录数 · 人生时间轴 →</div>
        </div>
        <div className="card" style={{ cursor: 'pointer' }} onClick={() => onNavigate('media')}>
          <div className="stat-value">{data.today_media_count}</div>
          <div className="stat-label">今日媒体记忆 →</div>
        </div>
        <div className="card" style={{ cursor: 'pointer' }} onClick={() => onNavigate('centers')}>
          <div className="stat-value">¥{data.today_expense.toFixed(2)}</div>
          <div className="stat-label">今日消费 (本月 ¥{data.month_overview.expense_total.toFixed(0)})</div>
        </div>
        <div className="card" style={{ cursor: 'pointer' }} onClick={() => onNavigate('butler')}>
          <div className="stat-value">{data.today_tasks.length}</div>
          <div className="stat-label">待完成任务 · 人生管家 →</div>
        </div>
      </div>

      <div className="grid-2">
        <div className="card">
          <div className="card-title">
            <span>今日健康与运动摘要</span>
            <button className="btn" onClick={() => onNavigate('centers')}>健康中心</button>
          </div>
          <div className="grid-3">
            <div>
              <div style={{ fontSize: 18, fontWeight: 600 }}>
                {data.health_summary.sleep ? `${data.health_summary.sleep.value_num} ${data.health_summary.sleep.unit || 'h'}` : '--'}
              </div>
              <div className="stat-label">最近睡眠</div>
            </div>
            <div>
              <div style={{ fontSize: 18, fontWeight: 600 }}>
                {data.health_summary.exercise ? `${data.health_summary.exercise.value_num} ${data.health_summary.exercise.unit || 'min'}` : '--'}
              </div>
              <div className="stat-label">最近运动</div>
            </div>
            <div>
              <div style={{ fontSize: 18, fontWeight: 600 }}>
                {data.health_summary.weight ? `${data.health_summary.weight.value_num} ${data.health_summary.weight.unit || 'kg'}` : '--'}
              </div>
              <div className="stat-label">最近体重</div>
            </div>
          </div>
        </div>

        <div className="card">
          <div className="card-title">
            <span>本地数据与网络状态</span>
            <span className={`badge ${offlineNote ? '' : 'badge-accent'}`}>
              {offlineNote ? '离线可用' : 'SQLite 已连接'}
            </span>
          </div>
          <div style={{ fontSize: 13, color: 'var(--text-muted)', display: 'flex', flexDirection: 'column', gap: 6 }}>
            <div>• 本地数据库：SQLite (WAL 模式，离线可读写)</div>
            <div>• 本月累计记录：{data.month_overview.records_count} 条</div>
            <div>• 同步与 AI 服务：{offlineNote ? '当前离线，不阻塞本地使用' : '就绪（按需触发）'}</div>
          </div>
        </div>
      </div>

      <div className="grid-2">
        <div className="card">
          <div className="card-title">
            <span>最近人生记忆</span>
            <button className="btn" onClick={() => onNavigate('records')}>时间轴</button>
          </div>
          {data.recent_records.length === 0 ? (
            <EmptyState text="还没有记录，点击右上角开始记录你的人生。" />
          ) : (
            data.recent_records.map((r) => (
              <div key={r.id} className="list-row">
                <div>
                  <div style={{ fontWeight: 600 }}>{r.title || '无标题记录'} <span className="badge">{r.category}</span></div>
                  <div style={{ fontSize: 13, color: 'var(--text-muted)', marginTop: 2 }}>{r.content.slice(0, 80)}</div>
                </div>
                <span style={{ fontSize: 12, color: 'var(--text-muted)' }}>{r.occurred_at.slice(0, 10)}</span>
              </div>
            ))
          )}
        </div>

        <div className="card">
          <div className="card-title"><span>历史上的今天 · AI 今日发现</span></div>
          {data.on_this_day.length === 0 && data.ai_insights.length === 0 ? (
            <EmptyState text="往年今天暂无记录，时间会为你累积这份记忆。" />
          ) : (
            <>
              {data.on_this_day.map((r) => (
                <div key={r.id} className="list-row">
                  <div>
                    <div style={{ fontWeight: 600 }}>{r.title || '往日片段'}</div>
                    <div style={{ fontSize: 13, color: 'var(--text-muted)' }}>{r.content.slice(0, 80)}</div>
                  </div>
                  <span className="badge badge-accent">{r.occurred_at.slice(0, 4)}年</span>
                </div>
              ))}
              {data.ai_insights.map((ins) => (
                <div key={ins.id} className="list-row">
                  <div>
                    <div style={{ fontWeight: 600, fontSize: 13.5 }}>{ins.title}</div>
                    <div style={{ fontSize: 12.5, color: 'var(--text-muted)' }}>{ins.evidence_summary}</div>
                  </div>
                </div>
              ))}
            </>
          )}
        </div>
      </div>
    </div>
  );
}

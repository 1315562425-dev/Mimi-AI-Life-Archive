import React, { useEffect, useState } from 'react';
import { api } from '../api/client';
import { EmptyState, ErrorBanner, LoadingView } from '../components/Common';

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
  const [data, setData] = useState<DashboardData | null>(null);
  const [error, setError] = useState<string | null>(null);

  const load = () => {
    api<DashboardData>('/api/dashboard')
      .then(setData)
      .catch((e) => setError(e.message));
  };

  useEffect(() => { load(); }, []);

  if (error) return <ErrorBanner message={error} onClose={() => setError(null)} />;
  if (!data) return <LoadingView label="正在加载人生首页..." />;

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18 }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
        <div>
          <h2 style={{ margin: 0, fontSize: 22 }}>今日概览 · {data.today}</h2>
          <p style={{ margin: '4px 0 0', color: 'var(--text-muted)', fontSize: 13 }}>
            {data.weather.city} · 天气状态：{data.weather.status} · 本周已记录 {data.week_overview.records_count} 条
          </p>
        </div>
        <button className="btn btn-primary" onClick={() => onNavigate('records')}>+ 记一条新生活</button>
      </div>

      <div className="grid-4">
        <div className="card">
          <div className="stat-value">{data.today_records_count}</div>
          <div className="stat-label">今日记录数</div>
        </div>
        <div className="card">
          <div className="stat-value">{data.today_media_count}</div>
          <div className="stat-label">今日照片/视频/媒体</div>
        </div>
        <div className="card">
          <div className="stat-value">¥{data.today_expense.toFixed(2)}</div>
          <div className="stat-label">今日消费 (本月 ¥{data.month_overview.expense_total.toFixed(0)})</div>
        </div>
        <div className="card">
          <div className="stat-value">{data.today_tasks.length}</div>
          <div className="stat-label">待完成任务</div>
        </div>
      </div>

      <div className="grid-2">
        <div className="card">
          <div className="card-title">
            <span>今日健康与运动摘要</span>
            <button className="btn" onClick={() => onNavigate('centers')}>进入健康中心</button>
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
            <span>AI 今日发现</span>
            <button className="btn" onClick={() => onNavigate('butler')}>查看全部</button>
          </div>
          {data.ai_insights.length === 0 ? (
            <EmptyState text="暂无新发现，可在人生管家中运行主动观察员扫描。" />
          ) : (
            data.ai_insights.map((ins) => (
              <div key={ins.id} className="list-row">
                <div>
                  <div style={{ fontWeight: 600, fontSize: 13.5 }}>{ins.title}</div>
                  <div style={{ fontSize: 12.5, color: 'var(--text-muted)' }}>{ins.evidence_summary}</div>
                </div>
              </div>
            ))
          )}
        </div>
      </div>

      <div className="grid-2">
        <div className="card">
          <div className="card-title"><span>最近人生记忆</span></div>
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
          <div className="card-title"><span>历史上的今天 · 本月共 {data.month_overview.records_count} 条</span></div>
          {data.on_this_day.length === 0 ? (
            <EmptyState text="往年今天暂无记录，时间会为你累积这份记忆。" />
          ) : (
            data.on_this_day.map((r) => (
              <div key={r.id} className="list-row">
                <div>
                  <div style={{ fontWeight: 600 }}>{r.title || '往日片段'}</div>
                  <div style={{ fontSize: 13, color: 'var(--text-muted)' }}>{r.content.slice(0, 80)}</div>
                </div>
                <span className="badge badge-accent">{r.occurred_at.slice(0, 4)}年</span>
              </div>
            ))
          )}
        </div>
      </div>
    </div>
  );
}

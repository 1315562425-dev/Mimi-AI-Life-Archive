import React, { useEffect, useState } from 'react';
import { api } from '../api/client';
import { EmptyState, ErrorBanner } from '../components/Common';

export function ButlerView() {
  const [goals, setGoals] = useState<Array<{ id: string; title: string; horizon: string; progress_pct: number; status: string }>>([]);
  const [habits, setHabits] = useState<Array<{ id: string; title: string; current_streak: number; best_streak: number }>>([]);
  const [tasks, setTasks] = useState<Array<{ id: string; title: string; priority: string; status: string }>>([]);
  const [decisions, setDecisions] = useState<Array<{ id: string; title: string; problem_description: string; pros_cons_json: string }>>([]);
  const [insights, setInsights] = useState<Array<{ id: string; title: string; evidence_summary: string; is_inference: number }>>([]);
  const [autoData, setAutoData] = useState<{
    jobs: Array<{ id: string; job_key: string; name: string; schedule_cron: string; enabled: number; last_run_at: string | null }>;
    logs: Array<{ id: string; job_key: string; status: string; summary: string; started_at: string }>;
  }>({ jobs: [], logs: [] });

  const [goalTitle, setGoalTitle] = useState('');
  const [habitTitle, setHabitTitle] = useState('');
  const [taskTitle, setTaskTitle] = useState('');
  const [decForm, setDecForm] = useState({ title: '', problem_description: '', options: '' });
  const [error, setError] = useState<string | null>(null);

  const load = async () => {
    try {
      const [g, h, t, d, o, a] = await Promise.all([
        api<{ items: typeof goals }>('/api/goals'),
        api<{ habits: typeof habits }>('/api/habits'),
        api<{ items: typeof tasks }>('/api/tasks'),
        api<{ items: typeof decisions }>('/api/decisions'),
        api<{ items: typeof insights }>('/api/observer/insights'),
        api<typeof autoData>('/api/automation/jobs'),
      ]);
      setGoals(g.items);
      setHabits(h.habits);
      setTasks(t.items);
      setDecisions(d.items);
      setInsights(o.items);
      setAutoData(a);
    } catch (e: unknown) {
      setError((e as Error).message);
    }
  };

  useEffect(() => { load(); }, []);

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18 }}>
      <ErrorBanner message={error} onClose={() => setError(null)} />

      <div className="grid-3">
        <div className="card">
          <div className="card-title"><span>人生目标 ({goals.length})</span></div>
          <form style={{ display: 'flex', gap: 6, marginBottom: 10 }} onSubmit={async (e) => {
            e.preventDefault();
            await api('/api/goals', { method: 'POST', body: JSON.stringify({ title: goalTitle, horizon: 'monthly' }) });
            setGoalTitle('');
            load();
          }}>
            <input className="input" placeholder="新目标..." value={goalTitle} onChange={(e) => setGoalTitle(e.target.value)} required />
            <button className="btn btn-primary" type="submit">+</button>
          </form>
          {goals.map((g) => (
            <div key={g.id} className="list-row">
              <div><strong>{g.title}</strong><div style={{ fontSize: 12, color: 'var(--text-muted)' }}>进度 {g.progress_pct}%</div></div>
              <button className="btn" onClick={async () => { await api(`/api/goals/${g.id}`, { method: 'PATCH', body: JSON.stringify({ progress_pct: Math.min(100, g.progress_pct + 20) }) }); load(); }}>+20%</button>
            </div>
          ))}
        </div>

        <div className="card">
          <div className="card-title"><span>每日习惯打卡 ({habits.length})</span></div>
          <form style={{ display: 'flex', gap: 6, marginBottom: 10 }} onSubmit={async (e) => {
            e.preventDefault();
            await api('/api/habits', { method: 'POST', body: JSON.stringify({ title: habitTitle }) });
            setHabitTitle('');
            load();
          }}>
            <input className="input" placeholder="新习惯..." value={habitTitle} onChange={(e) => setHabitTitle(e.target.value)} required />
            <button className="btn btn-primary" type="submit">+</button>
          </form>
          {habits.map((h) => (
            <div key={h.id} className="list-row">
              <div><strong>{h.title}</strong><div style={{ fontSize: 12, color: 'var(--text-muted)' }}>连续 {h.current_streak} 天 (最高 {h.best_streak})</div></div>
              <button className="btn btn-primary" onClick={async () => { await api(`/api/habits/${h.id}/checkin`, { method: 'POST' }); load(); }}>打卡</button>
            </div>
          ))}
        </div>

        <div className="card">
          <div className="card-title"><span>任务管理 ({tasks.length})</span></div>
          <form style={{ display: 'flex', gap: 6, marginBottom: 10 }} onSubmit={async (e) => {
            e.preventDefault();
            await api('/api/tasks', { method: 'POST', body: JSON.stringify({ title: taskTitle }) });
            setTaskTitle('');
            load();
          }}>
            <input className="input" placeholder="新任务..." value={taskTitle} onChange={(e) => setTaskTitle(e.target.value)} required />
            <button className="btn btn-primary" type="submit">+</button>
          </form>
          {tasks.map((t) => (
            <div key={t.id} className="list-row">
              <span style={{ textDecoration: t.status === 'done' ? 'line-through' : 'none' }}>{t.title}</span>
              <button className="btn" onClick={async () => { await api(`/api/tasks/${t.id}`, { method: 'PATCH', body: JSON.stringify({ status: t.status === 'done' ? 'todo' : 'done' }) }); load(); }}>
                {t.status === 'done' ? '重开' : '完成'}
              </button>
            </div>
          ))}
        </div>
      </div>

      <div className="grid-2">
        <div className="card">
          <div className="card-title"><span>AI 决策中心</span></div>
          <form style={{ display: 'flex', flexDirection: 'column', gap: 8, marginBottom: 12 }} onSubmit={async (e) => {
            e.preventDefault();
            await api('/api/decisions', { method: 'POST', body: JSON.stringify({ ...decForm, options: decForm.options.split(/[,，]/).filter(Boolean) }) });
            setDecForm({ title: '', problem_description: '', options: '' });
            load();
          }}>
            <input className="input" placeholder="决策主题" value={decForm.title} onChange={(e) => setDecForm({ ...decForm, title: e.target.value })} required />
            <textarea className="textarea" placeholder="背景与问题描述..." value={decForm.problem_description} onChange={(e) => setDecForm({ ...decForm, problem_description: e.target.value })} required />
            <input className="input" placeholder="备选方案 (逗号分隔)" value={decForm.options} onChange={(e) => setDecForm({ ...decForm, options: e.target.value })} />
            <button className="btn btn-primary" type="submit">生成决策分析</button>
          </form>
          {decisions.map((d) => (
            <div key={d.id} className="list-row" style={{ flexDirection: 'column' }}>
              <strong>{d.title}</strong>
              <div style={{ fontSize: 12.5, color: 'var(--text-muted)' }}>{JSON.parse(d.pros_cons_json || '{}').ai_summary}</div>
            </div>
          ))}
        </div>

        <div className="card">
          <div className="card-title">
            <span>AI 主动观察员</span>
            <button className="btn btn-primary" onClick={async () => { await api('/api/observer/scan', { method: 'POST' }); load(); }}>立即扫描</button>
          </div>
          {insights.length === 0 ? <EmptyState text="暂无洞察提醒，点击“立即扫描”分析档案。" /> : insights.map((i) => (
            <div key={i.id} className="list-row">
              <div>
                <strong>{i.title}</strong> {i.is_inference ? <span className="badge">AI 推测</span> : <span className="badge badge-accent">客观事实</span>}
                <div style={{ fontSize: 12.5, color: 'var(--text-muted)' }}>{i.evidence_summary}</div>
              </div>
            </div>
          ))}
        </div>
      </div>

      <div className="card">
        <div className="card-title"><span>自动化中心（可暂停、可配置、可查执行日志）</span></div>
        <div className="grid-2">
          <div>
            {autoData.jobs.map((j) => (
              <div key={j.id} className="list-row">
                <div>
                  <strong>{j.name}</strong> <span className="badge">{j.schedule_cron}</span>
                  <div style={{ fontSize: 12, color: 'var(--text-muted)' }}>上次执行：{j.last_run_at ? j.last_run_at.slice(0, 19).replace('T', ' ') : '未运行'}</div>
                </div>
                <div style={{ display: 'flex', gap: 6 }}>
                  <button className="btn" onClick={async () => { await api(`/api/automation/jobs/${j.job_key}`, { method: 'PATCH', body: JSON.stringify({ enabled: !j.enabled }) }); load(); }}>
                    {j.enabled ? '暂停' : '启用'}
                  </button>
                  <button className="btn btn-primary" onClick={async () => { await api(`/api/automation/jobs/${j.job_key}/run`, { method: 'POST' }); load(); }}>立即执行</button>
                </div>
              </div>
            ))}
          </div>
          <div>
            <strong style={{ fontSize: 13 }}>最近执行日志</strong>
            {autoData.logs.slice(0, 8).map((l) => (
              <div key={l.id} className="list-row">
                <div><span className="badge">{l.status}</span> {l.summary}</div>
                <span style={{ fontSize: 11.5, color: 'var(--text-muted)' }}>{l.started_at.slice(11, 19)}</span>
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}

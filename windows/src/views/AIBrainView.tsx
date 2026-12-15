import React, { useEffect, useState } from 'react';
import { api } from '../api/client';
import { EmptyState, ErrorBanner } from '../components/Common';

export function AIBrainView() {
  const [question, setQuestion] = useState('');
  const [asking, setAsking] = useState(false);
  const [sessions, setSessions] = useState<Array<{ id: string; question: string; answer: string; model_name: string; created_at: string }>>([]);
  const [memories, setMemories] = useState<Array<{ id: string; memory_type: string; title: string; content: string; user_confirmed: number }>>([]);
  const [modelsData, setModelsData] = useState<{
    models: Array<{ id: string; name: string; provider: string; base_url: string; model_id: string; is_default: number; allow_private_data: number; has_key: number }>;
    stats: { total_calls: number; total_cost: number };
  }>({ models: [], stats: { total_calls: 0, total_cost: 0 } });
  const [memForm, setMemForm] = useState({ memory_type: 'lesson', title: '', content: '' });
  const [apiKeyInputs, setApiKeyInputs] = useState<Record<string, string>>({});
  const [error, setError] = useState<string | null>(null);

  const load = async () => {
    try {
      const [qa, mem, mod] = await Promise.all([
        api<{ sessions: typeof sessions }>('/api/ai/qa'),
        api<{ items: typeof memories }>('/api/ai/memories'),
        api<typeof modelsData>('/api/ai/models'),
      ]);
      setSessions(qa.sessions);
      setMemories(mem.items);
      setModelsData(mod);
    } catch (e: unknown) {
      setError((e as Error).message);
    }
  };

  useEffect(() => { load(); }, []);

  const askAI = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!question.trim()) return;
    setAsking(true);
    try {
      await api('/api/ai/qa', { method: 'POST', body: JSON.stringify({ question }) });
      setQuestion('');
      load();
    } catch (err: unknown) {
      setError((err as Error).message);
    } finally {
      setAsking(false);
    }
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18 }}>
      <ErrorBanner message={error} onClose={() => setError(null)} />

      <div className="card">
        <div className="card-title"><span>AI 人生问答（基于真实档案检索，区分事实与推测）</span></div>
        <form onSubmit={askAI} style={{ display: 'flex', gap: 10, marginBottom: 14 }}>
          <input className="input" placeholder="例如：我最近身体有什么变化？我去年今天做了什么？我最近花钱最多的地方？" value={question} onChange={(e) => setQuestion(e.target.value)} />
          <button className="btn btn-primary" type="submit" disabled={asking}>{asking ? '思考中...' : '提问'}</button>
        </form>
        {sessions.length === 0 ? <EmptyState text="还没有问答记录，试试向你的 AI 人生大脑提问。" /> : sessions.map((s) => (
          <div key={s.id} style={{ background: 'var(--bg)', padding: 14, borderRadius: 10, marginBottom: 10 }}>
            <div style={{ fontWeight: 600, marginBottom: 6 }}>Q: {s.question} <span className="badge">{s.model_name}</span></div>
            <div style={{ whiteSpace: 'pre-wrap', fontSize: 13.5 }}>{s.answer}</div>
          </div>
        ))}
      </div>

      <div className="grid-2">
        <div className="card">
          <div className="card-title"><span>长期记忆系统（支持纠错与确认）</span></div>
          <form style={{ display: 'flex', flexDirection: 'column', gap: 8, marginBottom: 12 }} onSubmit={async (e) => {
            e.preventDefault();
            await api('/api/ai/memories', { method: 'POST', body: JSON.stringify(memForm) });
            setMemForm({ memory_type: 'lesson', title: '', content: '' });
            load();
          }}>
            <div className="grid-2">
              <select className="select" value={memForm.memory_type} onChange={(e) => setMemForm({ ...memForm, memory_type: e.target.value })}>
                <option value="person">人物记忆</option>
                <option value="place">地点记忆</option>
                <option value="event">事件记忆</option>
                <option value="habit">生活习惯</option>
                <option value="decision">重要决定</option>
                <option value="lesson">经验总结</option>
              </select>
              <input className="input" placeholder="记忆标题" value={memForm.title} onChange={(e) => setMemForm({ ...memForm, title: e.target.value })} required />
            </div>
            <textarea className="textarea" placeholder="记忆内容..." value={memForm.content} onChange={(e) => setMemForm({ ...memForm, content: e.target.value })} required />
            <button className="btn btn-primary" type="submit">保存长期记忆</button>
          </form>
          {memories.map((m) => (
            <div key={m.id} className="list-row">
              <div>
                <strong>{m.title}</strong> <span className="badge">{m.memory_type}</span> {m.user_confirmed ? <span className="badge badge-accent">已确认</span> : null}
                <div style={{ fontSize: 12.5, color: 'var(--text-muted)' }}>{m.content}</div>
              </div>
              {!m.user_confirmed && (
                <button className="btn" onClick={async () => { await api(`/api/ai/memories/${m.id}/confirm`, { method: 'POST', body: '{}' }); load(); }}>确认</button>
              )}
            </div>
          ))}
        </div>

        <div className="card">
          <div className="card-title">
            <span>AI 模型与费用统计</span>
            <span className="badge">累计调用 {modelsData.stats.total_calls} 次 · ${modelsData.stats.total_cost.toFixed(4)}</span>
          </div>
          {modelsData.models.map((m) => (
            <div key={m.id} className="list-row" style={{ flexDirection: 'column', alignItems: 'stretch' }}>
              <div style={{ display: 'flex', justifyContent: 'space-between' }}>
                <strong>{m.name} {m.is_default ? <span className="badge badge-accent">默认</span> : null}</strong>
                <span style={{ fontSize: 12, color: 'var(--text-muted)' }}>{m.provider} · {m.model_id}</span>
              </div>
              {m.provider !== 'ollama' && (
                <div style={{ display: 'flex', gap: 8, marginTop: 6 }}>
                  <input
                    className="input"
                    type="password"
                    placeholder={m.has_key ? '已配置 API Key (输入新 Key 可覆盖)' : '输入 DeepSeek / OpenAI API Key'}
                    value={apiKeyInputs[m.id] || ''}
                    onChange={(e) => setApiKeyInputs({ ...apiKeyInputs, [m.id]: e.target.value })}
                  />
                  <button className="btn" onClick={async () => {
                    await api('/api/ai/models', {
                      method: 'POST',
                      body: JSON.stringify({ ...m, is_default: true, api_key: apiKeyInputs[m.id] || '' }),
                    });
                    setApiKeyInputs({ ...apiKeyInputs, [m.id]: '' });
                    load();
                  }}>保存并设为默认</button>
                </div>
              )}
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}

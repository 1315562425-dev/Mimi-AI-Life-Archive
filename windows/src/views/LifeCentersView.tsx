import React, { useEffect, useState } from 'react';
import { api } from '../api/client';
import { EmptyState, ErrorBanner } from '../components/Common';

type SubCenter = 'health' | 'people' | 'finance' | 'assets' | 'travel' | 'documents';

export function LifeCentersView() {
  const [sub, setSub] = useState<SubCenter>('health');
  const [error, setError] = useState<string | null>(null);

  // Data states
  const [health, setHealth] = useState<{ items: Array<{ id: string; metric_type: string; value_num: number; unit: string; recorded_at: string; notes: string }> }>({ items: [] });
  const [people, setPeople] = useState<Array<{ id: string; name: string; relationship: string; is_family: number; birthday: string; phone: string }>>([]);
  const [finance, setFinance] = useState<{
    accounts: Array<{ id: string; name: string; account_type: string; balance: number }>;
    transactions: Array<{ id: string; tx_type: string; amount: number; category: string; occurred_at: string }>;
    month_income: number;
    month_expense: number;
  }>({ accounts: [], transactions: [], month_income: 0, month_expense: 0 });
  const [assets, setAssets] = useState<Array<{ id: string; name: string; category: string; purchase_price: number; warranty_until: string; location_name: string }>>([]);
  const [trips, setTrips] = useState<Array<{ id: string; title: string; destination: string; start_date: string; total_cost: number; diary: string }>>([]);
  const [docs, setDocs] = useState<Array<{ id: string; title: string; doc_category: string; expires_at: string; ocr_text: string }>>([]);

  // Quick add forms
  const [hForm, setHForm] = useState({ metric_type: 'weight', value_num: '', unit: 'kg', notes: '' });
  const [pForm, setPForm] = useState({ name: '', relationship: '家人', is_family: true, birthday: '', phone: '' });
  const [accForm, setAccForm] = useState({ name: '', account_type: 'bank', balance: '' });
  const [txForm, setTxForm] = useState({ account_id: '', tx_type: 'expense', amount: '', category: '餐饮' });
  const [assetForm, setAssetForm] = useState({ name: '', category: 'electronics', purchase_price: '', warranty_until: '', location_name: '' });
  const [tripForm, setTripForm] = useState({ title: '', destination: '', start_date: '', total_cost: '', diary: '' });
  const [docForm, setDocForm] = useState({ title: '', doc_category: 'identity', expires_at: '', ocr_text: '' });

  const loadSub = async (target: SubCenter) => {
    try {
      if (target === 'health') setHealth(await api('/api/health/metrics'));
      if (target === 'people') setPeople((await api<{ items: typeof people }>('/api/people')).items);
      if (target === 'finance') {
        const f = await api<typeof finance>('/api/finance/summary');
        setFinance(f);
        if (f.accounts.length > 0 && !txForm.account_id) setTxForm((prev) => ({ ...prev, account_id: f.accounts[0].id }));
      }
      if (target === 'assets') setAssets((await api<{ items: typeof assets }>('/api/assets')).items);
      if (target === 'travel') setTrips((await api<{ trips: typeof trips }>('/api/trips')).trips);
      if (target === 'documents') setDocs((await api<{ items: typeof docs }>('/api/documents')).items);
    } catch (e: unknown) {
      setError((e as Error).message);
    }
  };

  useEffect(() => { loadSub(sub); }, [sub]);

  return (
    <div>
      <div className="tabs">
        {[
          ['health', '健康中心'],
          ['people', '家庭与人物关系'],
          ['finance', '财务中心'],
          ['assets', '物品与资产'],
          ['travel', '旅行中心'],
          ['documents', '文件中心'],
        ].map(([k, label]) => (
          <button key={k} className={`tab ${sub === k ? 'active' : ''}`} onClick={() => setSub(k as SubCenter)}>{label}</button>
        ))}
      </div>
      <ErrorBanner message={error} onClose={() => setError(null)} />

      {sub === 'health' && (
        <div className="grid-2">
          <div className="card">
            <div className="card-title"><span>记录健康指标</span></div>
            <form style={{ display: 'flex', flexDirection: 'column', gap: 10 }} onSubmit={async (e) => {
              e.preventDefault();
              await api('/api/health/metrics', { method: 'POST', body: JSON.stringify({ ...hForm, value_num: Number(hForm.value_num) }) });
              setHForm({ metric_type: 'weight', value_num: '', unit: 'kg', notes: '' });
              loadSub('health');
            }}>
              <select className="select" value={hForm.metric_type} onChange={(e) => setHForm({ ...hForm, metric_type: e.target.value })}>
                <option value="weight">体重 (kg)</option>
                <option value="body_fat">体脂率 (%)</option>
                <option value="blood_pressure">血压 (mmHg)</option>
                <option value="blood_glucose">血糖 (mmol/L)</option>
                <option value="heart_rate">心率 (bpm)</option>
                <option value="sleep">睡眠 (h)</option>
                <option value="exercise">运动 (min)</option>
                <option value="water">饮水 (ml)</option>
                <option value="medication">用药</option>
              </select>
              <div className="grid-2">
                <input className="input" type="number" step="0.1" placeholder="数值" value={hForm.value_num} onChange={(e) => setHForm({ ...hForm, value_num: e.target.value })} required />
                <input className="input" placeholder="单位" value={hForm.unit} onChange={(e) => setHForm({ ...hForm, unit: e.target.value })} />
              </div>
              <input className="input" placeholder="备注/症状" value={hForm.notes} onChange={(e) => setHForm({ ...hForm, notes: e.target.value })} />
              <button className="btn btn-primary" type="submit">保存健康记录</button>
            </form>
          </div>
          <div className="card">
            <div className="card-title"><span>近期健康档案 ({health.items.length})</span></div>
            {health.items.length === 0 ? <EmptyState text="暂无健康记录" /> : health.items.map((h) => (
              <div key={h.id} className="list-row">
                <div><strong>{h.metric_type}</strong> · {h.value_num} {h.unit} <span style={{ color: 'var(--text-muted)', fontSize: 12 }}>{h.notes}</span></div>
                <span style={{ fontSize: 12, color: 'var(--text-muted)' }}>{h.recorded_at.slice(0, 10)}</span>
              </div>
            ))}
          </div>
        </div>
      )}

      {sub === 'people' && (
        <div className="grid-2">
          <div className="card">
            <div className="card-title"><span>添加家庭成员 / 人物档案</span></div>
            <form style={{ display: 'flex', flexDirection: 'column', gap: 10 }} onSubmit={async (e) => {
              e.preventDefault();
              await api('/api/people', { method: 'POST', body: JSON.stringify(pForm) });
              setPForm({ name: '', relationship: '家人', is_family: true, birthday: '', phone: '' });
              loadSub('people');
            }}>
              <input className="input" placeholder="姓名" value={pForm.name} onChange={(e) => setPForm({ ...pForm, name: e.target.value })} required />
              <div className="grid-2">
                <input className="input" placeholder="关系 (父母/配偶/子女/朋友)" value={pForm.relationship} onChange={(e) => setPForm({ ...pForm, relationship: e.target.value })} />
                <input className="input" placeholder="生日 (YYYY-MM-DD)" value={pForm.birthday} onChange={(e) => setPForm({ ...pForm, birthday: e.target.value })} />
              </div>
              <input className="input" placeholder="联系方式" value={pForm.phone} onChange={(e) => setPForm({ ...pForm, phone: e.target.value })} />
              <label style={{ fontSize: 13 }}><input type="checkbox" checked={pForm.is_family} onChange={(e) => setPForm({ ...pForm, is_family: e.target.checked })} /> 属于家庭核心成员</label>
              <button className="btn btn-primary" type="submit">保存人物</button>
            </form>
          </div>
          <div className="card">
            <div className="card-title"><span>人物关系网络 ({people.length})</span></div>
            {people.length === 0 ? <EmptyState text="暂无人物档案" /> : people.map((p) => (
              <div key={p.id} className="list-row">
                <div><strong>{p.name}</strong> <span className="badge">{p.relationship}</span> {p.is_family ? <span className="badge badge-accent">家人</span> : null}</div>
                <span style={{ fontSize: 12, color: 'var(--text-muted)' }}>{p.birthday || p.phone}</span>
              </div>
            ))}
          </div>
        </div>
      )}

      {sub === 'finance' && (
        <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
          <div className="grid-2">
            <div className="card"><div className="stat-value">¥{finance.month_income.toFixed(2)}</div><div className="stat-label">本月收入</div></div>
            <div className="card"><div className="stat-value">¥{finance.month_expense.toFixed(2)}</div><div className="stat-label">本月支出</div></div>
          </div>
          <div className="grid-2">
            <div className="card">
              <div className="card-title"><span>账户管理</span></div>
              <form style={{ display: 'flex', gap: 8, marginBottom: 12 }} onSubmit={async (e) => {
                e.preventDefault();
                await api('/api/finance/accounts', { method: 'POST', body: JSON.stringify({ ...accForm, balance: Number(accForm.balance) }) });
                setAccForm({ name: '', account_type: 'bank', balance: '' });
                loadSub('finance');
              }}>
                <input className="input" placeholder="账户名" value={accForm.name} onChange={(e) => setAccForm({ ...accForm, name: e.target.value })} required />
                <input className="input" type="number" placeholder="余额" value={accForm.balance} onChange={(e) => setAccForm({ ...accForm, balance: e.target.value })} required />
                <button className="btn btn-primary" type="submit">新增</button>
              </form>
              {finance.accounts.map((a) => (
                <div key={a.id} className="list-row"><span>{a.name} ({a.account_type})</span><strong>¥{a.balance.toFixed(2)}</strong></div>
              ))}
            </div>
            <div className="card">
              <div className="card-title"><span>记一笔收支</span></div>
              <form style={{ display: 'flex', flexDirection: 'column', gap: 8, marginBottom: 12 }} onSubmit={async (e) => {
                e.preventDefault();
                await api('/api/finance/transactions', { method: 'POST', body: JSON.stringify({ ...txForm, amount: Number(txForm.amount) }) });
                setTxForm({ ...txForm, amount: '' });
                loadSub('finance');
              }}>
                <select className="select" value={txForm.account_id} onChange={(e) => setTxForm({ ...txForm, account_id: e.target.value })} required>
                  <option value="">选择账户</option>
                  {finance.accounts.map((a) => <option key={a.id} value={a.id}>{a.name}</option>)}
                </select>
                <div className="grid-3">
                  <select className="select" value={txForm.tx_type} onChange={(e) => setTxForm({ ...txForm, tx_type: e.target.value })}>
                    <option value="expense">支出</option>
                    <option value="income">收入</option>
                  </select>
                  <input className="input" type="number" step="0.01" placeholder="金额" value={txForm.amount} onChange={(e) => setTxForm({ ...txForm, amount: e.target.value })} required />
                  <input className="input" placeholder="分类" value={txForm.category} onChange={(e) => setTxForm({ ...txForm, category: e.target.value })} />
                </div>
                <button className="btn btn-primary" type="submit">入账</button>
              </form>
              {finance.transactions.slice(0, 6).map((t) => (
                <div key={t.id} className="list-row"><span>{t.category} · {t.occurred_at.slice(0, 10)}</span><strong>{t.tx_type === 'income' ? '+' : '-'}¥{t.amount}</strong></div>
              ))}
            </div>
          </div>
        </div>
      )}

      {sub === 'assets' && (
        <div className="grid-2">
          <div className="card">
            <div className="card-title"><span>新增物品/资产</span></div>
            <form style={{ display: 'flex', flexDirection: 'column', gap: 10 }} onSubmit={async (e) => {
              e.preventDefault();
              await api('/api/assets', { method: 'POST', body: JSON.stringify({ ...assetForm, purchase_price: Number(assetForm.purchase_price || 0) }) });
              setAssetForm({ name: '', category: 'electronics', purchase_price: '', warranty_until: '', location_name: '' });
              loadSub('assets');
            }}>
              <input className="input" placeholder="物品名称" value={assetForm.name} onChange={(e) => setAssetForm({ ...assetForm, name: e.target.value })} required />
              <div className="grid-2">
                <select className="select" value={assetForm.category} onChange={(e) => setAssetForm({ ...assetForm, category: e.target.value })}>
                  <option value="electronics">电子设备</option>
                  <option value="home_item">家庭物品</option>
                  <option value="vehicle">车辆</option>
                  <option value="document">重要证件</option>
                </select>
                <input className="input" type="number" placeholder="购买价格" value={assetForm.purchase_price} onChange={(e) => setAssetForm({ ...assetForm, purchase_price: e.target.value })} />
              </div>
              <div className="grid-2">
                <input className="input" placeholder="保修至 (YYYY-MM-DD)" value={assetForm.warranty_until} onChange={(e) => setAssetForm({ ...assetForm, warranty_until: e.target.value })} />
                <input className="input" placeholder="存放位置" value={assetForm.location_name} onChange={(e) => setAssetForm({ ...assetForm, location_name: e.target.value })} />
              </div>
              <button className="btn btn-primary" type="submit">保存资产</button>
            </form>
          </div>
          <div className="card">
            <div className="card-title"><span>资产清单 ({assets.length})</span></div>
            {assets.length === 0 ? <EmptyState text="暂无物品资产" /> : assets.map((a) => (
              <div key={a.id} className="list-row">
                <div><strong>{a.name}</strong> <span className="badge">{a.category}</span><div style={{ fontSize: 12, color: 'var(--text-muted)' }}>位置：{a.location_name || '未填'} · 保修：{a.warranty_until || '无'}</div></div>
                <strong>¥{a.purchase_price}</strong>
              </div>
            ))}
          </div>
        </div>
      )}

      {sub === 'travel' && (
        <div className="grid-2">
          <div className="card">
            <div className="card-title"><span>记录旅行足迹</span></div>
            <form style={{ display: 'flex', flexDirection: 'column', gap: 10 }} onSubmit={async (e) => {
              e.preventDefault();
              await api('/api/trips', { method: 'POST', body: JSON.stringify({ ...tripForm, total_cost: Number(tripForm.total_cost || 0) }) });
              setTripForm({ title: '', destination: '', start_date: '', total_cost: '', diary: '' });
              loadSub('travel');
            }}>
              <input className="input" placeholder="旅行标题" value={tripForm.title} onChange={(e) => setTripForm({ ...tripForm, title: e.target.value })} required />
              <div className="grid-3">
                <input className="input" placeholder="目的地" value={tripForm.destination} onChange={(e) => setTripForm({ ...tripForm, destination: e.target.value })} required />
                <input className="input" placeholder="出发日期" value={tripForm.start_date} onChange={(e) => setTripForm({ ...tripForm, start_date: e.target.value })} />
                <input className="input" type="number" placeholder="总花费" value={tripForm.total_cost} onChange={(e) => setTripForm({ ...tripForm, total_cost: e.target.value })} />
              </div>
              <textarea className="textarea" placeholder="旅行日记..." value={tripForm.diary} onChange={(e) => setTripForm({ ...tripForm, diary: e.target.value })} />
              <button className="btn btn-primary" type="submit">保存旅行</button>
            </form>
          </div>
          <div className="card">
            <div className="card-title"><span>人生旅行地图 ({trips.length})</span></div>
            {trips.length === 0 ? <EmptyState text="暂无旅行记录" /> : trips.map((t) => (
              <div key={t.id} className="list-row">
                <div><strong>{t.title}</strong> · {t.destination}<div style={{ fontSize: 12.5, color: 'var(--text-muted)' }}>{t.diary.slice(0, 70)}</div></div>
                <span className="badge">¥{t.total_cost}</span>
              </div>
            ))}
          </div>
        </div>
      )}

      {sub === 'documents' && (
        <div className="grid-2">
          <div className="card">
            <div className="card-title"><span>归档重要文件</span></div>
            <form style={{ display: 'flex', flexDirection: 'column', gap: 10 }} onSubmit={async (e) => {
              e.preventDefault();
              await api('/api/documents', { method: 'POST', body: JSON.stringify(docForm) });
              setDocForm({ title: '', doc_category: 'identity', expires_at: '', ocr_text: '' });
              loadSub('documents');
            }}>
              <input className="input" placeholder="文件标题" value={docForm.title} onChange={(e) => setDocForm({ ...docForm, title: e.target.value })} required />
              <div className="grid-2">
                <select className="select" value={docForm.doc_category} onChange={(e) => setDocForm({ ...docForm, doc_category: e.target.value })}>
                  <option value="identity">身份证件</option>
                  <option value="contract">合同协议</option>
                  <option value="receipt">票据发票</option>
                  <option value="medical">医疗体检</option>
                  <option value="certificate">证书执照</option>
                </select>
                <input className="input" placeholder="有效期至" value={docForm.expires_at} onChange={(e) => setDocForm({ ...docForm, expires_at: e.target.value })} />
              </div>
              <textarea className="textarea" placeholder="OCR 文本 / 摘要备注" value={docForm.ocr_text} onChange={(e) => setDocForm({ ...docForm, ocr_text: e.target.value })} />
              <button className="btn btn-primary" type="submit">保存文件</button>
            </form>
          </div>
          <div className="card">
            <div className="card-title"><span>文件档案库 ({docs.length})</span></div>
            {docs.length === 0 ? <EmptyState text="暂无归档文件" /> : docs.map((d) => (
              <div key={d.id} className="list-row">
                <div><strong>{d.title}</strong> <span className="badge">{d.doc_category}</span><div style={{ fontSize: 12, color: 'var(--text-muted)' }}>{d.ocr_text.slice(0, 60)}</div></div>
                <span style={{ fontSize: 12 }}>{d.expires_at || '长期'}</span>
              </div>
            ))}
          </div>
        </div>
      )}
    </div>
  );
}

export interface CachedRecord {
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
  offline_pending?: boolean;
}

const RECORDS_KEY = 'mimi_offline_records_v1';
const DASHBOARD_KEY = 'mimi_offline_dashboard_v1';

export function getCachedRecords(): CachedRecord[] {
  try {
    const raw = localStorage.getItem(RECORDS_KEY);
    return raw ? (JSON.parse(raw) as CachedRecord[]) : [];
  } catch {
    return [];
  }
}

export function saveCachedRecords(records: CachedRecord[]) {
  try {
    localStorage.setItem(RECORDS_KEY, JSON.stringify(records.slice(0, 300)));
  } catch {
    // Ignore quota errors
  }
}

export function addOfflineRecord(input: {
  record_type: string;
  title: string;
  content: string;
  location_name: string;
  category: string;
  mood: string;
  tags: string[];
}): CachedRecord {
  const now = new Date().toISOString();
  const rec: CachedRecord = {
    id: crypto.randomUUID ? crypto.randomUUID() : `local-${Date.now()}`,
    record_type: input.record_type || 'text',
    title: input.title || '',
    content: input.content,
    occurred_at: now,
    location_name: input.location_name || '',
    tags_json: JSON.stringify(input.tags || []),
    category: input.category || '日常',
    mood: input.mood || '',
    is_favorite: 0,
    is_private: 0,
    version: 1,
    offline_pending: true,
  };
  const list = [rec, ...getCachedRecords()];
  saveCachedRecords(list);
  return rec;
}

export function getCachedDashboard<T>(): T | null {
  try {
    const raw = localStorage.getItem(DASHBOARD_KEY);
    return raw ? (JSON.parse(raw) as T) : null;
  } catch {
    return null;
  }
}

export function saveCachedDashboard(data: unknown) {
  try {
    localStorage.setItem(DASHBOARD_KEY, JSON.stringify(data));
  } catch {
    // Ignore
  }
}

export function buildLocalFallbackDashboard() {
  const today = new Date().toISOString().slice(0, 10);
  const recs = getCachedRecords();
  const todayRecs = recs.filter((r) => r.occurred_at.startsWith(today));
  return {
    today,
    weather: { status: '离线模式（本地优先）', city: '本地' },
    today_records_count: todayRecs.length,
    today_media_count: 0,
    today_expense: 0,
    today_tasks: [],
    recent_records: recs.slice(0, 8),
    on_this_day: [],
    health_summary: { sleep: null, exercise: null, weight: null },
    ai_insights: [],
    week_overview: { records_count: recs.length },
    month_overview: { records_count: recs.length, expense_total: 0 },
  };
}

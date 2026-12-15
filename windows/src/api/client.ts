const envBase = (import.meta as unknown as { env: Record<string, string> }).env?.VITE_API_BASE;
const isDevVite = typeof window !== 'undefined' && window.location.port === '5173';
const isSameBackend = typeof window !== 'undefined' && window.location.port === '19527';

export const API_BASE = envBase || (isDevVite || isSameBackend ? '' : 'http://127.0.0.1:19527');

export async function api<T = unknown>(path: string, opts: RequestInit = {}): Promise<T> {
  const res = await fetch(`${API_BASE}${path}`, {
    headers: {
      'Content-Type': 'application/json',
      ...(opts.headers || {}),
    },
    ...opts,
  });

  const contentType = res.headers.get('content-type') || '';
  const text = await res.text();
  if (!contentType.includes('application/json')) {
    throw new Error(`本地服务未返回 JSON（可能未启动 http://127.0.0.1:19527 服务）：${text.slice(0, 60)}`);
  }

  let data: Record<string, unknown>;
  try {
    data = JSON.parse(text);
  } catch {
    throw new Error(`响应解析失败：${text.slice(0, 80)}`);
  }

  if (!res.ok) {
    throw new Error((data.error as string) || `请求失败 (${res.status})`);
  }
  return data as T;
}

export const RECORD_TYPES = [
  { value: 'text', label: '文字记录' },
  { value: 'photo', label: '照片记录' },
  { value: 'video', label: '视频记录' },
  { value: 'voice', label: '语音记录' },
  { value: 'file', label: '文件记录' },
  { value: 'location', label: '位置记录' },
  { value: 'event', label: '事件记录' },
  { value: 'mood', label: '心情记录' },
  { value: 'inspiration', label: '灵感记录' },
  { value: 'work', label: '工作记录' },
  { value: 'family', label: '家庭记录' },
  { value: 'expense', label: '消费记录' },
  { value: 'exercise', label: '运动记录' },
  { value: 'diet', label: '饮食记录' },
  { value: 'sleep', label: '睡眠记录' },
  { value: 'custom', label: '自定义类型' },
];

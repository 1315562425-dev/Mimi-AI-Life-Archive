const envBase = (import.meta as unknown as { env: Record<string, string> }).env?.VITE_API_BASE;
const isDevVite = typeof window !== 'undefined' && window.location.port === '5173';
const isSameBackend = typeof window !== 'undefined' && window.location.port === '19527';

export const API_BASE = envBase || (isDevVite || isSameBackend ? '' : 'http://127.0.0.1:19527');

export interface NetworkLogEntry {
  time: string;
  path: string;
  error: string;
}

const networkLogs: NetworkLogEntry[] = [];
let backendOnline = true;
const listeners = new Set<(online: boolean) => void>();

export function isBackendOnline() {
  return backendOnline;
}

export function onBackendStatusChange(cb: (online: boolean) => void) {
  listeners.add(cb);
  return () => {
    listeners.delete(cb);
  };
}

function setOnline(val: boolean) {
  if (backendOnline !== val) {
    backendOnline = val;
    listeners.forEach((cb) => cb(val));
  }
}

export function getNetworkLogs(): NetworkLogEntry[] {
  return [...networkLogs];
}

function recordError(path: string, message: string) {
  networkLogs.unshift({ time: new Date().toISOString(), path, error: message });
  if (networkLogs.length > 30) networkLogs.pop();
}

export async function api<T = unknown>(
  path: string,
  opts: RequestInit & { retries?: number; timeoutMs?: number } = {}
): Promise<T> {
  const { retries = 2, timeoutMs = 10000, ...fetchOpts } = opts;
  const url = `${API_BASE}${path}`;

  let lastErr: Error = new Error('未知网络错误');
  for (let attempt = 0; attempt <= retries; attempt++) {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), timeoutMs);
    try {
      const res = await fetch(url, {
        headers: {
          'Content-Type': 'application/json',
          ...(fetchOpts.headers || {}),
        },
        signal: controller.signal,
        ...fetchOpts,
      });
      clearTimeout(timer);

      const contentType = res.headers.get('content-type') || '';
      const text = await res.text();
      if (!contentType.includes('application/json')) {
        throw new Error(`服务端未返回 JSON (${res.status})：${text.slice(0, 60)}`);
      }

      let data: Record<string, unknown>;
      try {
        data = JSON.parse(text);
      } catch {
        throw new Error(`JSON 解析失败：${text.slice(0, 80)}`);
      }

      if (!res.ok) {
        throw new Error((data.error as string) || `请求失败 (${res.status})`);
      }

      setOnline(true);
      return data as T;
    } catch (err: unknown) {
      clearTimeout(timer);
      const e = err as Error;
      if (e.name === 'AbortError') {
        lastErr = new Error(`请求超时 (${timeoutMs}ms)：${path}`);
      } else if (e.message === 'Failed to fetch' || e.name === 'TypeError') {
        lastErr = new Error(`本地服务未连接 (${API_BASE || '当前主机'})，已切换离线模式`);
      } else {
        lastErr = e;
      }

      if (attempt < retries && (e.message === 'Failed to fetch' || e.name === 'TypeError')) {
        await new Promise((r) => setTimeout(r, 400 * (attempt + 1)));
        continue;
      }
      break;
    }
  }

  setOnline(false);
  recordError(path, lastErr.message);
  throw lastErr;
}

export async function checkBackendHealth(): Promise<boolean> {
  try {
    await api('/api/healthz', { retries: 0, timeoutMs: 2500 });
    return true;
  } catch {
    return false;
  }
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

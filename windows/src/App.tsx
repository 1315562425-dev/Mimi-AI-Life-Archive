import React, { useEffect, useState } from 'react';
import {
  BookOpen,
  Brain,
  Compass,
  FolderHeart,
  Home,
  Image as ImageIcon,
  Layers,
  Moon,
  Settings,
  Sun,
} from 'lucide-react';
import { checkBackendHealth, isBackendOnline, onBackendStatusChange } from './api/client';
import { DashboardView } from './views/DashboardView';
import { RecordsView } from './views/RecordsView';
import { MediaSearchView } from './views/MediaSearchView';
import { LifeCentersView } from './views/LifeCentersView';
import { AIBrainView } from './views/AIBrainView';
import { MuseumView } from './views/MuseumView';
import { ButlerView } from './views/ButlerView';
import { SystemView } from './views/SystemView';

const NAV_ITEMS = [
  { id: 'home', label: '人生首页', icon: Home },
  { id: 'records', label: '全能记录', icon: BookOpen },
  { id: 'media', label: '媒体与搜索', icon: ImageIcon },
  { id: 'centers', label: '生活中心', icon: Layers },
  { id: 'ai', label: 'AI 人生大脑', icon: Brain },
  { id: 'museum', label: '回忆博物馆', icon: FolderHeart },
  { id: 'butler', label: 'AI 人生管家', icon: Compass },
  { id: 'system', label: '同步与系统', icon: Settings },
];

export function App() {
  const [tab, setTab] = useState('home');
  const [theme, setTheme] = useState(() => localStorage.getItem('mimi-theme') || 'light');
  const [online, setOnline] = useState(() => isBackendOnline());

  useEffect(() => {
    document.documentElement.setAttribute('data-theme', theme);
    localStorage.setItem('mimi-theme', theme);
  }, [theme]);

  useEffect(() => {
    return onBackendStatusChange(setOnline);
  }, []);

  const toggleTheme = () => setTheme((t) => (t === 'dark' ? 'light' : 'dark'));
  const currentTitle = NAV_ITEMS.find((n) => n.id === tab)?.label || '咪咪 AI 人生档案';

  return (
    <div className="app-shell">
      <aside className="sidebar">
        <div className="brand">
          <h1>咪咪 AI 人生档案</h1>
          <p>Windows 桌面管理端 · v1.0</p>
        </div>
        {NAV_ITEMS.map((item) => {
          const Icon = item.icon;
          return (
            <button
              key={item.id}
              className={`nav-item ${tab === item.id ? 'active' : ''}`}
              onClick={() => setTab(item.id)}
            >
              <Icon size={17} />
              <span>{item.label}</span>
            </button>
          );
        })}
      </aside>

      <div className="main-area">
        <header className="topbar">
          <div style={{ fontWeight: 600, fontSize: 15 }}>{currentTitle}</div>
          <div style={{ display: 'flex', gap: 10, alignItems: 'center' }}>
            <button
              className="btn"
              style={{ padding: '4px 10px', fontSize: 12 }}
              onClick={() => checkBackendHealth()}
              title="点击检测本地 SQLite 服务状态"
            >
              {online ? '● 本地 SQLite 已连接' : '○ 离线模式（点此重连）'}
            </button>
            <button className="btn" onClick={toggleTheme} title="切换深浅模式">
              {theme === 'dark' ? <Sun size={15} /> : <Moon size={15} />}
              <span>{theme === 'dark' ? '浅色' : '深色'}</span>
            </button>
          </div>
        </header>

        <main className="content-scroll">
          {tab === 'home' && <DashboardView onNavigate={setTab} />}
          {tab === 'records' && <RecordsView />}
          {tab === 'media' && <MediaSearchView />}
          {tab === 'centers' && <LifeCentersView />}
          {tab === 'ai' && <AIBrainView />}
          {tab === 'museum' && <MuseumView />}
          {tab === 'butler' && <ButlerView />}
          {tab === 'system' && <SystemView theme={theme} onToggleTheme={toggleTheme} />}
        </main>
      </div>
    </div>
  );
}
export default App;

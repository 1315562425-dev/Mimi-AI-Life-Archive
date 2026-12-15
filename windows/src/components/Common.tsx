import React from 'react';

export function EmptyState({ text }: { text: string }) {
  return <div className="empty-state">{text}</div>;
}

export function ErrorBanner({ message, onClose }: { message: string | null; onClose?: () => void }) {
  if (!message) return null;
  return (
    <div className="error-banner" style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
      <span>{message}</span>
      {onClose && (
        <button className="btn" style={{ padding: '2px 8px' }} onClick={onClose}>
          关闭
        </button>
      )}
    </div>
  );
}

export function LoadingView({ label = '加载中...' }: { label?: string }) {
  return <div className="empty-state">{label}</div>;
}

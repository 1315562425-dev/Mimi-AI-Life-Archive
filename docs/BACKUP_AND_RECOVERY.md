# 咪咪 AI 人生档案 1.0 — 数据备份、恢复与安全说明

## 1. 本地优先与数据完整性
- 所有数据默认保存在本地 SQLite 数据库（WAL 模式）：
  - Windows：`windows/data/mimi-life-archive.db`
  - iPhone：App Documents 目录 `mimi-life-archive.sqlite`
- 每条记录均保存 `record_versions` 历史版本，删除操作默认进入回收站（`deleted_at`），可随时恢复。
- AI 自动整理结果保存在独立的 `ai_annotations` 与 `ai_memories` 表中，绝不修改或覆盖用户原始记录。

## 2. 加密备份与恢复 (`.mimi-backup`)
- 加密算法：PBKDF2-HMAC-SHA256（100,000 次迭代派生密钥）+ AES-256-GCM 认证加密 + SHA-256 整体校验。
- **导出**：在 Windows「同步与系统」或 iPhone「我的」中输入密码点击导出，生成 `.mimi-backup` 文件。
- **恢复**：输入正确密码选择 `.mimi-backup` 文件，系统验证 AuthTag 与 SHA-256 后在事务中恢复全部数据。

## 3. 私密记录与模型隐私边界
- 标记为「私密加密记录」的内容使用独立密码加密存储在 `encrypted_payload` 中，不进入 FTS5 索引。
- 云端 AI 模型默认 `allow_private_data = 0`，未授权时不会将私密记录发送至云端。

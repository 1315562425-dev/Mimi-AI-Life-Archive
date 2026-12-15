# 咪咪 AI 人生档案 1.0 — 双端增量同步与加密备份协议

## 1. 设计原则
- **本地优先 (Local-First)**：iPhone 与 Windows 均拥有完整的本地 SQLite 数据库，离线时所有功能 100% 可用。
- **统一主键与版本**：所有业务表使用 UUID v4 (`id`)，并携带 `sync_version`（单调递增逻辑版本）、`updated_at`（ISO-8601 UTC）、`device_id`、`deleted_at`（软删除时间戳）和 `checksum`（SHA-256）。
- **AI 与原始数据隔离**：AI 自动生成的内容存放在 `ai_annotations` 与 `ai_memories`，绝不覆盖用户原始 `records`。

## 2. 局域网设备配对 (LAN Pairing)
1. Windows 桌面端启动本地 HTTP 同步服务（默认端口 `19527`），生成 6 位数字配对码（PIN）。
2. iPhone 端输入 Windows 局域网 IP + 端口 + 6 位 PIN，调用 `POST /api/sync/pair`。
3. 双方交换 `device_id` 与 `pairing_token`（服务端仅存储 SHA-256 哈希）。后续所有同步请求均需在 Header 携带 `X-Mimi-Device-Id` 与 `X-Mimi-Sync-Token`。

## 3. 增量双向同步流程 (`POST /api/sync/delta`)
1. 客户端发送：
   - `since_sync_version`: 上次从该对端拉取到的最大 `sync_version`
   - `changes`: 本地自上次同步后新增/修改/软删除的记录数组 `{ table_name, record_id, sync_version, updated_at, checksum, payload }`
2. 服务端处理：
   - 对每条远端变更：
     - 若本地不存在 -> 插入。
     - 若本地存在且 `local.checksum == remote.checksum` -> 跳过。
     - 若本地存在且本地自上次同步后未修改 -> 更新为远端版本。
     - 若本地与远端**同时被修改**（双端冲突）-> 写入 `record_conflicts` 表，保留本地版本并记录 `conflicts_count`，由用户在 UI 选择保留本地、保留远端或保留两份。
   - 查询本地 `sync_version > since_sync_version` 的变更返回给客户端。
3. 双方记录 `sync_logs` 并更新 `sync_devices.last_sync_at` 与 `last_sync_version`。

## 4. 媒体文件断点续传与完整性校验
- **上传**: `PUT /api/sync/media/:id/chunk` 支持 `Content-Range: bytes <start>-<end>/<total>` 与 `X-Media-Sha256`。
  - 查询已上传偏移量：`GET /api/sync/media/:id/status` 返回 `{ uploaded_bytes, completed, sha256 }`。
  - 上传完成后服务端校验整个文件 SHA-256，匹配后落盘并标记可用。
- **下载**: `GET /api/sync/media/:id` 支持标准 HTTP `Range: bytes=<offset>-` 断点续传。

## 5. 加密备份格式 (`.mimi-backup`)
- 使用 PBKDF2-HMAC-SHA256（100,000 次迭代）从用户密码派生 256 位密钥。
- 使用 AES-256-GCM 加密打包 JSON（包含所有 SQLite 表数据 + 媒体清单与 Base64/独立媒体包），头部附带盐值 (16B)、IV (12B)、AuthTag (16B) 与整体 SHA-256 校验码。
- 恢复时先验证 AuthTag 与密码正确性，再在 SQLite 事务中执行恢复。

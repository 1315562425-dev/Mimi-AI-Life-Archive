# 咪咪 AI 人生档案 1.0 — 完整测试报告

## 测试环境
- 操作系统：Windows (Node.js v26.13.1, npm 11.20.0)
- 数据库引擎：SQLite (`node:sqlite` DatabaseSync, WAL + FTS5)

## 1. 后端与全阶段业务集成测试 (`windows/server/server.test.mjs`)
执行命令：`node --test windows/server/server.test.mjs`
结果：**PASS (1/1)**，覆盖以下实测项：
- 数据库迁移 (`001_initial.sql`, `002_fts_and_indexes.sql`) 与健康检查 `/api/healthz`
- 记录 CRUD、历史版本 (`version = 2`)、FTS5 全文搜索、软删除、回收站恢复
- 私密记录 AES-256-GCM 加密、错误密码拦截 (403) 与正确密码解锁
- 媒体上传与 SHA-256 重复文件自动识别
- 健康指标、家庭人物、财务账户余额自动扣减、资产、旅行、文件 CRUD
- AI 自动整理（验证原始 `records.content` 未被篡改，结果独立存入 `ai_annotations`）、AI 人生问答
- 人生记忆博物馆纪录片生成
- 目标进度更新、习惯连续打卡 (`current_streak = 1`)、任务、决策、主动观察员扫描、自动化完整性校验 (`integrity_check`)
- 局域网设备配对 (PIN) 与双向增量同步 (`/api/sync/delta`)
- `.mimi-backup` 加密导出、错误密码拒绝与正确密码事务恢复

## 2. Windows 前端构建验证 (`windows/`)
执行命令：`npm.cmd run build` (`tsc -b && vite build`)
结果：**PASS**，TypeScript 严格模式编译通过，生成 `windows/dist/` 生产静态包。

## 3. 未在当前主机直接编译的产物说明
- **Windows Tauri 原生 `.exe/.msi` 安装包**：当前 Windows 主机未安装 Rust (`cargo`) 与 MSVC Build Tools，已配置 `windows/src-tauri/` 与 `.github/workflows/build-windows-tauri.yml`（当前提供 `windows/start-desktop.bat` 直接运行完整本地桌面版）。
- **iPhone 原生 `.ipa`**：当前主机为 Windows，缺少 macOS + Xcode 环境，无法直接运行 `xcodebuild`。已完成全部原生 SwiftUI 源码、`project.yml`、`ios/scripts/build_trollstore_ipa.sh` 与 `.github/workflows/build-ios-ipa.yml`。

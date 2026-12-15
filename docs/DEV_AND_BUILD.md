# 咪咪 AI 人生档案 1.0 — 开发与构建说明

## 1. 本地运行 Windows 版（立即可用）
前置依赖：Node.js 22+（推荐 24/26，内置 `node:sqlite`）。
```powershell
cd windows
npm.cmd install
npm.cmd run build
node server/server.mjs
```
浏览器访问 `http://127.0.0.1:19527`，或直接运行 `windows/start-desktop.bat` 以桌面窗口模式启动。

## 2. 构建 Windows Tauri 安装包 (.exe / .msi)
需在安装有 **Rust (`rustup`)** 与 **Visual Studio C++ Build Tools (MSVC)** 的 Windows 环境执行，或推送到 GitHub 触发 `.github/workflows/build-windows-tauri.yml`：
```powershell
cd windows
npm.cmd run build
cargo tauri build
```
安装包输出路径：`windows/src-tauri/target/release/bundle/nsis/` 与 `msi/`。

## 3. 构建 iPhone 原生 TrollStore IPA
> **重要说明**：TrollStore 仅负责在 iPhone 上安装 IPA，不负责编译。iOS 原生 Swift 项目必须在 **macOS + Xcode 15+** 环境下编译。当前开发机为 Windows，无法直接运行 `xcodebuild`。

已为您准备好两种可执行的编译方案：
1. **在 Mac 上本地编译**：
   ```bash
   chmod +x ios/scripts/build_trollstore_ipa.sh
   ./ios/scripts/build_trollstore_ipa.sh
   ```
   产物：`ios/MimiLifeArchive-TrollStore.ipa`（通过 AirDrop/文件发送至 iPhone 后使用 TrollStore 安装）。
2. **使用 GitHub Actions 远程 Mac 云编译**：
   推送代码至 GitHub，在 Actions 中运行 `Build iOS TrollStore IPA`（基于 `macos-15`），编译完成后直接下载 `MimiLifeArchive-TrollStore-IPA` 产物。

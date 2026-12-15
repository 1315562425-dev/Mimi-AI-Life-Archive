#!/usr/bin/env bash
set -euo pipefail

# 咪咪 AI 人生档案 1.0 - macOS + Xcode TrollStore IPA 构建脚本
cd "$(dirname "$0")/.."

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "正在安装 xcodegen..."
  brew install xcodegen
fi

echo "1. 生成 Xcode 工程..."
xcodegen generate

echo "2. 编译无签名 Release Archive (iphoneos / arm64)..."
xcodebuild \
  -project MimiLifeArchive.xcodeproj \
  -scheme MimiLifeArchive \
  -configuration Release \
  -sdk iphoneos \
  -destination "generic/platform=iOS" \
  -archivePath build/MimiLifeArchive.xcarchive \
  archive \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY=""

APP_PATH="build/MimiLifeArchive.xcarchive/Products/Applications/MimiLifeArchive.app"
if [ ! -d "$APP_PATH" ]; then
  echo "错误：未找到编译产物 $APP_PATH"
  exit 1
fi

echo "3. 打包为 TrollStore IPA..."
rm -rf build/ipa build/Mimi-AI-Life-Archive.ipa
mkdir -p build/ipa/Payload
cp -R "$APP_PATH" build/ipa/Payload/
(cd build/ipa && zip -r ../Mimi-AI-Life-Archive.ipa Payload)

echo "=== IPA 目录结构 ==="
unzip -l build/Mimi-AI-Life-Archive.ipa
echo "=== Mach-O 架构信息 ==="
file build/ipa/Payload/MimiLifeArchive.app/MimiLifeArchive
echo "构建成功: $(pwd)/build/Mimi-AI-Life-Archive.ipa"

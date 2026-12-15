@echo off
chcp 65001 >nul
cd /d "%~dp0"
echo 正在启动 咪咪 AI 人生档案 1.0 本地服务...
start "" /B node server\server.mjs
timeout /t 2 /nobreak >nul
start "" msedge --app=http://127.0.0.1:19527

@echo off
chcp 65001 >nul
set PYTHONUTF8=1
title XiaoAI Gateway
cd /d %~dp0

rem 依赖自检：没装 websockets 就提示先跑一键安装
python -c "import websockets" >nul 2>&1
if %errorlevel% neq 0 (
    echo [X] 缺少依赖 websockets。
    echo     请先双击「启动菜单.bat」选 [1] 一键安装，再运行本文件。
    echo.
    pause
    exit /b 1
)

rem Check for admin rights; self-elevate so the gateway can close elevated processes
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Requesting administrator rights...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
python app.py
pause

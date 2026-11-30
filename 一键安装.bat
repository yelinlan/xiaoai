@echo off
chcp 65001 >nul
set PYTHONUTF8=1
title 小爱语音遥控 - 一键安装
cd /d %~dp0

rem 提权后只执行防火墙这一步（由主流程重新拉起）
if "%1"=="/firewall" goto do_firewall

echo ============================================================
echo   小爱语音遥控电脑  ·  一键安装
echo ============================================================
echo.

rem ---- 1. 检查 Python ----
python --version >nul 2>&1
if %errorlevel% neq 0 (
    echo [X] 没找到 Python，或安装时没勾选 "Add python.exe to PATH"。
    echo.
    echo     请先安装 Python 3.10 以上：https://www.python.org/downloads/
    echo     安装第一屏务必勾选 "Add python.exe to PATH"，装完重新双击本文件。
    echo.
    pause
    exit /b 1
)
for /f "tokens=2" %%v in ('python --version 2^>^&1') do echo [OK] Python %%v

rem ---- 2. 安装依赖 websockets ----
echo.
echo [2/4] 安装依赖 websockets ...
python -m pip install websockets -i https://pypi.tuna.tsinghua.edu.cn/simple
if %errorlevel% neq 0 (
    echo     镜像源失败，换官方源重试 ...
    python -m pip install websockets
)
python -c "import websockets" >nul 2>&1
if %errorlevel% neq 0 (
    echo [X] websockets 安装失败，请检查网络后重试。
    pause
    exit /b 1
)
echo [OK] websockets 已就绪

rem ---- 3. 扫描本机应用，自动填写路径 ----
echo.
echo [3/4] 扫描本机已安装应用，自动填写 config.json 任务路径 ...
python setup_apps.py

rem ---- 4. 防火墙放行（需要管理员权限）----
echo.
echo [4/4] 配置防火墙（放行 4399 端口）...
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo     正在请求管理员权限，完成防火墙配置后即可启动 ...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs -ArgumentList '/firewall'"
    goto :done
)
:do_firewall
netsh advfirewall firewall show rule name="open-xiaoai-gateway" >nul 2>&1
if %errorlevel% equ 0 (
    echo [OK] 防火墙规则已存在，跳过
) else (
    netsh advfirewall firewall add rule name="open-xiaoai-gateway" dir=in action=allow protocol=TCP localport=4399 >nul
    echo [OK] 防火墙规则已添加
)
pause
exit /b 0

:done
echo.
echo 安装完成！请在弹出的管理员窗口里完成防火墙配置后，
echo 双击 start.bat 启动网关（音箱刷机/装 client 教程见 docs\DEPLOY.md）。
echo.
pause
exit /b 0

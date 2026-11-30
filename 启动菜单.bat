@echo off
chcp 936 >nul
set PYTHONUTF8=1
title 小爱语音遥控 - 启动菜单
cd /d %~dp0

if "%1"=="/firewall" goto FW_ADMIN
if "%1"=="/autostart" goto SU_DO_CREATE
if "%1"=="/noautostart" goto SU_DO_DELETE

:MENU
cls
echo ============================================================
echo              小爱语音遥控电脑  -  启动菜单
echo ============================================================
echo.
echo   前提：小爱音箱已刷 open-xiaoai 固件 + 装好转发 client，
echo         音箱与电脑连同一个 WiFi。
echo   刷机教程：https://github.com/idootop/open-xiaoai/blob/main/docs/flash.md
echo   （刷机有变砖风险，本项目不重复这一步）
echo.
echo  ------------------------------------------------------------
echo    [1] 检查 / 安装 Python
echo    [2] 安装依赖
echo    [3] 设置任务
echo    [4] 配置防火墙（放行 4399）
echo    [5] 启动网关
echo    [6] 自测（不需要音箱）
echo    [7] 开机自启（任务计划程序）
echo    [0] 退出
echo  ------------------------------------------------------------
echo.
set /p choice=  请输入序号后回车：

if "%choice%"=="1" goto PYTHON
if "%choice%"=="2" goto DEPS
if "%choice%"=="3" goto TASKS
if "%choice%"=="4" goto FIREWALL
if "%choice%"=="5" goto STARTGW
if "%choice%"=="6" goto SELFTEST
if "%choice%"=="7" goto STARTUP
if "%choice%"=="0" goto END
echo  无效输入，请重试。
ping -n 3 127.0.0.1 >nul
goto MENU

rem ---------------- 1. Python ----------------
:PYTHON
cls
echo ========== [1] 检查 / 安装 Python ==========
echo.
python --version >nul 2>&1
if %errorlevel% equ 0 goto PY_OK
echo   [X] 未检测到 Python。
echo       需要 Python 3.10 或以上，安装第一屏务必勾选
echo       "Add python.exe to PATH"，装完重新打开本菜单。
echo.
set /p yn=  是否打开 Python 下载页？(Y/N):
if /i "%yn%"=="y" goto PY_OPEN
echo   已跳过。没有 Python 无法继续后面的步骤。
pause
goto MENU
:PY_OPEN
start https://www.python.org/downloads/
echo   已打开下载页。装完请重新双击本脚本，再选 [1] 确认。
pause
goto MENU
:PY_OK
for /f "tokens=2" %%v in ('python --version 2^>^&1') do echo   [OK] 已安装 Python %%v
echo.
pause
goto MENU

rem ---------------- 2. 依赖 ----------------
:DEPS
cls
echo ========== [2] 安装依赖 ==========
echo.
python --version >nul 2>&1
if %errorlevel% neq 0 goto DEPS_NOPY
echo   需要安装的依赖：
echo     - websockets   与音箱建立 WebSocket 通信，监听 4399 端口
echo.
echo   安装源：清华 PyPI 镜像（失败自动切官方源）
echo.
set /p yn=  是否现在安装？(Y/N):
if /i not "%yn%"=="y" goto DEPS_SKIP
echo.
echo   正在安装 websockets ...
python -m pip install websockets -i https://pypi.tuna.tsinghua.edu.cn/simple
if %errorlevel% neq 0 python -m pip install websockets
python -c "import websockets" >nul 2>&1
if %errorlevel% equ 0 goto DEPS_OK
echo   [X] 安装失败，请检查网络后重试。
pause
goto MENU
:DEPS_OK
echo   [OK] websockets 已就绪
pause
goto MENU
:DEPS_SKIP
echo   已跳过。
pause
goto MENU
:DEPS_NOPY
echo   [X] 未检测到 Python，请先执行菜单 [1]。
pause
goto MENU

rem ---------------- 3. 任务 ----------------
:TASKS
cls
echo ========== [3] 设置任务 ==========
echo.
echo   任务配置在 config.json 的「任务」区块：
echo     说 打开XX  -^> 启动程序或网站
echo     说 关闭XX  -^> 结束进程
echo     说 搜XX    -^> 用搜索引擎打开网页
echo   改完保存即可，下一句话生效。
echo.
echo   [a] 用记事本打开 config.json 手动编辑（加应用 / 加网站）
echo   [b] 扫描本机程序，自动填写应用路径
echo   [c] 返回上级菜单
echo.
set /p t=  请选择：
if "%t%"=="a" goto TASK_EDIT
if "%t%"=="b" goto TASK_SCAN
goto MENU
:TASK_EDIT
start notepad config.json
echo   已用记事本打开 config.json。
pause
goto MENU
:TASK_SCAN
python --version >nul 2>&1
if %errorlevel% neq 0 goto DEPS_NOPY
python setup_apps.py
pause
goto MENU

rem ---------------- 4. 防火墙 ----------------
:FIREWALL
cls
echo ========== [4] 配置防火墙 ==========
echo.
echo   放行 4399 端口，音箱才能连上电脑（需要管理员权限）。
echo   已经配置过可以直接跳过。
echo.
set /p yn=  是否配置？(Y/N):
if /i not "%yn%"=="y" goto MENU
net session >nul 2>&1
if %errorlevel% equ 0 goto FW_ADMIN
echo   正在请求管理员权限，请在弹出的窗口里完成 ...
powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs -ArgumentList '/firewall'"
goto MENU
:FW_ADMIN
netsh advfirewall firewall show rule name="open-xiaoai-gateway" >nul 2>&1
if %errorlevel% equ 0 goto FW_EXISTS
netsh advfirewall firewall add rule name="open-xiaoai-gateway" dir=in action=allow protocol=TCP localport=4399 >nul
echo   [OK] 防火墙规则已添加
goto FW_END
:FW_EXISTS
echo   [OK] 防火墙规则已存在，跳过
:FW_END
pause
if "%1"=="/firewall" exit /b 0
goto MENU

rem ---------------- 5. 启动网关 ----------------
:STARTGW
cls
echo ========== [5] 启动网关 ==========
echo.
python -c "import websockets" >nul 2>&1
if %errorlevel% neq 0 goto START_NOPY
rem 检测 4399 端口是否已被监听（网关可能已在运行）
set "RUNPID="
for /f "tokens=5" %%a in ('netstat -ano ^| findstr ":4399" ^| findstr "LISTENING"') do set "RUNPID=%%a"
if defined RUNPID goto ALREADY_RUN

echo   正在启动网关（自动提权）...
echo   看到日志出现 "音箱已连接" 就可以说话了。
echo   停止：按 Ctrl+C 或关闭窗口。
echo.
call start.bat
goto MENU

:ALREADY_RUN
echo   [!] 网关已经在运行（PID %RUNPID%），不用重复启动。
echo.
set /p yn=  是否先停止旧进程再重新启动？(Y/N):
if /i not "%yn%"=="y" goto MENU
taskkill /pid %RUNPID% /f >nul 2>&1
ping -n 2 127.0.0.1 >nul
echo   已停止旧进程，正在重新启动 ...
call start.bat
goto MENU

:START_NOPY
echo   [X] 尚未就绪，请先执行菜单 [1] 和 [2]。
pause
goto MENU

rem ---------------- 7. 开机自启（任务计划程序） ----------------
:STARTUP
cls
echo ========== [7] 开机自启（任务计划程序） ==========
echo.
schtasks /query /tn "XiaoAI-Gateway" >nul 2>&1
if %errorlevel% equ 0 goto SU_EXISTS
echo   当前状态：未配置
echo.
echo   [a] 设置开机自启（创建计划任务）
echo   [b] 返回菜单
set /p t=  请选择：
if "%t%"=="a" goto SU_CREATE_ASK
goto MENU

:SU_CREATE_ASK
echo   正在请求管理员权限，请在弹出的窗口里确认 ...
powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs -ArgumentList '/autostart'"
goto MENU

:SU_EXISTS
echo   当前状态：已配置（登录时以最高权限启动网关，无黑窗口）
echo.
echo   [a] 撤销开机自启（删除计划任务）
echo   [b] 返回菜单
set /p t=  请选择：
if "%t%"=="a" goto SU_DEL_ASK
goto MENU

:SU_DEL_ASK
echo   正在请求管理员权限，请在弹出的窗口里确认 ...
powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs -ArgumentList '/noautostart'"
goto MENU

rem ---------------- 6. 自测 ----------------
:SELFTEST
cls
echo ========== [6] 自测（不需要音箱）==========
echo.
python --version >nul 2>&1
if %errorlevel% neq 0 goto DEPS_NOPY
set /p q=  请输入测试指令（直接回车 = 打开QQ）：
if "%q%"=="" set q=打开QQ
python selftest.py %q%
pause
goto MENU

rem ---------------- 提权后执行：创建/删除开机自启任务 ----------------
:SU_DO_CREATE
python -c "import sys,os; print(os.path.join(os.path.dirname(sys.executable),'pythonw.exe'))" > "%TEMP%\_pyw.txt" 2>nul
set /p PYW=<"%TEMP%\_pyw.txt"
del "%TEMP%\_pyw.txt" 2>nul
if not exist "%PYW%" (
  echo   [X] 找不到 pythonw.exe，无法创建无窗口任务。
  goto SU_DO_END
)
schtasks /create /tn "XiaoAI-Gateway" /tr "\"%PYW%\" \"%~dp0app.py\"" /sc onlogon /rl highest /f >nul
if %errorlevel% equ 0 (
  echo   [OK] 已创建开机自启任务 XiaoAI-Gateway
  echo       下次登录 Windows 会自动启动网关（无黑窗口）。
) else (
  echo   [X] 创建失败，请检查管理员权限。
)
goto SU_DO_END

:SU_DO_DELETE
schtasks /delete /tn "XiaoAI-Gateway" /f >nul
if %errorlevel% equ 0 (
  echo   [OK] 已关闭开机自启（任务已删除）
) else (
  echo   [X] 删除失败，可能任务不存在或权限不足。
)

:SU_DO_END
echo.
pause
exit /b 0

rem ---------------- 退出 ----------------
:END
echo 已退出。
ping -n 2 127.0.0.1 >nul
exit /b 0

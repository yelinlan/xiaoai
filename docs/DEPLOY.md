# 部署与排障参考

> 项目简介、配置说明见 [README](../README.md)。本文假设**音箱已刷好 open-xiaoai 固件**（刷机教程见[官方教程](https://github.com/idootop/open-xiaoai/blob/main/docs/flash.md)）。

## 首次部署（音箱已刷机）

1. SSH 进音箱（账号 `root`，默认密码 `open-xiaoai`），确认 client 已装：

   ```shell
   ls /data/open-xiaoai/server.txt
   ```

   没装就执行：

   ```shell
   mkdir -p /data/open-xiaoai
   echo 'ws://你的电脑IP:4399' > /data/open-xiaoai/server.txt
   curl -sSfL https://gitee.com/idootop/artifacts/releases/download/open-xiaoai-client/init.sh | sh
   ```

   写错 IP 没关系，网关启动后会自动改写指向并托管 client 的启停。

2. 电脑端：安装 Python 3.10+（勾选 Add to PATH）→ 把 `config.example.json` 复制为 `config.json`（模板已清空本机应用路径）→ 双击 `启动菜单.bat` 选 `[1] 一键安装`（装依赖、扫描应用路径填进 config.json、配防火墙）→ 选 `[4] 启动网关`（等价于双击 `start.bat`）。
3. 日志出现 `✅ 音箱已连接` 即可说话。`config.json` 里改音箱 SSH 密码后，重启网关生效。

## 配置

所有配置集中在 `config.json`，分五块：`网关`（端口/唤醒词/巡检/掐断原生）、`音箱`（SSH 账号密码）、`搜索`（引擎）、`放行`（交给小爱的指令）、`任务`（语音指令映射）。
「任务」改完下一句话生效；其他改动需重启网关。详见 README 的配置表。

应用路径扫描：

```bat
python tools/setup_apps.py
```

只读排查工具（列本网段设备、SSH 状态、音箱当前指向）：

```bat
python tools/find_speaker.py --ssh
```

不接音箱的自测：

```bat
python tools/selftest.py 打开QQ
```

## 开机自启（无黑窗口）

用 `pythonw.exe` 建计划任务。**先在「项目目录」（即含 `app.py` 的那个文件夹）的地址栏输入 `powershell` 回车**，打开 PowerShell 窗口，然后管理员身份运行：

```powershell
$dir = (Get-Location).Path                       # 当前项目目录，不用手改
$pythonw = (Get-Command python).Source -replace 'python.exe$', 'pythonw.exe'
$arg = '"' + (Join-Path $dir 'app.py') + '"'      # 拼出 app.py 绝对路径
$a = New-ScheduledTaskAction -Execute $pythonw -Argument $arg -WorkingDirectory $dir
$t = New-ScheduledTaskTrigger -AtLogOn
$p = New-ScheduledTaskPrincipal -UserId $env:USERNAME -RunLevel Highest
Register-ScheduledTask -TaskName XiaoAI-Gateway -Action $a -Trigger $t -Principal $p
```

> `$dir`、`$arg` 会自动取当前目录，无需替换任何占位符。若提示权限不足，用「以管理员身份运行」重新打开 PowerShell 再执行。

手动启动调试前先停掉计划任务，避免抢 4399 端口：

```powershell
Stop-ScheduledTask -TaskName XiaoAI-Gateway
```

## 故障排查

- **找不到音箱**：音箱是否通电连 WiFi → 是否同网段 → `python tools/find_speaker.py --ssh` 看指向。电脑 IP 变了网关会自愈，不用手动改。
- **识别到了但没执行**：对照 `config.json`「任务」里的名称/别名/正则；路径没填时「打开XX」无效（可跑 `python tools/setup_apps.py` 自动填）。
- **日志报 config.json 解析错误**：JSON 语法坏了（多/少逗号、引号），修好后重启。
- **语音被小爱原生抢答**：`config.json` 的 `网关.接管时掐断原生` 保持 `true`；放行指令（开电脑/煮饭等）不掐断，本来就该原生响应。
- **安全**：`config.json` 含明文密码，改成自己的密码后别推到公开仓库；`xiaoai_askpass.bat`、`speaker.json` 由程序运行时生成、已加入 `.gitignore`，不会入库。音箱 client 会执行网关发来的任意脚本，别让音箱指向陌生地址。

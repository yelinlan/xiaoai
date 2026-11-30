# 小爱语音遥控电脑

**前提：小爱音箱已刷好 open-xiaoai 固件、转发 client 可用，音箱与电脑在同一 WiFi。**
刷机教程见 [open-xiaoai 官方文档](https://github.com/idootop/open-xiaoai/blob/main/docs/flash.md)（有变砖风险），本项目不再重复这一步。

对小爱音箱说「小爱同学，打开 QQ」→ 电脑启动 QQ，音箱播报确认。支持打开/关闭应用、打开网站、语音搜索；其余语音照常走原生小爱。

## 启动

**第一次下载后**：先把 `config.example.json` 复制一份、改名为 `config.json`（模板里的本机应用路径已清空，避免带入别人的路径；复制后在菜单里跑一次「设置任务 → 扫描本机程序」自动填好你电脑上的路径）。`config.json` 含本机路径与明文密码，已排除出仓库、不会随代码分发。

**新手：双击 `启动菜单.bat`**，这是唯一入口，按提示选序号即可，不用记命令：

- `[1] 一键安装`：检查 Python → 装依赖 → 扫描应用路径 → 配防火墙，一次跑完
- `[2] 设置任务` / `[3] 配置防火墙`：单独重做某一步
- `[4] 启动网关`：启动前自动检测是否已在运行，避免重复抢端口
- `[5] 自测`（不用音箱）、`[6] 开机自启`（可一键配置/关闭）

依赖只有 `websockets`，已写进 `requirements.txt`，一键安装会用 `pip install -r requirements.txt` 装好。

老手可跳过菜单直接跑：

1. Windows + Python 3.10+，执行 `pip install -r requirements.txt`
2. 双击 `start.bat`（自动提权），日志出现 `✅ 音箱已连接` 即可说话
3. 网关会自动发现音箱、把转发目标指向本机、托管 client 重启；电脑换 IP 也会自愈

自测：`python tools/selftest.py 打开QQ`（不需要音箱）。
排查：`python tools/find_speaker.py --ssh`（只读，列本网段设备与音箱指向）。

## 文件结构

```
xiaoai-gateway/
├── 启动菜单.bat          ← 唯一入口，新手只需双击它
├── start.bat             ← 直接启动网关（菜单 [4] 内部调用，老手用）
├── app.py                ← 网关核心逻辑
├── config.example.json   ← 配置模板（干净，无本机路径）
├── config.json           ← 你的实际配置（只改这个文件）
├── requirements.txt      ← 依赖清单（只有 websockets）
├── tools/                ← 辅助脚本，日常不用管
│   ├── setup_apps.py     扫描本机程序、自动填应用路径
│   ├── selftest.py       不接音箱自测整条链路
│   ├── find_speaker.py   只读排查：找音箱、看指向
│   └── scan_apps.ps1     供 setup_apps.py 调用的扫描脚本
└── docs/
    └── DEPLOY.md         部署与排障详细参考
```

运行时会自动生成 `speaker.json`、`xiaoai_askpass.bat`、`gateway.log` 等文件（已在 `.gitignore` 中，不用手动建、也不用管）。

## 配置：只改一个文件 `config.json`

改完**保存即可**——「任务」下一句话生效；「网关/音箱/搜索/放行」需重启网关生效。

| 区块 | 作用 | 常用项 |
|---|---|---|
| `网关` | 端口、唤醒词、去重、巡检、掐断原生抢答 | `端口` `唤醒词` `接管时掐断原生` `巡检秒数` |
| `音箱` | SSH 账号密码（刷机默认 root / open-xiaoai） | `账号` `密码` |
| `搜索` | 语音搜索用哪个引擎 | `名称` `网址模板` |
| `放行` | 交给小爱原生、网关不插手的指令 | `动词` × `对象`、`独立` |
| `任务` | 语音指令 → 打开/关闭什么 | 见下 |

```json
{
  "网关": { "端口": 4399, "唤醒词": ["小爱同学", "喵喵"], "接管时掐断原生": true },
  "音箱": { "账号": "root", "密码": "open-xiaoai" },
  "搜索": { "名称": "百度", "网址模板": "https://www.baidu.com/s?wd={}" },
  "放行": { "动词": ["打开", "关闭"], "对象": ["电脑", "电饭锅"], "独立": ["煮饭"] },
  "任务": {
    "记事本": { "path": "C:\\Windows\\System32\\notepad.exe", "process": "notepad.exe", "aliases": ["notepad"], "patterns": ["记事本"] },
    "哔哩哔哩": { "url": "https://www.bilibili.com", "aliases": ["b站"] }
  }
}
```

## 任务：加应用 / 加网站

在 `任务` 里照抄一条改名字和字段即可：

| 字段 | 说明 |
|---|---|
| `path` | 本地程序路径（可用 `python tools/setup_apps.py` 自动扫描填写） |
| `process` | 进程名，用于「关闭XX」 |
| `url` | 网站地址，有它就算网站条目 |
| `cmd` | 自定义命令（少用） |
| `aliases` | 别名，精确匹配 |
| `patterns` | 正则表达式，自动忽略空格和大小写 |

说「打开XX」→ 启动；说「关闭XX」→ 结束进程；说「搜XX」→ 用上面的搜索引擎打开网页。
匹配不到会说「这个XX我还不会打开」。

`放行` 里的指令（如打开电脑、关闭电饭锅、煮饭）网关**完全不插手**：不执行、不播报、不掐断原生抢答，直接交给小爱自己处理。想加放行对象，往 `对象` 里加词即可。

## 注意

- `config.json` 里是**明文密码**：改成自己的密码后别 push 到公开仓库；建议 SSH 进音箱 `passwd` 改掉默认密码（`xiaoai_askpass.bat` 由程序自动维护，不用手改）
- 电脑关机或网关没跑时遥控无效，音箱原生功能不受影响
- 音箱 client 会执行网关发来的任意脚本，`server.txt` 只指向你自己的电脑

详细部署与开机自启见 [docs/DEPLOY.md](docs/DEPLOY.md)。

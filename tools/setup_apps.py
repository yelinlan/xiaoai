#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""首次运行配置向导：扫描本机已安装程序，把 config.json「任务」里应用路径自动改成
本机真实路径。只更新匹配得上的条目，其它条目原样保留；重复运行是安全的。

用法:  python tools/setup_apps.py（在项目根目录执行）
"""
import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent   # 项目根目录（config.json 在这里）
CONFIG = ROOT / "config.json"
SCAN = Path(__file__).resolve().parent / "scan_apps.ps1"


def scan_shortcuts():
    """读取开始菜单快捷方式，返回 [(名称, 目标exe路径)]。只读取，不改动系统。"""
    cmd = (
        "[Console]::OutputEncoding=[Text.Encoding]::UTF8; "
        "& '%s'" % str(SCAN)
    )
    try:
        r = subprocess.run(
            ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", cmd],
            capture_output=True, timeout=60,
            creationflags=subprocess.CREATE_NO_WINDOW)
    except Exception as e:
        print("扫描快捷方式失败: %s" % e)
        return []
    out = r.stdout.decode("utf-8", errors="ignore")
    if not out.strip():
        out = r.stdout.decode("gbk", errors="ignore")
    pairs = []
    for line in out.splitlines():
        if "|" in line:
            name, _, path = line.partition("|")
            name, path = name.strip(), path.strip()
            if path:
                pairs.append((name, path))
    return pairs


def main():
    try:
        cfg = json.loads(CONFIG.read_text(encoding="utf-8"))
        apps = cfg.get("任务", {})
    except Exception as e:
        print("读取 config.json 失败: %s" % e)
        return 1

    pairs = scan_shortcuts()
    # 按 exe 文件名索引（小写），config.json「任务」里每个本地应用都带 process 字段
    exe_map = {}
    for _name, path in pairs:
        exe_map.setdefault(os.path.basename(path).lower(), path)

    changed = []
    for key, conf in apps.items():
        if not isinstance(conf, dict) or "path" not in conf:
            continue
        proc = str(conf.get("process") or "").lower()
        if not proc:
            continue
        target = exe_map.get(proc)
        if target and os.path.normcase(target) != os.path.normcase(conf["path"]):
            conf["path"] = target
            changed.append((key, target))

    cfg["任务"] = apps
    CONFIG.write_text(json.dumps(cfg, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    print("=" * 56)
    print("扫描到 %d 个程序快捷方式。" % len(pairs))
    if changed:
        print("已自动更新 %d 个应用路径：" % len(changed))
        for k, p in changed:
            print("  %-14s -> %s" % (k, p))
    else:
        print("没有匹配到可更新的应用（本机没装这些程序，或路径已正确）。")
    print("\n提示：没匹配上的应用可手动编辑 config.json「任务」的 path 字段；")
    print("      不填也不影响其它功能，只是那句「打开XX」无效。")
    print("=" * 56)
    return 0


if __name__ == "__main__":
    sys.exit(main())

# -*- coding: utf-8 -*-
"""可选备份脚本：把项目真实运行时数据打包到 reports/backup_*.zip（不删除原数据）。

用法（本机 Python，不启动 Godot）：
    python tools/export_backup.py
"""
from __future__ import annotations

import datetime as dt
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data"
REPORTS = ROOT / "reports"
INCLUDE = ["projects.json", "sources.json", "loci.json", "discoveries.json"]


def main() -> int:
    REPORTS.mkdir(parents=True, exist_ok=True)
    stamp = dt.datetime.now().strftime("%Y%m%d_%H%M%S")
    target = REPORTS / f"backup_{stamp}.zip"
    count = 0
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as zf:
        for name in INCLUDE:
            path = DATA / name
            if path.is_file():
                zf.write(path, arcname=f"data/{name}")
                count += 1
    if count == 0:
        target.unlink(missing_ok=True)
        print("data/ 下没有可备份的运行时 JSON（首次启动后会自动生成）。")
        return 1
    print(f"已备份 {count} 个数据文件 -> {target}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

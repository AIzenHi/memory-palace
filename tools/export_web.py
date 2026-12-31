# -*- coding: utf-8 -*-
"""Export the Web build (single-threaded WebGL2 / OpenGL Compatibility) with Godot 4.

Usage:
    python tools/export_web.py --godot "C:/path/to/Godot_v4.8-stable_win64_console.exe"
    python tools/export_web.py --godot godot --import-only

The Web preset lives in export_presets.cfg and targets build/web/index.html.
The project overrides `renderer/rendering_method.web="gl_compatibility"` in
project.godot, so desktop Forward+ defaults are untouched.
"""
from __future__ import annotations

import argparse
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "build" / "web" / "index.html"


def run(cmd: list[str]) -> int:
    print("+", " ".join(cmd))
    return subprocess.call(cmd)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", default="godot", help="Godot 4.8 executable")
    parser.add_argument("--import-only", action="store_true")
    args = parser.parse_args()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    imp = run([args.godot, "--headless", "--path", str(ROOT), "--import"])
    if imp != 0:
        print(f"import failed with exit code {imp}")
        return imp
    if args.import_only:
        return 0
    exp = run([args.godot, "--headless", "--path", str(ROOT), "--export-release", "Web", str(OUT)])
    if exp != 0:
        print(f"web export failed with exit code {exp}")
        return exp
    print(f"Web build written to: {OUT.parent}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

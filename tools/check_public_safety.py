# -*- coding: utf-8 -*-
"""Public-release privacy gate.

Scans every text file in the repository (excluding .git/.godot/build/reports) and
optionally the exported Web PCK binary for identity-sensitive terms, local paths
and real internal project names. Exits 1 on any hit.

Usage:
    python tools/check_public_safety.py
    python tools/check_public_safety.py --pck build/web/index.pck --report reports/safety_scan.txt
"""
from __future__ import annotations

import argparse
import base64
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EXCLUDE_DIRS = {".git", ".godot", "build", "reports", "__pycache__", ".venv"}
TEXT_SUFFIXES = {
    ".gd", ".json", ".md", ".txt", ".cfg", ".godot", ".tscn", ".tres", ".py",
    ".ps1", ".cmd", ".bat", ".yml", ".yaml", ".gitignore", ".html", ".js", ".css",
}
# The term list is stored base64-encoded so this gate itself never contains the
# literal strings it is looking for.
_TERMS_B64 = (
    "6YG06YCJCuWFrOaWhwrlpIfogIMK5YWs5Yqh5ZGY6ICD6K+VCuWFrOWKoeWRmArmnLrlhbPljZXkvY0K"
    "57yW5Yi2CkFkbWluaXN0cmF0b3IKV29ya0J1ZGR5CjA0Lea4uOaIj+W3peWFtwoyMDI2LTEyLTI1LTIw"
    "LTA2LTU2CkQ6XDA0CkQ6XFwwNApEOi8wNApIOlwKSDpcXApIOi8KRDpcMDEKRDpcXDAxCkQ6LzAxCmJv"
    "dC04CkM6XFVzZXJzXEFkbWluaXN0cmF0b3IKQzpcXFVzZXJzXFxBZG1pbmlzdHJhdG9yCuS4u+S6ugpX"
    "b3JkU2hvdArlub3lhqXku5npgJQK5L6g5a6iCueZu+enkei3rwrmgLvnrqEKMzc2OTdhYjAKNGYyZGU3"
    "ZWMKMTkxNmJkZDgKZTQ0M2RiMWEKYmU4OWRmMDkKZTYxZmRkOTk="
)
FORBIDDEN: list[str] = base64.b64decode(_TERMS_B64).decode("utf-8").splitlines()


def scan_text_file(path: Path) -> list[tuple[str, str]]:
    hits: list[tuple[str, str]] = []
    try:
        text = path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return hits
    low = text.lower()
    for term in FORBIDDEN:
        if term.isascii():
            if term.lower() in low:
                hits.append((term, path.relative_to(ROOT).as_posix()))
        elif term in text:
            hits.append((term, path.relative_to(ROOT).as_posix()))
    return hits


def scan_tree() -> list[tuple[str, str]]:
    hits: list[tuple[str, str]] = []
    for path in sorted(ROOT.rglob("*")):
        if not path.is_file():
            continue
        rel_parts = path.relative_to(ROOT).parts
        if any(part in EXCLUDE_DIRS for part in rel_parts):
            continue
        if path.name not in (".gitignore",) and path.suffix.lower() not in TEXT_SUFFIXES:
            continue
        hits.extend(scan_text_file(path))
    return hits


def scan_binary(path: Path) -> list[tuple[str, str]]:
    hits: list[tuple[str, str]] = []
    data = path.read_bytes()
    low = data.lower()
    for term in FORBIDDEN:
        raw = term.lower().encode("utf-8")
        if raw in low:
            hits.append((term, str(path)))
    return hits


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--pck", action="append", default=[], help="Exported PCK file(s) to binary-scan")
    parser.add_argument("--report", default="", help="Write the scan report to this path")
    args = parser.parse_args()
    hits = scan_tree()
    pck_hits: list[tuple[str, str]] = []
    for raw in args.pck:
        p = Path(raw)
        if not p.is_file():
            print(f"PCK not found: {p}")
            return 2
        pck_hits.extend(scan_binary(p))
    lines = []
    lines.append("PUBLIC SAFETY SCAN")
    lines.append(f"root: {ROOT}")
    lines.append(f"terms: {len(FORBIDDEN)}")
    lines.append(f"repository text hits: {len(hits)}")
    for term, rel in hits:
        lines.append(f"  HIT [{term}] {rel}")
    lines.append(f"pck binary hits: {len(pck_hits)}")
    for term, rel in pck_hits:
        lines.append(f"  PCK HIT [{term}] {rel}")
    report = "\n".join(lines) + "\n"
    print(report)
    if args.report:
        rp = Path(args.report)
        rp.parent.mkdir(parents=True, exist_ok=True)
        rp.write_text(report, encoding="utf-8")
    return 1 if (hits or pck_hits) else 0


if __name__ == "__main__":
    sys.exit(main())

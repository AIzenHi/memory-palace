# -*- coding: utf-8 -*-
"""Build compact static Noto Sans SC subsets for the project and the Web build.

Coverage:
  * every GB2312 hanzi (6763 characters)
  * ASCII, Latin-1, common punctuation / symbols / arrows / full-width forms
  * every non-ASCII character that appears in the project source, seed data and tests

Usage (requires `fonttools`):
    python tools/build_fonts.py <path-to-NotoSansSC-VF.ttf> [--out assets/fonts]

Outputs three static TrueType fonts:
    NotoSansSC-Regular.ttf  (wght=400)
    NotoSansSC-Medium.ttf   (wght=500)
    NotoSansSC-Bold.ttf     (wght=700)
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

ROOT = Path(__file__).resolve().parent.parent
WEIGHTS = {
    "Regular": 400,
    "Medium": 500,
    "Bold": 700,
}
SCAN_DIRS = ["scripts", "seed_data", "tests"]
SCAN_FILES = ["project.godot", "README.md"]
SCAN_SUFFIXES = {".gd", ".json", ".tscn", ".tres", ".godot", ".md", ".txt", ".cfg"}


def gb2312_hanzi() -> set[int]:
    chars: set[int] = set()
    for hi in range(0xB0, 0xF8):
        for lo in range(0xA1, 0xFF):
            try:
                ch = bytes([hi, lo]).decode("gb2312")
            except UnicodeDecodeError:
                continue
            if len(ch) == 1:
                chars.add(ord(ch))
    return chars


def symbol_ranges() -> set[int]:
    ranges = [
        (0x0020, 0x007E),  # ASCII printable
        (0x00A0, 0x00FF),  # Latin-1 supplement
        (0x2000, 0x206F),  # General punctuation
        (0x20A0, 0x20BF),  # Currency symbols
        (0x2100, 0x214F),  # Letterlike symbols
        (0x2190, 0x21FF),  # Arrows
        (0x2200, 0x22FF),  # Mathematical operators
        (0x2300, 0x23FF),  # Miscellaneous technical
        (0x25A0, 0x25FF),  # Geometric shapes
        (0x2600, 0x26FF),  # Miscellaneous symbols
        (0x3000, 0x303F),  # CJK symbols and punctuation
        (0xFF00, 0xFFEF),  # Halfwidth and fullwidth forms
    ]
    out: set[int] = set()
    for start, end in ranges:
        out.update(range(start, end + 1))
    return out


def scan_project_chars() -> set[int]:
    chars: set[int] = set()
    paths: list[Path] = []
    for name in SCAN_FILES:
        p = ROOT / name
        if p.is_file():
            paths.append(p)
    for sub in SCAN_DIRS:
        base = ROOT / sub
        if base.is_dir():
            for p in base.rglob("*"):
                if p.is_file() and p.suffix.lower() in SCAN_SUFFIXES:
                    paths.append(p)
    for p in paths:
        try:
            text = p.read_text(encoding="utf-8")
        except (UnicodeDecodeError, OSError):
            continue
        for ch in text:
            if ord(ch) > 0x7F:
                chars.add(ord(ch))
    return chars


def collect_unicodes() -> set[int]:
    chars = set()
    chars.update(gb2312_hanzi())
    chars.update(symbol_ranges())
    chars.update(scan_project_chars())
    # A small set of rarer GB2312 characters used by the coverage self-tests.
    for ch in "僻魑魅魍魉饕餮龌龊邋遢囹圄纨绔魃":
        chars.add(ord(ch))
    return chars


def subset_vf(source: Path, unicodes: set[int]) -> TTFont:
    font = TTFont(str(source), lazy=False)
    options = subset.Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    options.name_legacy = True
    options.name_languages = ["*"]
    options.notdef_outline = True
    options.recalc_bounds = True
    options.recalc_timestamp = False
    options.glyph_names = False
    subsetter = subset.Subsetter(options=options)
    subsetter.populate(unicodes=sorted(unicodes))
    subsetter.subset(font)
    return font


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("source", help="Path to the Noto Sans SC variable TTF (OFL licensed)")
    parser.add_argument("--out", default=str(ROOT / "assets" / "fonts"))
    args = parser.parse_args()
    source = Path(args.source)
    out_dir = Path(args.out)
    if not source.is_file():
        print(f"source font not found: {source}")
        return 1
    out_dir.mkdir(parents=True, exist_ok=True)

    unicodes = collect_unicodes()
    print(f"characters: {len(unicodes)}")

    # Subset the variable font first so per-weight instancing is fast.
    vf_subset = subset_vf(source, unicodes)
    tmp_vf = out_dir / "_NotoSansSC-VF-subset.tmp.ttf"
    vf_subset.save(str(tmp_vf))

    try:
        for style, weight in WEIGHTS.items():
            f = TTFont(str(tmp_vf), lazy=False)
            if "fvar" in f:
                instantiateVariableFont(f, {"wght": weight}, inplace=True, updateFontNames=True)
            f.flavor = None
            target = out_dir / f"NotoSansSC-{style}.ttf"
            f.save(str(target))
            size_mb = target.stat().st_size / (1024 * 1024)
            print(f"wrote {target.name}: {size_mb:.2f} MB")
    finally:
        tmp_vf.unlink(missing_ok=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())

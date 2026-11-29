"""Audit WebGL portable font glyph coverage against all game UI/task text files.

Zero external dependencies (pure Python TrueType/OpenType cmap table reader).
Checks whether every CJK character referenced in game/{data,scenes,src,tasks,components}
is present in game/assets/fonts/village_print.otf so Web exports never render tofu boxes.

Usage:
  python3 tools/qingshan/common/check_web_font.py           # report status
  python3 tools/qingshan/common/check_web_font.py --strict  # exit 1 if any glyph is missing
"""

import argparse
from pathlib import Path
import re
import struct
import sys

ROOT = Path(__file__).resolve().parents[3]
GAME = ROOT / "game"
FONT_PATH = GAME / "assets/fonts/village_print.otf"
SCAN_DIRS = ("data", "scenes", "src", "tasks", "components")
SCAN_SUFFIXES = {".json", ".gd", ".tscn", ".tres"}


def read_font_codepoints(font_path: Path) -> set[int]:
    """Parse OpenType/TrueType cmap subtables (formats 4 and 12) without fontTools."""
    data = font_path.read_bytes()
    num_tables = struct.unpack_from(">H", data, 4)[0]
    cmap_offset = None
    for i in range(num_tables):
        off = 12 + i * 16
        tag = data[off : off + 4]
        if tag == b"cmap":
            cmap_offset = struct.unpack_from(">I", data, off + 8)[0]
            break
    if cmap_offset is None:
        raise RuntimeError(f"No cmap table found in {font_path}")

    num_subtables = struct.unpack_from(">H", data, cmap_offset + 2)[0]
    codepoints: set[int] = set()
    for i in range(num_subtables):
        rec = cmap_offset + 4 + i * 8
        sub_off = cmap_offset + struct.unpack_from(">I", data, rec + 4)[0]
        fmt = struct.unpack_from(">H", data, sub_off)[0]
        if fmt == 4:
            seg_count = struct.unpack_from(">H", data, sub_off + 6)[0] // 2
            end_codes_off = sub_off + 14
            start_codes_off = end_codes_off + seg_count * 2 + 2
            for s in range(seg_count):
                end_c = struct.unpack_from(">H", data, end_codes_off + s * 2)[0]
                start_c = struct.unpack_from(">H", data, start_codes_off + s * 2)[0]
                if start_c == 0xFFFF and end_c == 0xFFFF:
                    continue
                codepoints.update(range(start_c, end_c + 1))
        elif fmt == 12:
            n_groups = struct.unpack_from(">I", data, sub_off + 12)[0]
            grp_off = sub_off + 16
            for g in range(n_groups):
                start_c, end_c, _glyph = struct.unpack_from(">III", data, grp_off + g * 12)
                codepoints.update(range(start_c, end_c + 1))
    return codepoints


def is_cjk(ch: str) -> bool:
    cp = ord(ch)
    return (
        0x4E00 <= cp <= 0x9FFF
        or 0x3400 <= cp <= 0x4DBF
        or 0x3000 <= cp <= 0x303F
        or 0xFF00 <= cp <= 0xFFEF
    )


def strip_gd_comments(text: str) -> str:
    """Ignore '#' comments in GDScript so developer notes do not cause false positives."""
    lines = []
    for line in text.splitlines():
        in_str = False
        quote = ""
        escaped = False
        cut = len(line)
        for idx, ch in enumerate(line):
            if escaped:
                escaped = False
                continue
            if ch == "\\" and in_str:
                escaped = True
            elif ch in ('"', "'"):
                if not in_str:
                    in_str = True
                    quote = ch
                elif quote == ch:
                    in_str = False
            elif ch == "#" and not in_str:
                cut = idx
                break
        lines.append(line[:cut])
    return "\n".join(lines)


def collect_referenced_cjk(include_credits: bool = True) -> dict[str, set[str]]:
    refs: dict[str, set[str]] = {}
    if include_credits:
        for ch in (ROOT / "CREDITS.md").read_text(encoding="utf-8"):
            if is_cjk(ch):
                refs.setdefault(ch, set()).add("CREDITS.md")
    for folder in SCAN_DIRS:
        root_dir = GAME / folder
        if not root_dir.exists():
            continue
        for path in sorted(root_dir.rglob("*")):
            if path.suffix not in SCAN_SUFFIXES or not path.is_file():
                continue
            raw = path.read_text(encoding="utf-8", errors="ignore")
            content = strip_gd_comments(raw) if path.suffix == ".gd" else raw
            # For .tscn / .tres, scan quoted strings only.
            if path.suffix in {".tscn", ".tres"}:
                content = " ".join(re.findall(r'"([^"]*)"', content))
            for ch in content:
                if is_cjk(ch):
                    refs.setdefault(ch, set()).add(str(path.relative_to(ROOT)))
    return refs


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--strict", action="store_true", help="Exit 1 if any CJK glyph is missing.")
    parser.add_argument("--tasks-only", action="store_true", help="Scan game/tasks and game/components only.")
    args = parser.parse_args()

    global SCAN_DIRS
    if args.tasks_only:
        SCAN_DIRS = ("tasks", "components")

    covered = read_font_codepoints(FONT_PATH)
    refs = collect_referenced_cjk(include_credits=not args.tasks_only)
    missing = sorted(ch for ch in refs if ord(ch) not in covered)

    print(f"Font: {FONT_PATH.relative_to(ROOT)} ({len(covered)} glyphs)")
    print(f"Scanned CJK unique chars: {len(refs)} | Missing: {len(missing)}")
    if missing:
        sample = "".join(missing[:80])
        print(f"Missing glyphs (first {min(80, len(missing))}): {sample}")
        by_file: dict[str, list[str]] = {}
        for ch in missing:
            for rel in sorted(refs[ch]):
                by_file.setdefault(rel, []).append(ch)
        for rel, chars in sorted(by_file.items(), key=lambda kv: -len(kv[1]))[:12]:
            print(f"  - {rel}: {len(chars)} missing ({''.join(chars[:24])})")
        print("Rebuild subset with: python3 tools/qingshan/field_desk/web_type.py <NotoSerifCJKsc-Regular.otf>")
        return 1 if args.strict else 0

    print("PASS: all referenced CJK glyphs are covered by village_print.otf")
    return 0


if __name__ == "__main__":
    sys.exit(main())

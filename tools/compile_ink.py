#!/usr/bin/env python3
"""Compile game/src/story/ink/*.ink into game/data/story.json for Godot StoryRunner."""

from pathlib import Path
import json
import re
import sys

ROOT = Path(__file__).resolve().parent.parent
INK_DIR = ROOT / "game" / "src" / "story" / "ink"
OUT_PATH = ROOT / "game" / "data" / "story.json"


def parse_choice_line(line: str) -> dict:
    # Syntax: + [Choice label] # action: foo -> target (or next indented line has -> target)
    sticky = line.startswith("+")
    rest = line[1:].strip()
    tags = []
    if "#" in rest:
        parts = rest.split("#")
        rest = parts[0].strip()
        for t in parts[1:]:
            t = t.strip()
            if t:
                tags.append(t)
    divert = ""
    if "->" in rest:
        before, after = rest.split("->", 1)
        rest = before.strip()
        divert = after.strip()
    m = re.match(r"^\[(.*?)\]\s*(.*)$", rest)
    if m:
        label = m.group(1).strip()
        extra = m.group(2).strip()
    else:
        label = rest.strip()
        extra = ""
    return {
        "op": "choice",
        "sticky": sticky,
        "text": label,
        "extra": extra,
        "tags": tags,
        "divert": divert,
    }


def parse_ink_file(path: Path) -> tuple[list[str], dict]:
    externals: list[str] = []
    knots: dict[str, list[dict]] = {}
    current_knot: str | None = None
    lines = path.read_text(encoding="utf-8").splitlines()
    i = 0

    while i < len(lines):
        raw = lines[i]
        stripped = raw.strip()
        i += 1
        if not stripped or stripped.startswith("//"):
            continue
        if stripped.startswith("EXTERNAL "):
            externals.append(stripped[len("EXTERNAL "):].strip())
            continue
        knot_m = re.match(r"^={2,}\s*([A-Za-z0-9_]+)\s*={0,}$", stripped)
        if knot_m:
            current_knot = knot_m.group(1)
            knots[current_knot] = []
            continue
        if current_knot is None:
            continue

        # Multi-line conditional block: { cond: ... - cond2: ... - else: ... }
        if stripped.startswith("{") and stripped.endswith(":"):
            branches = []
            cond = stripped[1:-1].strip()
            branch_lines: list[dict] = []
            while i < len(lines):
                sub_raw = lines[i]
                sub = sub_raw.strip()
                i += 1
                if sub == "}":
                    branches.append({"cond": cond, "body": branch_lines})
                    break
                if sub.startswith("-") and sub.endswith(":"):
                    branches.append({"cond": cond, "body": branch_lines})
                    cond = sub[1:-1].strip()
                    branch_lines = []
                    continue
                if not sub or sub.startswith("//"):
                    continue
                if sub.startswith("->"):
                    branch_lines.append({"op": "divert", "target": sub[2:].strip()})
                else:
                    branch_lines.append({"op": "text", "text": sub})
            knots[current_knot].append({"op": "branch", "branches": branches})
            continue

        if stripped.startswith("+") or stripped.startswith("*"):
            choice = parse_choice_line(stripped)
            # Check if next non-empty line is an indented divert belonging to this choice
            while i < len(lines):
                nxt = lines[i]
                nxt_s = nxt.strip()
                if not nxt_s:
                    i += 1
                    continue
                if (nxt.startswith(" ") or nxt.startswith("\t")) and nxt_s.startswith("->"):
                    choice["divert"] = nxt_s[2:].strip()
                    i += 1
                break
            knots[current_knot].append(choice)
            continue

        if stripped.startswith("->"):
            knots[current_knot].append({"op": "divert", "target": stripped[2:].strip()})
            continue

        knots[current_knot].append({"op": "text", "text": stripped})

    return externals, knots


def main() -> int:
    all_externals: list[str] = []
    all_knots: dict[str, list[dict]] = {}
    for ink_file in sorted(INK_DIR.glob("*.ink")):
        exts, knots = parse_ink_file(ink_file)
        for e in exts:
            if e not in all_externals:
                all_externals.append(e)
        for k, v in knots.items():
            if k in all_knots:
                print(f"ERROR: duplicate knot {k}", file=sys.stderr)
                return 1
            all_knots[k] = v
    payload = {
        "compiler": "upstream-ink-py-1.0",
        "externals": all_externals,
        "knots": all_knots,
    }
    OUT_PATH.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Compiled {len(all_knots)} knots to {OUT_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

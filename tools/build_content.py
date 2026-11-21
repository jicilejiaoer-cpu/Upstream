#!/usr/bin/env python3
"""Sync game/data/*.json <-> content/source/*.csv (T05 content pipeline)."""

from pathlib import Path
import csv
import json
import sys

ROOT = Path(__file__).resolve().parent.parent
DATA_DIR = ROOT / "game" / "data"
CSV_DIR = ROOT / "content" / "source"


def export_csv() -> None:
    CSV_DIR.mkdir(parents=True, exist_ok=True)

    households = json.loads((DATA_DIR / "households.json").read_text(encoding="utf-8"))
    with (CSV_DIR / "households.csv").open("w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["id", "name", "who", "needText", "keepsake", "quote", "arc", "draft"])
        w.writeheader()
        for row in households:
            w.writerow(row)

    cards = json.loads((DATA_DIR / "cards.json").read_text(encoding="utf-8"))
    with (CSV_DIR / "cards.csv").open("w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(
            f,
            fieldnames=[
                "id", "act", "year", "title", "situation", "targetLines_json",
                "options_json", "archive_text", "archive_source", "archive_hypothetical", "draft",
            ],
        )
        w.writeheader()
        for c in cards:
            w.writerow({
                "id": c["id"],
                "act": c["act"],
                "year": c["year"],
                "title": c["title"],
                "situation": c["situation"],
                "targetLines_json": json.dumps(c.get("targetLines", {}), ensure_ascii=False),
                "options_json": json.dumps(c["options"], ensure_ascii=False),
                "archive_text": c["archive"]["text"],
                "archive_source": c["archive"]["source"],
                "archive_hypothetical": c["archive"]["hypothetical"],
                "draft": c["draft"],
            })

    ledger = json.loads((DATA_DIR / "ledger.json").read_text(encoding="utf-8"))
    with (CSV_DIR / "ledger.csv").open("w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["id", "who", "priority", "when_json", "text"])
        w.writeheader()
        for row in ledger:
            w.writerow({
                "id": row["id"],
                "who": row["who"],
                "priority": row["priority"],
                "when_json": json.dumps(row["when"], ensure_ascii=False),
                "text": row["text"],
            })

    facts = json.loads((DATA_DIR / "facts.json").read_text(encoding="utf-8"))
    with (CSV_DIR / "facts.csv").open("w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["text", "source", "draft"])
        w.writeheader()
        for row in facts:
            w.writerow(row)
    print(f"Exported CSV sources to {CSV_DIR}")


def build_json() -> None:
    def parse_bool(val: str) -> bool:
        return val.strip().lower() == "true"

    with (CSV_DIR / "households.csv").open("r", encoding="utf-8", newline="") as f:
        rows = []
        for r in csv.DictReader(f):
            r["draft"] = parse_bool(r["draft"])
            rows.append(r)
        (DATA_DIR / "households.json").write_text(json.dumps(rows, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    with (CSV_DIR / "cards.csv").open("r", encoding="utf-8", newline="") as f:
        cards = []
        for r in csv.DictReader(f):
            c = {
                "id": r["id"],
                "act": int(r["act"]),
                "year": int(r["year"]),
                "title": r["title"],
                "situation": r["situation"],
                "options": json.loads(r["options_json"]),
                "archive": {
                    "text": r["archive_text"],
                    "source": r["archive_source"],
                    "hypothetical": parse_bool(r["archive_hypothetical"]),
                },
                "draft": parse_bool(r["draft"]),
            }
            tl = json.loads(r["targetLines_json"])
            if tl:
                c["targetLines"] = tl
            cards.append(c)
        (DATA_DIR / "cards.json").write_text(json.dumps(cards, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    with (CSV_DIR / "ledger.csv").open("r", encoding="utf-8", newline="") as f:
        ledger = []
        for r in csv.DictReader(f):
            ledger.append({
                "id": r["id"],
                "who": r["who"],
                "priority": int(r["priority"]),
                "when": json.loads(r["when_json"]),
                "text": r["text"],
            })
        (DATA_DIR / "ledger.json").write_text(json.dumps(ledger, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    with (CSV_DIR / "facts.csv").open("r", encoding="utf-8", newline="") as f:
        facts = []
        for r in csv.DictReader(f):
            facts.append({
                "text": r["text"],
                "source": r["source"],
                "draft": parse_bool(r["draft"]),
            })
        (DATA_DIR / "facts.json").write_text(json.dumps(facts, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Built JSON tables from {CSV_DIR} -> {DATA_DIR}")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "build"
    if cmd == "export":
        export_csv()
    else:
        build_json()

"""Run with python3 -m unittest discover -s tools/qingshan -p 'test_web_field_packs.py'."""

import json
import tempfile
import unittest
from pathlib import Path

import web_field_packs as packs


class FieldPackBuildTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.folder = Path(tmp.name)
        self.game = self.folder / "game"
        self.game.mkdir()
        (self.game / "project.godot").touch()
        self.html = self.folder / "index.html"
        self.html.write_text(
            'const GODOT_CONFIG = {"executable":"index","fileSizes":{"index.pck":1,"index.wasm":7}};',
            encoding="utf-8",
        )
        self.base = self.folder / "index.pck"
        self.original = {}
        for task in ("alpha", "beta", "old_walk"):
            prefix = f"tasks/{task}/"
            self.original[prefix + "task.json"] = json.dumps(
                {
                    "id": task,
                    "rules": "rules.gd",
                    "scene": "site.tscn",
                    "map_pin": {"avatar": "assets/avatar.webp"},
                }
            ).encode()
            self.original[prefix + "rules.gd.remap"] = (
                b'[remap]\npath="res://rules.gdc"'
            )
            self.original[prefix + "site.tscn.remap"] = (
                b'[remap]\npath="res://site.scn"'
            )
            for kind in ("avatar", "detail", "copy"):
                target = f".godot/imported/{task}_{kind}.ctex"
                self.original[prefix + f"assets/{kind}.webp.import"] = (
                    f'[remap]\npath="res://{target}"'.encode()
                )
                self.original[target] = (
                    task + ("avatar" if kind == "avatar" else "private")
                ).encode()
        self.original.update(
            {
                "site.scn": b"scene",
                "rules.gdc": b"rules",
                "assets/models/qingshan/landscape.scn": b"terrain",
                "assets/field_entry/cover.webp": b"cover",
                ".godot/uid_cache.bin": b"engine index",
                "assets/field_atlas/valley.webp": b"map",
                "assets/field_desk/views/lake.webp": b"arrival",
                "assets/field_records/fund.glb": b"model",
                "assets/field_desk/writing_desk.glb": b"original desk",
                "characters/fieldworker/fieldworker.glb": b"worker",
            }
        )
        packs.write_pack(self.base, None, [], self.original)

    def test_cold_entry_references_dedup_and_repeat_build(self):
        (self.game / "startup.gd").write_text(
            'const VIEW = preload("res://tasks/beta/site.tscn")'
        )
        manifest = packs.split(self.html, self.game)
        tasks = manifest["tasks"]
        self.assertEqual(tasks["old_walk"], tasks["village_exhibits"])
        self.assertNotIn("beta", tasks)
        self.assertIn(tasks["alpha"]["sha256"], tasks["alpha"]["file"])
        combined = {}
        paths = [
            self.base,
            *(self.folder / p for p in {v["file"] for v in tasks.values()}),
        ]
        for path in paths:
            with packs.open_pack(path) as pack:
                for key in pack.entries:
                    self.assertNotIn(key, combined)
                    combined[key] = pack.read(key)
                if path == self.base:
                    self.assertIn("tasks/alpha/site.tscn.remap", pack.entries)
                    self.assertIn("assets/field_entry/cover.webp", pack.entries)
                    self.assertIn(".godot/uid_cache.bin", pack.entries)
                    self.assertNotIn(".godot/imported/alpha_avatar.ctex", pack.entries)
                    self.assertNotIn(".godot/imported/alpha_detail.ctex", pack.entries)
                if path == self.folder / tasks["village_map"]["file"]:
                    self.assertIn(".godot/imported/alpha_avatar.ctex", pack.entries)
                    self.assertIn("assets/field_atlas/valley.webp", pack.entries)
                    self.assertNotIn("assets/field_records/fund.glb", pack.entries)
                if path == self.folder / tasks["arrival_photo_lake"]["file"]:
                    self.assertIn("assets/field_desk/views/lake.webp", pack.entries)
                if path == self.folder / tasks["record_objects"]["file"]:
                    self.assertIn("assets/field_records/fund.glb", pack.entries)
                if path == self.folder / tasks["desktop_book"]["file"]:
                    self.assertIn("assets/field_desk/writing_desk.glb", pack.entries)
                if path == self.folder / tasks["field_shared"]["file"]:
                    self.assertIn(".godot/imported/beta_detail.ctex", pack.entries)
                    self.assertIn("characters/fieldworker/fieldworker.glb", pack.entries)
                if path == self.folder / tasks["alpha"]["file"]:
                    self.assertEqual(
                        pack.entries[".godot/imported/alpha_copy.ctex"].offset,
                        pack.entries[".godot/imported/alpha_detail.ctex"].offset,
                    )
        self.assertEqual(json.loads(combined.pop(packs.MANIFEST)), manifest)
        self.assertEqual(manifest["dependencies"]["beta"], ["village_map", "field_shared"])
        self.assertEqual(combined, self.original)
        sizes = packs.html_config(self.html.read_text())[0]["fileSizes"]
        self.assertEqual(
            sizes, {"index.wasm": 7, "index.pck": self.base.stat().st_size}
        )
        before = [packs.file_sha(path) for path in [self.html, *paths]]
        self.assertEqual(packs.split(self.html, self.game), manifest)
        self.assertEqual(before, [packs.file_sha(path) for path in [self.html, *paths]])

    def test_corrupt_original_never_replaces_main(self):
        with packs.open_pack(self.base) as pack:
            offset = pack.entries[".godot/imported/alpha_avatar.ctex"].offset
        with self.base.open("r+b") as out:
            out.seek(offset)
            out.write(b"!")
        before = packs.file_sha(self.base)
        with self.assertRaisesRegex(packs.PackError, "checksum mismatch"):
            packs.split(self.html, self.game)
        self.assertEqual(packs.file_sha(self.base), before)
        self.assertFalse((self.folder / "packs").exists())

    def test_rerun_detects_missing_or_modified_content(self):
        fields = packs.split(self.html, self.game)["tasks"]
        file = self.folder / fields["alpha"]["file"]
        with file.open("r+b") as out:
            out.write(b"!")
        with self.assertRaisesRegex(packs.PackError, "Missing or damaged"):
            packs.split(self.html, self.game)
        file.unlink()
        with self.assertRaisesRegex(packs.PackError, "Missing or damaged"):
            packs.split(self.html, self.game)

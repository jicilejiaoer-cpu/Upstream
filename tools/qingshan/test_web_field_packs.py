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
                "assets/models/qingshan_village/village.glb": b"exploration",
                "assets/audio/vo/village_arrive_intro.ogg": b"greeting",
                "assets/fonts/lxgw_wenkai_regular.ttf": b"map handwriting",
                "assets/fonts/village_print.otf": b"cover print",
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
                    self.assertIn("assets/fonts/village_print.otf", pack.entries)
                    self.assertNotIn("assets/fonts/lxgw_wenkai_regular.ttf", pack.entries)
                    self.assertNotIn(".godot/imported/alpha_avatar.ctex", pack.entries)
                    self.assertNotIn(".godot/imported/alpha_detail.ctex", pack.entries)
                if path == self.folder / tasks["village_map"]["file"]:
                    self.assertIn(".godot/imported/alpha_avatar.ctex", pack.entries)
                    self.assertIn("assets/field_atlas/valley.webp", pack.entries)
                    self.assertNotIn("assets/field_records/fund.glb", pack.entries)
                    self.assertIn("assets/fonts/lxgw_wenkai_regular.ttf", pack.entries)
                if path == self.folder / tasks["village_exploration"]["file"]:
                    self.assertIn("assets/models/qingshan_village/village.glb", pack.entries)
                    self.assertIn("assets/audio/vo/village_arrive_intro.ogg", pack.entries)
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
        self.assertEqual(manifest["dependencies"]["village_exploration"], ["village_map", "field_shared"])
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

    def test_first_task_splits_minimal_field_core_from_shared_assets(self):
        # Register chen_accounts referencing one shared texture while leaving fieldworker in field_shared.
        prefix = "tasks/chen_accounts/"
        self.original[prefix + "task.json"] = json.dumps(
            {
                "id": "chen_accounts",
                "rules": "rules.gd",
                "scene": "chen_accounts.tscn",
                "map_pin": {"avatar": "assets/avatar.webp"},
            }
        ).encode()
        self.original[prefix + "rules.gd.remap"] = b'[remap]\npath="res://rules.gdc"'
        self.original[prefix + "chen_accounts.tscn.remap"] = b'[remap]\npath="res://site.scn"'
        self.original[prefix + "assets/avatar.webp.import"] = b'[remap]\npath="res://.godot/imported/chen_avatar.ctex"'
        self.original[".godot/imported/chen_avatar.ctex"] = b"chenavatar"
        self.original[prefix + "assets/elder.glb.import"] = b'[remap]\npath="res://.godot/imported/chen_elder.scn"'
        self.original[".godot/imported/chen_elder.scn"] = b"chenelder"
        self.original["assets/textures/qingshan/timber.webp.import"] = b'[remap]\npath="res://.godot/imported/timber.ctex"'
        self.original[".godot/imported/timber.ctex"] = b"timber-shared"
        (self.game / "tasks" / "chen_accounts").mkdir(parents=True)
        (self.game / "tasks" / "chen_accounts" / "chen_accounts.tscn").write_text(
            '[ext_resource type="Script" path="res://tasks/chen_accounts/scene.gd" id="1"]\n',
            encoding="utf-8",
        )
        (self.game / "tasks" / "chen_accounts" / "scene.gd").write_text(
            'const T := preload("res://assets/textures/qingshan/timber.webp")\n',
            encoding="utf-8",
        )
        packs.write_pack(self.base, None, [], self.original)
        manifest = packs.split(self.html, self.game)
        tasks = manifest["tasks"]
        self.assertIn("field_core", tasks)
        self.assertIn("field_shared", tasks)
        self.assertEqual(manifest["dependencies"]["chen_accounts"], ["village_map", "field_core"])
        self.assertEqual(manifest["dependencies"]["alpha"], ["village_map", "field_core", "field_shared"])
        with packs.open_pack(self.folder / tasks["field_core"]["file"]) as core_pack:
            self.assertIn(".godot/imported/timber.ctex", core_pack.entries)
            self.assertNotIn("characters/fieldworker/fieldworker.glb", core_pack.entries)
        with packs.open_pack(self.folder / tasks["field_shared"]["file"]) as shared_pack:
            self.assertIn("characters/fieldworker/fieldworker.glb", shared_pack.entries)
            self.assertNotIn(".godot/imported/timber.ctex", shared_pack.entries)

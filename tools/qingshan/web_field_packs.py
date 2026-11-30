#!/usr/bin/env python3
"""Split an exported Godot 4.7.2 Web game into a bootstrap and hash-addressed field packs.

Usage: python3 tools/qingshan/web_field_packs.py /path/to/index.html
The companion game sources identify static/dynamic references across task boundaries.
A second invocation verifies the existing release. No Godot installation is required.
"""

import argparse
import hashlib
import json
import mmap
import os
import posixpath
import re
import struct
import tempfile
from collections import defaultdict
from contextlib import contextmanager
from dataclasses import dataclass
from pathlib import Path, PurePosixPath

from web_boot_transport import prepare_boot_transport

HEADER = struct.Struct("<4s5I2Q")
RECORD = struct.Struct("<QQ16sI")
U32 = struct.Struct("<I")
# Godot's format-4 header is padded to 112 bytes; entry offsets are relative.
BASE = 112
# Magic, PCK format, engine version and relative-offset flag (unencrypted).
VERSION = (b"GDPC", 4, 4, 7, 2, 2)
MANIFEST = "web_field_packs.json"
TASK_PATH = re.compile(r"tasks/([a-z][a-z0-9_]*)/")
FIRST_TASK = "chen_accounts"
RES_REF = re.compile(r"""res://([^"'\s<>]+)""")
REL_LOAD = re.compile(r"""(?:preload|load)\(\s*["']([^:"']+)["']""")
REMAP = re.compile(rb'^path(?:\.[^=]+)?="res://([^"\r\n]+)"', re.MULTILINE)
CONFIG = re.compile(r"\bconst\s+GODOT_CONFIG\s*=\s*")
MEDIA = {
    ".glb",
    ".gltf",
    ".bin",
    ".png",
    ".webp",
    ".jpg",
    ".jpeg",
    ".svg",
    ".wav",
    ".ogg",
    ".mp3",
    ".ktx",
    ".ktx2",
    ".basis",
    ".hdr",
    ".exr",
    ".ttf",
    ".otf",
    ".scn",
}
SOURCE_TEXT = {".gd", ".tscn", ".tres", ".gdshader", ".gdshaderinc", ".json", ".cfg"}
OLD_MODELS = {
    "assets/models/qingshan/scene.glb",
    "assets/models/qingshan/landscape.scn",
    "assets/models/qingshan/longwu_waterfront.scn",
    "assets/models/qingshan/heightmap.res",
}
# Only the old village terrain renderer, baked scenes, market and legacy map
# use these textures. Shared FieldPropKit materials and the four chapter photos
# stay available before that mode's explicit entry point mounts the pack.
OLD_TEXTURES = {
    "valley.webp",
    "groundAO.webp",
    "ortho.webp",
    "view-above.webp",
    "ranges.webp",
    "boughs.webp",
    "doors.webp",
    "creek-market.webp",
    "paddy.webp",
    "garden.webp",
    "cover4.webp",
    "market-visitors.webp",
    "lake-shore.webp",
    "map.jpg",
}
OLD_ATLASES = {
    f"assets/chapter_map/atlas/{style}.png" for style in ("ink", "landscape", "sketch")
}
DESKTOP_BOOK = {
    "assets/field_desk/writing_desk.glb",
    "assets/field_desk/panorama/field_survey.webp",
    "assets/field_desk/register/left.webp",
    "assets/field_desk/register/right.webp",
    "assets/field_desk/register/reading_slip.glb",
    "assets/field_desk/register/reading_slip.webp",
}


class PackError(ValueError):
    pass


@dataclass(frozen=True)
class Entry:
    offset: int
    size: int
    md5: bytes


class Pack:
    def __init__(self, data):
        self.data = data
        if len(data) < BASE:
            raise PackError("Incomplete PCK header")
        *version, base, directory = HEADER.unpack_from(data)
        if tuple(version) != VERSION or not BASE <= base <= directory <= len(data) - 4:
            raise PackError("Expected an unencrypted Godot 4.7.2 format-4 PCK")
        self.entries = {}
        count = U32.unpack_from(data, directory)[0]
        pos = directory + 4
        for _ in range(count):
            if pos + 4 > len(data):
                raise PackError("Incomplete PCK file list")
            length = U32.unpack_from(data, pos)[0]
            pos += 4
            if not length or pos + length + RECORD.size > len(data):
                raise PackError("Invalid PCK directory entry")
            name = data[pos : pos + length].rstrip(b"\0").decode("utf-8")
            pos += length
            offset, size, md5, flags = RECORD.unpack_from(data, pos)
            pos += RECORD.size
            if (
                not name
                or name.startswith("/")
                or "\\" in name
                or "\0" in name
                or ".." in name.split("/")
                or name in self.entries
                or flags
                or base + offset + size > directory
            ):
                raise PackError(f"Invalid or unsupported entry: {name!r}")
            self.entries[name] = Entry(base + offset, size, md5)

    def read(self, name):
        entry = self.entries[name]
        return self.data[entry.offset : entry.offset + entry.size]


@contextmanager
def open_pack(path):
    with path.open("rb") as file:
        data = mmap.mmap(file.fileno(), 0, access=mmap.ACCESS_READ)
    with data:
        yield Pack(data)


def file_sha(path):
    digest = hashlib.sha256()
    with path.open("rb") as file:
        for chunk in iter(lambda: file.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def write_pack(path, source, names, additions=None):
    additions = additions or {}
    offsets = {}
    rows = []
    with path.open("wb") as file:
        file.write(bytes(BASE))
        for name in sorted(set(names) | additions.keys()):
            data = additions[name] if name in additions else source.read(name)
            md5 = hashlib.md5(data).digest()
            if name not in additions and md5 != source.entries[name].md5:
                raise PackError(f"Original payload checksum mismatch: {name}")
            identity = (len(data), hashlib.sha256(data).digest())
            if identity not in offsets:
                offsets[identity] = file.tell() - BASE
                file.write(data)
                file.write(bytes((-file.tell()) % 16))
            rows.append((name, offsets[identity], len(data), md5))
        directory = file.tell()
        file.write(U32.pack(len(rows)))
        for name, offset, size, md5 in rows:
            raw = name.encode("utf-8")
            padded = raw + bytes((-len(raw)) % 4)
            file.write(U32.pack(len(padded)))
            file.write(padded)
            file.write(RECORD.pack(offset, size, md5, 0))
        file.seek(0)
        file.write(HEADER.pack(*VERSION, BASE, directory))


def owner(path):
    match = TASK_PATH.match(path)
    return match.group(1) if match else None


def read_manifests(source):
    manifests = {}
    for name in source.entries:
        if re.fullmatch(r"tasks/[a-z][a-z0-9_]*/task\.json", name):
            data = json.loads(source.read(name))
            task = owner(name)
            if data.get("id") != task:
                raise PackError(f"Task ID does not match {name}")
            manifests[task] = data
    if not manifests:
        raise PackError("No task manifests in the export")
    return manifests


def shared_assets(game, tasks, public):
    # Exported scripts/scenes are compiled. Inspect their project sources to
    # also catch string-built filenames. A cross-task model/scene can load its
    # own extracted textures, so keep its entire task tree in the base.
    if not (game / "project.godot").is_file():
        raise PackError(
            "Matching Godot source project required; pass --project /path/to/game"
        )
    shared = set()
    absolute = re.compile(r"""res://(tasks/[a-z][a-z0-9_]*/[^"'\s]*)""")
    relative_load = re.compile(r"""(?:preload|load)\(\s*["']([^:"']+)["']""")
    for folder, dirs, files in os.walk(game):
        dirs[:] = [
            d
            for d in dirs
            if not d.startswith(".") and d not in {"tests", "screenshots", "source"}
        ]
        for name in files:
            path = Path(folder, name)
            if path.suffix not in SOURCE_TEXT:
                continue
            relative = path.relative_to(game).as_posix()
            current = owner(relative)
            code = path.read_text(encoding="utf-8")
            refs = absolute.findall(code)
            refs.extend(
                posixpath.normpath(posixpath.join(posixpath.dirname(relative), ref))
                for ref in relative_load.findall(code)
            )
            for ref in refs:
                target = owner(ref)
                if target not in tasks or (target == current and name != "rules.gd"):
                    continue
                tail = ref.split("/", 2)[2]
                if ref in public or tail in {"task.json", tasks[target].get("rules")}:
                    continue
                shared.add(target)
    return shared


def old_asset(name):
    if (
        name in OLD_MODELS
        or name in OLD_ATLASES
        or name.startswith("assets/models/old_qingshan/")
        and name.endswith(".scn")
    ):
        return True
    directory, _, filename = name.rpartition("/")
    return directory == "assets/textures/qingshan" and (
        filename in OLD_TEXTURES
        or filename.startswith("ref-")
        and filename.endswith(".webp")
    )


def first_task_shared_assets(game, manifests):
    """Trace static shared media referenced by the first playable task so it
    can mount a lean field_core pack without waiting on later-level assets."""
    if FIRST_TASK not in manifests or not (game / "project.godot").is_file():
        return set()
    manifest = manifests[FIRST_TASK]
    scene = manifest.get("scene", "")
    seeds = []
    if scene:
        seeds.append(scene[6:] if scene.startswith("res://") else f"tasks/{FIRST_TASK}/{scene}")
    for extra in manifest.get("preload", []):
        seeds.append(extra[6:] if extra.startswith("res://") else f"tasks/{FIRST_TASK}/{extra}")
    # Autoload/shared UI helpers that may be invoked when entering the first task.
    seeds.extend(
        [
            "src/link/scene_transition.gd",
            "components/field_visit/field_audio.gd",
            "components/field_visit/quick_settings.gd",
        ]
    )
    visited = set()
    needed = set()
    queue = list(seeds)
    while queue:
        rel = posixpath.normpath(queue.pop())
        if rel in visited or rel.startswith(".."):
            continue
        visited.add(rel)
        target_owner = owner(rel)
        if target_owner and target_owner != FIRST_TASK:
            continue
        suffix = PurePosixPath(rel).suffix.lower()
        if suffix in MEDIA:
            needed.add(rel)
            continue
        path = game / rel
        if not path.is_file() or suffix not in SOURCE_TEXT:
            continue
        code = path.read_text(encoding="utf-8")
        refs = list(RES_REF.findall(code))
        refs.extend(
            posixpath.normpath(posixpath.join(posixpath.dirname(rel), ref))
            for ref in REL_LOAD.findall(code)
        )
        for ref in refs:
            cleaned = posixpath.normpath(ref)
            if cleaned not in visited and not cleaned.startswith(".."):
                queue.append(cleaned)
    return needed


def select_groups(source, game):
    manifests = read_manifests(source)
    if manifests.keys() & {"village_map", "field_core", "field_shared", "village_exhibits", "village_exploration", "desktop_book", "record_objects"} or any(
        name.startswith("arrival_photo_") for name in manifests
    ):
        raise PackError("A task ID collides with a reserved Web resource pack")
    public = set()
    entry_scenes = set()
    for task, manifest in manifests.items():
        scene = manifest.get("scene", "")
        if scene:
            entry_scenes.add(
                scene[6:] if scene.startswith("res://") else f"tasks/{task}/{scene}"
            )
        pin = manifest.get("map_pin", {})
        avatar = pin.get("avatar", "") if isinstance(pin, dict) else ""
        if avatar:
            public.add(
                avatar[6:] if avatar.startswith("res://") else f"tasks/{task}/{avatar}"
            )
    aliases = defaultdict(set)
    for name in source.entries:
        if name.endswith((".import", ".remap")):
            for match in REMAP.finditer(source.read(name)):
                target = match.group(1).decode("utf-8")
                if target in source.entries:
                    aliases[target].add(name.rsplit(".", 1)[0])

    shared = shared_assets(game, manifests, public)
    core_shared = first_task_shared_assets(game, manifests)
    # A .glb import shared under two owners may depend on separately imported
    # textures. Keep those dependency trees together on the very first load.
    for paths in aliases.values():
        if len({owner(v) for v in paths}) > 1 and any(
            PurePosixPath(v).suffix.lower() in {".glb", ".gltf", ".scn"} for v in paths
        ):
            shared.update(filter(None, (owner(v) for v in paths)))

    def group(virtual):
        if virtual.startswith(".godot/") or virtual in entry_scenes:
            return None
        if virtual in public:
            return "village_map"
        # Chapter-photo existence checks use the retained .import metadata.
        # The actual photographs and walk geometry are used inside the old village.
        if "old_walk" in manifests and (old_asset(virtual) or virtual == "data/qingshan_walk.json"):
            return "old_walk"
        task = owner(virtual)
        if (
            task in manifests
            and task not in shared
            and PurePosixPath(virtual).suffix.lower() in MEDIA
        ):
            return task
        if PurePosixPath(virtual).suffix.lower() not in MEDIA:
            return None
        if virtual.startswith(("assets/fonts/lxgw_wenkai_", "assets/audio/sfx/ui_")) or virtual in {
            "assets/audio/bgm/bgm_desk_scroll.ogg",
            "assets/audio/sfx/map_echo_chime.wav",
            "assets/audio/sfx/curtain_xuan_ink.wav",
        }:
            return "village_map"
        if virtual.startswith(("assets/models/qingshan_village/", "assets/audio/vo/village_")) or virtual == "assets/models/characters/protagonist_explorer.glb":
            return "village_exploration"
        # Speech is resolved through the voice manifest, outside the static dependency graph.
        for prefix, task_id in (("chen_", FIRST_TASK), ("res_", "reservoir_sample"), ("wang_", "fund_charter"), ("sanctuary_", "spring_sanctuary"), ("council_", "watershed_council")):
            if task_id in manifests and virtual.startswith("assets/audio/vo/" + prefix):
                return task_id
        if virtual.startswith(("assets/field_entry/", "assets/fonts/")):
            return None
        if virtual in DESKTOP_BOOK:
            return "desktop_book"
        if virtual.startswith("assets/field_desk/views/") and virtual.endswith(".webp"):
            return "arrival_photo_" + PurePosixPath(virtual).stem
        if virtual == "assets/field_desk/register/village_seal.glb":
            return "field_shared"
        if virtual.startswith("assets/field_records/") and virtual.endswith(".glb"):
            return "record_objects"
        if virtual.startswith(("assets/field_atlas/", "assets/field_desk/", "assets/field_records/", "assets/field_menu/")):
            return "village_map"
        if FIRST_TASK in manifests and virtual in {
            "assets/audio/sfx/abacus_bead_cascade.wav", "assets/audio/sfx/lantern_silk_ignite.wav",
        }:
            return FIRST_TASK
        if virtual in core_shared:
            return "field_core"
        return "field_shared"

    groups = defaultdict(set)
    for name in source.entries:
        # Resolve shared aliases to the earliest phase where every consumer can
        # reach the payload. The tiny import metadata stays in the bootstrap.
        candidates = {group(v) for v in aliases.get(name, {name})}
        if len(candidates) == 1:
            group_id = next(iter(candidates))
        elif None in candidates:
            group_id = None
        elif "village_map" in candidates:
            group_id = "village_map"
        elif "field_core" in candidates:
            group_id = "field_core"
        else:
            group_id = "field_shared"
        groups[group_id].add(name)
    return groups, manifests


def html_config(html):
    match = CONFIG.search(html)
    if not match:
        raise PackError("Godot Web export configuration not found")
    config, count = json.JSONDecoder().raw_decode(html[match.end() :])
    executable = config.get("executable", "")
    if not re.fullmatch(r"[A-Za-z0-9_.-]+", executable) or executable in {".", ".."}:
        raise PackError("Unexpected Godot executable name")
    file_name = executable + ".pck"
    if file_name not in config.get("fileSizes", {}):
        raise PackError("Godot fileSizes does not list the main PCK")
    return config, file_name, match.end(), match.end() + count


def update_html(html_path, main_size):
    html = html_path.read_text(encoding="utf-8")
    config, name, start, end = html_config(html)
    if config["fileSizes"][name] == main_size:
        return
    config["fileSizes"][name] = main_size
    text = (
        html[:start]
        + json.dumps(config, ensure_ascii=False, separators=(",", ":"))
        + html[end:]
    )
    with tempfile.NamedTemporaryFile(
        "w", dir=html_path.parent, delete=False, encoding="utf-8"
    ) as out:
        temp = Path(out.name)
        out.write(text)
    try:
        temp.chmod(html_path.stat().st_mode & 0o777)
        os.replace(temp, html_path)
    finally:
        temp.unlink(missing_ok=True)


def verify_existing(base, output):
    for name, entry in base.entries.items():
        if hashlib.md5(base.read(name)).digest() != entry.md5:
            raise PackError(
                f"Damaged base payload: {name}; rebuild from a fresh export"
            )
    manifest = json.loads(base.read(MANIFEST))
    if manifest.get("version") != 1 or not isinstance(manifest.get("tasks"), dict):
        raise PackError("Invalid embedded field pack manifest")
    known = set()
    for row in manifest["tasks"].values():
        name = row["file"]
        if not re.fullmatch(
            r"packs/[a-z][a-z0-9_]*-[a-f0-9]{64}\.pck", name
        ) or not name.endswith("-" + row["sha256"] + ".pck"):
            raise PackError(f"Invalid cached pack path: {name}")
        item = (name, row["size"], row["sha256"])
        if item in known:
            continue
        path = output / name
        if (
            not path.is_file()
            or path.stat().st_size != row["size"]
            or file_sha(path) != row["sha256"]
        ):
            raise PackError(
                f"Missing or damaged field pack: {name}; rebuild from a fresh export"
            )
        known.add(item)
    return manifest


def split(html_path, game):
    html_path = html_path.resolve()
    _, name, _, _ = html_config(html_path.read_text(encoding="utf-8"))
    output = html_path.parent
    main = output / name
    with tempfile.TemporaryDirectory(prefix=".web-field-packs-", dir=output) as staging:
        stage = Path(staging)
        with open_pack(main) as source:
            if MANIFEST in source.entries:
                manifest = verify_existing(source, output)
                update_html(html_path, main.stat().st_size)
                return manifest
            groups, manifests = select_groups(source, game)
            tasks = {}
            ready = []
            for task in sorted(key for key in groups if key is not None):
                candidate = stage / (task + ".pck")
                write_pack(candidate, source, groups[task])
                sha = file_sha(candidate)
                name = f"packs/{task}-{sha}.pck"
                tasks[task] = {
                    "file": name,
                    "size": candidate.stat().st_size,
                    "sha256": sha,
                }
                ready.append((candidate, output / name))
            if "old_walk" in tasks:
                tasks["village_exhibits"] = tasks["old_walk"]
            core_packs = [key for key in ("village_map", "field_core") if key in tasks]
            shared_packs = [key for key in ("village_map", "field_core", "field_shared") if key in tasks]
            dependencies = {
                key: (core_packs if key == FIRST_TASK and "field_core" in tasks else shared_packs)
                for key in manifests
            }
            for destination in ("village_exhibits", "village_exploration"):
                if destination in tasks:
                    dependencies[destination] = shared_packs
            manifest = {"version": 1, "tasks": tasks, "dependencies": dependencies}
            encoded = (
                json.dumps(
                    manifest, ensure_ascii=False, sort_keys=True, separators=(",", ":")
                )
                + "\n"
            ).encode()
            staged_main = stage / "base.pck"
            write_pack(staged_main, source, groups[None], {MANIFEST: encoded})
        # Immutable content hashes are published before the base which names them.
        # Old hashes remain valid for clients with a cached earlier index.
        if ready:
            (output / "packs").mkdir(exist_ok=True)
        for new, dest in ready:
            os.replace(new, dest)
        os.replace(staged_main, main)
    update_html(html_path, main.stat().st_size)
    return manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("html", type=Path)
    parser.add_argument(
        "--project", type=Path, default=Path(__file__).resolve().parents[2] / "game"
    )
    args = parser.parse_args()
    try:
        manifest = split(args.html, args.project)
        config = html_config(args.html.read_text(encoding="utf-8"))[0]
        prepare_boot_transport(args.html, config["executable"])
        blobs = {row["file"]: row["size"] for row in manifest["tasks"].values()}
        print(f"Field packs: {len(blobs)}, {sum(blobs.values()) / 1048576:.1f} MiB")
    except (OSError, ValueError, KeyError, struct.error) as exc:
        parser.exit(1, f"Field pack build failed: {exc}\n")


if __name__ == "__main__":
    main()

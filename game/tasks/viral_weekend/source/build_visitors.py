"""Prepare returning school/market actors, two hm08 roles, and the distant landmark shore."""

from pathlib import Path
import sys, shutil
import bpy

ROOT = Path(__file__).resolve().parents[4]
OUT = Path(__file__).resolve().parents[1] / "assets"
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/qingshan/common"))
import npc_builder as npc

for src, name in [
    ("good_neighbor_pact/assets/zhou.glb", "zhou"),
    ("nature_school_bell/assets/architect.glb", "advisor"),
]:
    shutil.copyfile(ROOT / "game/tasks" / src, OUT / (name + ".glb"))
for name, jacket, trousers, hair in [
    ("ajie", "513c2b,9f7546,d9b57a", "293037,515c67,829095", "161b20,353a3b,666862"),
    (
        "developer",
        "343839,626d72,9b9d97",
        "272d34,465059,74818a",
        "231d1b,473c35,726556",
    ),
]:
    npc.build_npc(
        "male_work",
        name,
        OUT / (name + ".glb"),
        OUT / "portraits/ajie_avatar.webp" if name == "ajie" else None,
        npc.parse_palette(jacket),
        npc.parse_palette(trousers),
        npc.parse_palette(hair),
    )
sys.path.insert(0, str(Path(__file__).parent))
from field_poses import add_field_pose

add_field_pose(OUT / "advisor.glb", "inspect_bank")
add_field_pose(OUT / "ajie.glb", "hold_gimbal")
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(
    filepath=str(ROOT / "demos/qingshan-landmarks/模型/龙坞水库/龙坞水库.glb")
)
for o in list(bpy.context.scene.objects):
    if not o.name.startswith(("坝头", "坝岸", "水边小屋", "水源林地")):
        bpy.data.objects.remove(o, do_unlink=True)
for i, img in enumerate(bpy.data.images):
    img.name = f"dam_finish_{i:02d}"
    if max(img.size) > 512:
        f = 512 / max(img.size)
        img.scale(round(img.size[0] * f), round(img.size[1] * f))
        img.pack()
bpy.ops.export_scene.gltf(
    filepath=str(OUT / "reservoir_dam.glb"),
    export_format="GLB",
    export_image_format="WEBP",
    export_image_quality=81,
    export_animations=False,
    export_lights=False,
    export_cameras=False,
)

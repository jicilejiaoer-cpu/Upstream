"""Retain the original named Qingshan actors and prepare four hm08 village delegates for the river meeting."""

from pathlib import Path
import sys, shutil
import bpy

ROOT = Path(__file__).resolve().parents[4]
OUT = Path(__file__).resolve().parents[1] / "assets"
TASKS = ROOT / "game/tasks"
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/qingshan/common"))
import npc_builder as npc

for name, source in [
    ("chen", "spring_thunder/assets/chen"),
    ("wang", "fund_charter/assets/models/wang_kangyun"),
    ("xiaolin", "spring_thunder/assets/xiaolin"),
    ("jiang", "east_hall_beam/assets/jiang_open"),
    ("zhang", "east_hall_beam/assets/zhang"),
    ("principal", "nature_school_bell/assets/principal"),
    ("afen", "craft_and_stay/assets/afen"),
    ("zhou", "craft_and_stay/assets/zhou"),
    ("ajie", "viral_weekend/assets/ajie"),
    ("kangbo", "longwuli_home/assets/kangbo"),
    ("liping", "craft_and_stay/assets/liping"),
    ("manager", "longwuli_home/assets/manager"),
]:
    shutil.copyfile(TASKS / (source + ".glb"), OUT / (name + ".glb"))
old = npc.bake_standard_poses


def comb_and_bake(rig, pose):
    for obj in bpy.context.scene.objects:
        if not (obj.type == "MESH" and obj.name.startswith("bob01")):
            continue
        m = obj.matrix_world
        inv = m.inverted()
        for v in obj.data.vertices:
            p = m @ v.co
            w = min(1, max(0, (-p.y - 0.062) / 0.042)) * min(
                1, max(0, (0.123 - abs(p.x)) / 0.031)
            )
            if p.z < 1.609:
                p.z += (1.609 - p.z) * w
                p.y += 0.017 * w
                v.co = inv @ p
    return old(rig, pose)


npc.bake_standard_poses = comb_and_bake
for name, base, j, t, h in [
    (
        "delegate_wang",
        "male_elder",
        "3f4837,768365,aeb498",
        "353c36,60665a,97998a",
        "514f46,837e72,b5b0a4",
    ),
    (
        "delegate_hu",
        "female_young",
        "473d36,80644f,bd9a78",
        "333b3a,62696a,9b9c91",
        "342d27,64594e,8f8070",
    ),
    (
        "delegate_ci",
        "male_work",
        "354654,667d89,a0acb2",
        "2b3137,505a60,89928e",
        "252922,4b5045,7b7d72",
    ),
    (
        "delegate_qing",
        "female_young",
        "573c40,925c61,be9695",
        "353535,595e5f,949997",
        "484239,756e61,a29b88",
    ),
]:
    npc.build_npc(
        base,
        name,
        OUT / (name + ".glb"),
        None,
        npc.parse_palette(j),
        npc.parse_palette(t),
        npc.parse_palette(h),
    )
sys.path.insert(0, str(Path(__file__).resolve().parent))
from performances import stage_performances

stage_performances()

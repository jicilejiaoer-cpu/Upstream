"""MakeHuman village craftswomen and the guest designer in standing performance rigs."""

from pathlib import Path
import sys
import bpy
from mathutils import Vector

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "tools/qingshan/common"))
import npc_builder as npc

OUT = Path(__file__).resolve().parents[1] / "assets"


def comb_hair():
    hair = next(
        (
            o
            for o in bpy.context.scene.objects
            if o.type == "MESH" and o.name.startswith("bob01")
        ),
        None,
    )
    if not hair or hair.get("fringe_adjusted"):
        return
    mat = hair.matrix_world
    inverse = mat.inverted()
    for v in hair.data.vertices:
        # Blender forward is -Y (Godot +Z), up is Z. Brush the close-up fringe above the eyes.
        p = mat @ v.co
        front = min(1, max(0, (-p.y - 0.067) / 0.044))
        center = min(1, max(0, (0.102 - abs(p.x)) / 0.032))
        weight = front * center
        if p.z < 1.59:
            p.z += max(0, 1.595 - p.z) * weight
            p.y += 0.014 * weight
            p.x += 0.01 * weight
            v.co = inverse @ p
    hair["fringe_adjusted"] = True


old_headshot = npc.render_headshot


def headshot(*args, **kwargs):
    comb_hair()
    return old_headshot(*args, **kwargs)


npc.render_headshot = headshot
old_poses = npc.bake_standard_poses


def poses(*args, **kwargs):
    comb_hair()
    return old_poses(*args, **kwargs)


npc.bake_standard_poses = poses

for name, base, jacket, trousers, hair in [
    (
        "liping",
        "female_young",
        "58382f,986753,c69579",
        "222c32,46585a,839293",
        "181a19,35342e,69645a",
    ),
    (
        "afen",
        "female_young",
        "2e514f,62847a,a0b5a3",
        "34383b,586063,8b8d83",
        "28231b,4c4538,85775c",
    ),
    (
        "zhou",
        "female_young",
        "283b56,546784,8894a7",
        "2b3136,525a5c,7d908b",
        "443b36,746c60,a79c89",
    ),
    (
        "designer",
        "male_work",
        "4c483b,8c8571,c1b498",
        "30312c,5b5a4d,898a77",
        "282020,453d32,74695c",
    ),
]:
    npc.build_npc(
        base,
        name,
        OUT / (name + ".glb"),
        OUT / "liping_avatar.webp" if name == "liping" else None,
        npc.parse_palette(jacket),
        npc.parse_palette(trousers),
        npc.parse_palette(hair),
    )

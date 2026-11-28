"""Keep the known craftspeople, add a young illustrator and manager, and animate Kangbo with his mended teacup."""

from pathlib import Path
from math import sin, pi
import sys, shutil, tempfile
import bpy
from mathutils import Vector, Quaternion

ROOT = Path(__file__).resolve().parents[4]
TASK = Path(__file__).resolve().parents[1]
OUT = TASK / "assets"
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/qingshan/common"))
import npc_builder as npc
from portrait_badge import render_headshot, print_paper_badge

for src, name in [
    ("east_hall_beam/assets/kangbo.glb", "kangbo"),
    ("east_hall_beam/assets/jiang.glb", "jiang"),
    ("craft_and_stay/assets/liping.glb", "liping"),
]:
    shutil.copyfile(ROOT / "game/tasks" / src, OUT / (name + ".glb"))
for name, base, j, t, h in [
    (
        "maker",
        "female_young",
        "4a403b,906858,cda88c",
        "323a3d,5c6866,8c9a92",
        "2c2524,4c403c,806c62",
    ),
    (
        "manager",
        "male_work",
        "2b3c4b,536a7d,92a0aa",
        "2c2e31,50555a,899197",
        "222220,413e36,797466",
    ),
    (
        "reader",
        "male_work",
        "385244,657e67,a1ae91",
        "343633,585a53,939180",
        "2e2620,514435,7c6c55",
    ),
    (
        "neighbor",
        "female_young",
        "5b4143,906c68,bf9991",
        "383d39,646860,9d9e90",
        "5e5a51,99958a,c6c0a9",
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
        "seated" if name in ["reader", "neighbor"] else "standing",
    )


def extra(name, pose, headshot=False):
    path = OUT / (name + ".glb")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    rig = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
    if name in ["maker", "neighbor"]:
        hair = next(
            (
                o
                for o in bpy.context.scene.objects
                if o.type == "MESH" and o.name.startswith("bob01")
            ),
            None,
        )
        if hair:
            mat = hair.matrix_world
            inv = mat.inverted()
            for vertex in hair.data.vertices:
                pt = mat @ vertex.co
                front = min(1, max(0, (-pt.y - 0.063) / 0.045))
                center = min(1, max(0, (0.125 - abs(pt.x)) / 0.034))
                if pt.z < 1.607:
                    weight = front * center
                    pt.z += (1.607 - pt.z) * weight
                    pt.y += 0.018 * weight
                    vertex.co = inv @ pt
    if headshot:
        with tempfile.TemporaryDirectory() as tmp:
            raw = Path(tmp) / "kangbo.png"
            render_headshot(rig, raw, head_z=1.50)
            print_paper_badge(
                raw, OUT / "portraits/kangbo_avatar.webp", grain_seed=1981
            )
    data = rig.animation_data_create()
    for track in data.nla_tracks:
        track.mute = True
    action = bpy.data.actions.new(pose)
    data.action = action
    dirs = {b.name: (b.tail_local - b.head_local).normalized() for b in rig.data.bones}
    rests = {b.name: b.matrix_local.to_quaternion() for b in rig.data.bones}

    def aim(id, vec, parent):
        cur = parent @ dirs[id]
        total = cur.rotation_difference(Vector(vec).normalized()) @ parent
        rig.pose.bones[id].rotation_quaternion = (
            rests[id].inverted() @ (parent.inverted() @ total) @ rests[id]
        )
        return total

    for j in range(7):
        frame = 1 + j * 12
        v = sin(j * pi / 3)
        unit = Quaternion((1, 0, 0, 0))
        for b in rig.pose.bones:
            b.rotation_mode = "QUATERNION"
            b.rotation_quaternion = unit
        hips = rig.pose.bones["Hips"]
        hips.location = rig.data.bones[
            "Hips"
        ].matrix_local.to_3x3().inverted() @ Vector(
            (
                0,
                0,
                -0.40 + 0.002 * v if pose in ["tea_story", "at_supper"] else 0.002 * v,
            )
        )
        hips.keyframe_insert("location", frame=frame, group="Hips")
        for tag, s in [("R", -1), ("L", 1)]:
            if pose in ["tea_story", "at_supper"]:
                thigh = aim("Thigh." + tag, (s * 0.11, -0.97, -0.10), unit)
                shin = aim("Shin." + tag, (s * 0.04, -0.05, -1), thigh)
                aim("Foot." + tag, (0, -0.95, -0.20), shin)
            if pose == "tea_story" and s < 0:
                arm = aim("Arm.R", (-0.37, -0.81, -0.45), unit)
                fore = aim("Forearm.R", (0.33, -0.48, 0.81 + 0.028 * v), arm)
                aim("Hand.R", (0.77, -0.54, 0.22), fore)
            elif pose in ["receive", "at_supper"]:
                arm = aim("Arm." + tag, (s * 0.16, -0.43, -0.87), unit)
                aim("Forearm." + tag, (-s * 0.32, -0.88, 0.31), arm)
            else:
                arm = aim("Arm." + tag, (s * 0.15, -0.14, -0.96), unit)
                aim("Forearm." + tag, (-s * 0.18, -0.87, -0.35), arm)
        for b in rig.pose.bones:
            b.keyframe_insert("rotation_quaternion", frame=frame, group=b.name)
    data.action = None
    tr = data.nla_tracks.new()
    tr.name = pose
    tr.strips.new(pose, 1, action)
    tr.mute = True
    bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLB",
        export_animation_mode="NLA_TRACKS",
        export_force_sampling=True,
        export_skins=True,
        export_image_format="WEBP",
        export_image_quality=83,
        export_lights=False,
        export_cameras=False,
    )


extra("kangbo", "tea_story", True)
extra("maker", "at_supper")
extra("manager", "receive")

extra("neighbor", "at_supper")

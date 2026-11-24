"""Bake the four actors. Blender -b -P people.py -- <MakeHuman asset directory>.
The directory contains the CC0 system asset pack, hm08 base.obj, MPFB standard
weights.default.json and Asian male young/old and female young/old macro targets.
See CREDITS.md. No Python modules outside Blender are required.
"""

import collections
import gzip
import json
import math
from pathlib import Path
import re
import sys

import bpy
import numpy as np
from mathutils import Euler, Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from gait import bake_stride
from wardrobe import CAST

DATA = Path(sys.argv[sys.argv.index("--") + 1])
OUT = Path(__file__).resolve().parents[3] / "game/tasks/fund_charter/assets/models"
POSES = [
    "idle_walker",
    "idle_guarded",
    "walk",
    "lean_skeptical",
    "refuse_close",
    "point_ledger",
    "think_nod",
    "nod_relieved",
    "stand_talk",
    "lean_watch",
    "celebrate_bow",
    "explain_hand",
    "comfort_gesture",
    "watch_curious",
    "applaud_nod",
    "check_charter",
]


def obj_data(path):
    pos, uv, faces, groups = [], [], [], collections.defaultdict(set)
    group = ""
    for line in path.read_text().splitlines():
        p = line.split()
        if not p:
            continue
        if p[0] == "v":
            pos.append(tuple(map(float, p[1:4])))
        elif p[0] == "vt":
            uv.append(tuple(map(float, p[1:3])))
        elif p[0] == "g":
            group = p[1]
        elif p[0] == "f":
            face = [tuple(int(n) - 1 for n in part.split("/")[:2]) for part in p[1:]]
            groups[group].update(i[0] for i in face)
            faces.append((group, face))
    return np.array(pos), uv, faces, groups


def proxy(path, vertices):
    scales = np.ones(3)
    refs = []
    erase = set()
    section = ""
    for line in path.read_text().splitlines():
        words = line.split()
        if not words or words[0].startswith("#"):
            continue
        if words[0] in ["x_scale", "y_scale", "z_scale"]:
            axis = "xyz".index(words[0][0])
            a, b = int(words[1]), int(words[2])
            scales[axis] = abs(vertices[a, axis] - vertices[b, axis]) / float(words[3])
        if words[0].isalpha() or "_" in words[0]:
            if words[0] in ("verts", "delete_verts"):
                section = words[0]
            continue
        if section == "verts":
            if len(words) == 1:
                refs.append(([int(words[0])], [1.0], np.zeros(3)))
            else:
                refs.append(
                    (
                        list(map(int, words[:3])),
                        list(map(float, words[3:6])),
                        np.array(words[6:9], dtype=float) * scales,
                    )
                )
        if section == "delete_verts":
            for lo, hi in re.findall(r"(\d+)(?:\s+-\s+(\d+))?", line):
                erase.update(range(int(lo), int(hi or lo) + 1))
    positions = np.array(
        [np.average(vertices[ii], axis=0, weights=w) + ofs for ii, w, ofs in refs]
    )
    return positions, refs, erase


def remap(b):
    base, _, side = b.partition(".")
    if base.startswith("finger"):
        return base + "." + side
    for src, dst in [
        ("upperarm", "Arm"),
        ("lowerarm", "Forearm"),
        ("shoulder", "Arm"),
        ("clavicle", "Clavicle"),
        ("wrist", "Hand"),
        ("metacarpal", "Hand"),
        ("upperleg", "Thigh"),
        ("lowerleg", "Shin"),
        ("foot", "Foot"),
        ("toe", "Foot"),
    ]:
        if base.startswith(src):
            return dst + "." + side
    if base.startswith(("neck",)):
        return "Neck"
    if base.startswith(("spine", "breast")):
        return "Chest"
    if base in ["root", "pelvis"]:
        return "Hips"
    return "Head"


def surface(name, verts, uv, faces, groups, mat):
    used = sorted({i for f in faces for i, tex in f})
    ix = {v: k for k, v in enumerate(used)}
    me = bpy.data.meshes.new(name)
    me.from_pydata(
        [verts[i] for i in used], [], [[ix[j] for j, tex in f] for f in faces]
    )
    me.update()
    layer = me.uv_layers.new()
    for poly, f in zip(me.polygons, faces):
        poly.use_smooth = True
        for idx, (_, tex) in zip(poly.loop_indices, f):
            layer.data[idx].uv = uv[tex]
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    me.materials.append(mat)
    bone_groups = {}
    for local, index in enumerate(used):
        top = sorted(groups[index].items(), key=lambda h: -h[1])[:4]
        total = sum(v for _, v in top)
        for bone, weight in top:
            if weight < 0.0001:
                continue
            if bone not in bone_groups:
                bone_groups[bone] = ob.vertex_groups.new(name=bone)
            bone_groups[bone].add([local], weight / total, "REPLACE")
    return ob


def material(name, path, alpha=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bs = mat.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Roughness"].default_value = 0.83
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(str(path))
    mat.node_tree.links.new(tex.outputs["Color"], bs.inputs["Base Color"])
    if alpha:
        mat.surface_render_method = "DITHERED"
        mat.node_tree.links.new(tex.outputs["Alpha"], bs.inputs["Alpha"])
    return mat


def rig_for(joint, bag_height=None):
    sk = bpy.data.armatures.new("VillageSkeleton")
    rig = bpy.data.objects.new("Performer", sk)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")

    def bone(name, start, end, parent=None):
        b = sk.edit_bones.new(name)
        b.head = start
        b.tail = end
        if parent:
            b.parent = sk.edit_bones[parent]

    bone("Hips", joint("pelvis"), joint("spine-3"))
    bone("Chest", joint("spine-3"), joint("neck"), "Hips")
    if bag_height is not None:
        bone(
            "Satchel",
            (-0.16, 0.1, bag_height * 0.65),
            (-0.15, 0.13, bag_height * 0.50),
            "Chest",
        )
    bone("Neck", joint("neck"), joint("head"), "Chest")
    bone("Head", joint("head"), joint("head-2"), "Neck")
    for side in ["L", "R"]:

        def j(s):
            return joint(side.lower() + "-" + s)

        def b(name, a, end, parent):
            bone(
                name + "." + side,
                a,
                end,
                parent if parent in ["Hips", "Chest"] else parent + "." + side,
            )

        b("Clavicle", j("clavicle"), j("shoulder"), "Chest")
        b("Arm", j("shoulder"), j("elbow"), "Clavicle")
        b("Forearm", j("elbow"), j("hand"), "Arm")
        b("Hand", j("hand"), j("finger-3-3"), "Forearm")
        for digit in range(1, 6):
            parent = "Hand"
            for phalanx in range(1, 4):
                name = f"finger{digit}-{phalanx}"
                b(
                    name,
                    j(f"finger-{digit}-{phalanx}"),
                    j(f"finger-{digit}-{phalanx + 1}"),
                    parent,
                )
                parent = name
        b("Thigh", j("upper-leg"), j("knee"), "Hips")
        b("Shin", j("knee"), j("ankle"), "Thigh")
        b("Foot", j("ankle"), j("toe-3-2"), "Shin")
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def actions(rig, elder, walker):
    # Key rotations in character space, then express them in each bone's rest axes.
    data = rig.animation_data_create()
    for pose in POSES + (["jog"] if walker else []):
        act = bpy.data.actions.new(pose)
        data.action = act
        if pose in ("walk", "jog"):
            bake_stride(rig, jogging=pose == "jog")
        else:
            hips = rig.pose.bones["Hips"]
            hips.location.zero()
            hips.keyframe_insert("location", frame=1, group=hips.name)
            duration = 72
            for i in range(9):
                t = i / 8
                phase = math.sin(t * math.tau)
                accent = (1 - math.cos(t * math.tau)) * 0.5
                for bone in rig.pose.bones:
                    name = bone.name
                    part = name.split(".")[0]
                    side = 1 if name.endswith(".L") else -1
                    x = y = z = 0
                    if part == "Chest":
                        x = (5 if elder else 1) + phase * 1.1
                    if part == "Head":
                        x = 2 + phase * 1.7
                        z = phase * 1.5
                        if pose == "refuse_close":
                            z += math.sin(t * math.tau * 2) * 13
                        if pose in (
                            "think_nod",
                            "nod_relieved",
                            "applaud_nod",
                            "celebrate_bow",
                        ):
                            x += accent * 12
                        if pose in ("point_ledger", "check_charter"):
                            x += 14
                        if pose == "lean_skeptical":
                            y += 5
                            z += 8
                    if part == "Arm":
                        y = side * 35
                        x = (17 if pose == "idle_walker" else -3) + side * phase
                        if (
                            pose
                            in (
                                "point_ledger",
                                "stand_talk",
                                "explain_hand",
                                "comfort_gesture",
                            )
                            and side < 0
                        ):
                            x -= 28 + 24 * accent
                            y -= side * 7
                        if pose in ("applaud_nod", "check_charter"):
                            x -= 24
                    if part == "Forearm":
                        x = -15
                        if pose in (
                            "idle_guarded",
                            "refuse_close",
                            "check_charter",
                            "applaud_nod",
                        ):
                            x -= 22
                        if (
                            pose in ("point_ledger", "stand_talk", "explain_hand")
                            and side < 0
                        ):
                            x -= 14 + 10 * accent
                        if pose == "applaud_nod":
                            z = side * (19 + 8 * math.cos(phase * math.pi))
                    if part.startswith("finger"):
                        digit = int(part[6])
                        # Rest the fingers against the palm. Open the speaking hand,
                        # extending the index alone when indicating a line in the ledger.
                        curl = (10 + digit * 2.4) if digit > 1 else 6
                        if pose in ("applaud_nod", "stand_talk", "explain_hand"):
                            curl *= 0.50
                        if pose == "point_ledger" and side < 0:
                            curl = 2 if digit == 2 else 26
                        y = side * curl
                        z = -side * curl * 0.68
                    if part == "Thigh":
                        y = side * 5
                    basis = bone.bone.matrix_local.to_quaternion()
                    q = Euler(tuple(math.radians(v) for v in (x, y, z))).to_quaternion()
                    bone.rotation_quaternion = basis.inverted() @ q @ basis
                    bone.keyframe_insert(
                        "rotation_quaternion", frame=1 + t * duration, group=name
                    )
        data.action = None
        track = data.nla_tracks.new()
        track.name = pose
        track.strips.new(pose, 0 if pose in ("walk", "jog") else 1, act)
        track.mute = True


def field_bag(rig, height):
    """Soft canvas document bag, strapped over the left shoulder and visible from behind."""

    def canvas_material(name, color, roughness):
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        shader = mat.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = (*color, 1)
        shader.inputs["Roughness"].default_value = roughness
        return mat

    fabric = canvas_material("FadedCanvas", (0.155, 0.137, 0.079), 0.95)
    binding = canvas_material("CanvasBinding", (0.09, 0.081, 0.049), 0.94)
    brass = canvas_material("OldBrass", (0.23, 0.16, 0.07), 0.7)

    def attach(obj, mat, strap=False):
        obj.parent = rig
        obj.data.materials.append(mat)
        bag = obj.vertex_groups.new(name="Satchel")
        if strap:
            chest = obj.vertex_groups.new(name="Chest")
            for vertex in obj.data.vertices:
                weight = max(0, min(1, (0.71 - vertex.co.z / height) / 0.17))
                bag.add([vertex.index], weight, "REPLACE")
                chest.add([vertex.index], 1 - weight, "REPLACE")
        else:
            bag.add(list(range(len(obj.data.vertices))), 1, "REPLACE")
        obj.modifiers.new("Skin", "ARMATURE").object = rig

    def pouch(name, center, dims, mat):
        bpy.ops.mesh.primitive_cube_add(size=1)
        ob = bpy.context.object
        ob.name = name
        for vertex in ob.data.vertices:
            vertex.co = Vector(
                tuple(center[i] + vertex.co[i] * dims[i] for i in range(3))
            )
        bevel = ob.modifiers.new("Turned seams", "BEVEL")
        bevel.width = 0.012
        bevel.segments = 3
        bpy.ops.object.modifier_apply(modifier=bevel.name)
        attach(ob, mat)

    pouch("SurveyBag", (-0.145, 0.108, height * 0.51), (0.285, 0.09, 0.215), fabric)
    pouch("CanvasFlap", (-0.145, 0.161, height * 0.539), (0.28, 0.018, 0.115), binding)
    for x in (-0.215, -0.075):
        pouch("BrassSnap", (x, 0.175, height * 0.515), (0.018, 0.008, 0.015), brass)
    centers = [
        (-0.24, 0.12, height * 0.52),
        (-0.17, 0.15, height * 0.60),
        (0.015, 0.139, height * 0.73),
        (0.14, 0.08, height * 0.829),
        (0.145, -0.018, height * 0.844),
        (0.13, -0.111, height * 0.81),
        (0.015, -0.16, height * 0.726),
        (-0.14, -0.15, height * 0.608),
        (-0.255, -0.023, height * 0.53),
        (-0.24, 0.12, height * 0.52),
    ]
    verts = [(x + dx, y, z) for x, y, z in centers for dx in (-0.019, 0.019)]
    mesh = bpy.data.meshes.new("Webbing")
    mesh.from_pydata(
        verts,
        [],
        [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(len(centers) - 1)],
    )
    strap = bpy.data.objects.new("WovenShoulderStrap", mesh)
    bpy.context.collection.objects.link(strap)
    attach(strap, binding, strap=True)


def bake(role):
    name, gender, age, height, outfit, hair = (
        role.name,
        role.gender,
        role.age,
        role.height,
        role.coat,
        role.hair,
    )
    bpy.ops.wm.read_factory_settings(use_empty=True)
    base, uv, faces, group = obj_data(DATA / "base.obj")
    for tag, amount in [("young", 1 - age), ("old", age)]:
        if amount == 0:
            continue
        with gzip.open(DATA / f"asian-{gender}-{tag}.target.gz", "rt") as file:
            rows = np.loadtxt(file)
            base[rows[:, 0].astype(int)] += rows[:, 1:4] * amount
    body = list(group["body"])
    floor = min(base[i, 1] for i in body)
    scale = height / (max(base[i, 1] for i in body) - floor)

    def convert(vs):
        return [(x * scale, -z * scale, (y - floor) * scale) for x, y, z in vs]

    def joint(name):
        return Vector(convert([base[list(group["joint-" + name])].mean(axis=0)])[0])

    w = collections.defaultdict(lambda: collections.defaultdict(float))
    for bone, values in WEIGHTS.items():
        for index, weight in values:
            w[index][remap(bone)] += weight
    rig = rig_for(joint, height if name == "fieldworker_npc" else None)
    parts = []
    hidden = set()
    for cat, model in [
        ("clothes", outfit),
        ("clothes", "shoes02"),
        ("eyes", "low-poly"),
        ("hair", hair),
        ("eyebrows", "eyebrow001"),
    ]:
        folder = DATA / cat / model
        vs, refs, erase = proxy(folder / (model + ".mhclo"), base)
        hidden.update(erase)
        _, t, fs, _ = obj_data(folder / (model + ".obj"))
        weights = collections.defaultdict(lambda: collections.defaultdict(float))
        for idx, (ii, factors, _) in enumerate(refs):
            for vi, factor in zip(ii, factors):
                for k, weight in w[vi].items():
                    weights[idx][k] += weight * factor
        tex = DATA / "prepared" / (name + "_" + cat + "_" + model + ".png")
        mat = material(name + "_" + model, tex, cat in ["hair", "eyebrows"])
        parts.append(surface(model, convert(vs), t, [f for _, f in fs], weights, mat))
    visible = [
        f for g, f in faces if g == "body" and not all(i in hidden for i, _ in f)
    ]
    m = material(name + "_skin", DATA / "prepared" / (name + "_skin.png"))
    parts.append(surface("FaceAndHands", convert(base), uv, visible, w, m))
    for part in parts:
        part.parent = rig
        mod = part.modifiers.new("Skin", "ARMATURE")
        mod.object = rig
    if name == "fieldworker_npc":
        field_bag(rig, height)
    actions(rig, age > 0.5, name == "fieldworker_npc")
    bpy.context.scene.render.fps = 24
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / (name + ".glb")),
        export_format="GLB",
        export_animation_mode="NLA_TRACKS",
        export_force_sampling=True,
        export_frame_step=1,
        export_yup=True,
        export_image_format="AUTO",
        export_skins=True,
    )
    print("Baked", name, flush=True)


if __name__ == "__main__":
    WEIGHTS = json.loads((DATA / "weights.default.json").read_text())["weights"]
    for person in CAST:
        bake(person)

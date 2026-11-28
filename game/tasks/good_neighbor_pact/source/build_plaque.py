"""Blender source for the blank, branded and stamped states of Afen's cedar sign."""

from math import cos, pi, sin, tau
from pathlib import Path
from random import Random

import bpy
from mathutils import Vector

BASE = Path(__file__).resolve().parents[1]
FONT = BASE.parents[1] / "assets/fonts/village_print.otf"
rng = Random(9)
bpy.ops.wm.read_factory_settings(use_empty=True)


def pigment(name, srgb, rough=0.65, metal=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    rgb = [int(srgb[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    linear = [(v / 12.92 if v < 0.04045 else ((v + 0.055) / 1.055) ** 2.4) for v in rgb]
    shader.inputs["Base Color"].default_value = (*linear, 1)
    shader.inputs["Roughness"].default_value = rough
    shader.inputs["Metallic"].default_value = metal
    return mat


wood = pigment("Oiled cedar", "BF925D")
latewood = pigment("Cedar annual rings", "A87C50")
sapwood = pigment("Cedar pale fibres", "CBA276")
burn = pigment("Pyrography in cedar", "55341D", 0.82)
green = pigment("Watershed green ink", "305741", 0.87)
twine = pigment("Hand twisted hemp", "816448", 0.85)
flax = pigment("Outer hemp fibres", "AC8A5F", 0.88)
metal = pigment("Patinated copper eyelets", "856A3E", 0.34, 0.64)
font = bpy.data.fonts.load(str(FONT))


def plank():
    bpy.ops.mesh.primitive_cube_add()
    obj = bpy.context.object
    obj.name = "CedarBlank"
    obj.dimensions = (0.64, 0.044, 0.255)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(wood)
    bevel = obj.modifiers.new("Hand dressed edge", "BEVEL")
    bevel.width, bevel.segments = 0.008, 3
    obj.modifiers.new("Flat boards, soft edges", "WEIGHTED_NORMAL")


def strokes(name, paths, mat, radius):
    data = bpy.data.curves.new(name, "CURVE")
    data.dimensions = "3D"
    data.bevel_depth, data.bevel_resolution = radius, 2
    for path in paths:
        line = data.splines.new("POLY")
        line.points.add(len(path) - 1)
        for control, point in zip(line.points, path):
            control.co = (*point, 1)
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(mat)
    return obj


def words(line, x, z, width, height, color, depth):
    bpy.ops.object.text_add(location=(x, depth, z), rotation=(pi / 2, 0, 0))
    obj = bpy.context.object
    chars = obj.data
    chars.font, chars.body = font, line
    chars.align_x, chars.align_y = "CENTER", "CENTER"
    chars.resolution_u = 3
    chars.extrude = 0.00065
    chars.materials.append(color)
    bpy.context.view_layer.update()
    box = obj.bound_box
    text_w = max(v[0] for v in box) - min(v[0] for v in box)
    text_h = max(v[1] for v in box) - min(v[1] for v in box)
    obj.scale = [min(width / text_w, height / text_h)] * 3
    bpy.ops.object.convert(target="MESH")
    return bpy.context.object


def combine(name, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        if obj.type != "MESH":
            bpy.ops.object.convert(target="MESH")
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    bpy.context.object.name = name


plank()
# The same sign is visible as a blank prop before the pyrography and seal stages.
for idx, tint in enumerate((latewood, sapwood)):
    lines = []
    for j in range(25):
        base = rng.uniform(-0.115, 0.115)
        left = rng.uniform(-0.31, 0.14)
        length = min(0.305 - left, rng.uniform(0.06, 0.33))
        phase = rng.uniform(0, tau)
        path = []
        for k in range(29):
            x = left + length * k / 28
            z = base + 0.0015 * sin(18 * x + phase) + 0.0009 * sin(37 * x + phase)
            path.append((x, -0.02204, z))
        lines.append(path)
    strokes("CedarGrain" + str(idx), lines, tint, 0.00033)

for x in (-0.25, 0.25):
    ring = [
        (x + 0.011 * cos(i * tau / 32), -0.023, 0.091 + 0.011 * sin(i * tau / 32))
        for i in range(33)
    ]
    strokes("CopperEyelet", [ring], metal, 0.002)
for k, tint in enumerate((twine, flax)):
    chain = []
    for side in (-1, 1):
        for j in range(63):
            t = j / 62 if side == -1 else 1 - j / 62
            x = side * 0.25 * (1 - t)
            z = 0.091 + 0.173 * t - 0.011 * sin(pi * t)
            angle = t * tau * 19 + pi * k
            chain.append(
                (
                    x + 0.0014 * sin(angle),
                    -0.0237 + 0.0013 * cos(angle),
                    z + 0.0014 * sin(angle),
                )
            )
    strokes("TwistedHemp", [chain], tint, 0.0022)

inscriptions = [
    words("自然好邻居", -0.032, 0.026, 0.404, 0.076, burn, -0.0234),
    words("青山善水共建户", -0.133, -0.072, 0.229, 0.031, burn, -0.0234),
    words("NO.001", 0.095, -0.073, 0.107, 0.032, burn, -0.0234),
    strokes(
        "Rule", [[(-0.253, -0.0230, -0.036), (0.157, -0.0230, -0.036)]], burn, 0.0008
    ),
]
combine("BurntInscription", inscriptions)
sx, sz = 0.233, -0.047
border = []
for r in (0.034, 0.029):
    border.append(
        [
            (sx + dx * r, -0.0234, sz + dz * r)
            for dx, dz in [(-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1)]
        ]
    )
seal = [
    strokes("GreenSealEdges", border, green, 0.0010),
    words("善", sx, sz + 0.013, 0.034, 0.024, green, -0.0236),
    words("水", sx, sz - 0.014, 0.034, 0.024, green, -0.0236),
]
combine("GreenSeal", seal)

bpy.ops.object.select_all(action="DESELECT")
bpy.ops.export_scene.gltf(
    filepath=str(BASE / "assets/cedar_plaque.glb"),
    export_format="GLB",
    export_animations=False,
)

"""Stage the co-op kitchen, one village supper table, meeting desk and wooden-umbrella classroom."""

from pathlib import Path
from math import sin, cos, pi, tau
import random, sys
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[4]
OUT = Path(__file__).resolve().parents[1] / "assets"
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/qingshan/common"))
from botany import FoliageBatch, add_heightfield, g2b, make_matte_material

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
r = random.Random(202311)
parent = bpy.data.objects.new("SupperYard", None)
scene.collection.objects.link(parent)
colors = {
    "Elm": "947354",
    "Chestnut": "6a503c",
    "PaleWood": "c0a479",
    "Plaster": "c8c1a9",
    "Stone": "a09d8e",
    "Tiles": "767b70",
    "Iron": "4d5550",
    "Steel": "8c9990",
    "Jade": "80968b",
    "Ivory": "d6d1b7",
    "Wine": "a14e41",
    "Indigo": "435b60",
    "Cream": "c8b38d",
    "Bamboo": "798e58",
    "Node": "a99f72",
    "Leaf": "738c5e",
    "LeafDark": "526f4d",
    "LeafGold": "a5a269",
    "Terracotta": "a5755e",
    "Coal": "393c35",
    "Grain": "b1966a",
    "Persimmon": "c78344",
    "Ash": "958b76",
    "Copper": "a58159",
}
mats = {k: make_matte_material(k, v, double_sided=True) for k, v in colors.items()}


def finish(obj, mat):
    obj.parent = parent
    obj.data.materials.append(mats[mat])
    return obj


def box(x, y, z, w, h, d, mat, tilt=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=g2b(x, y, z))
    a = bpy.context.object
    a.dimensions = (w, d, h)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    a.rotation_euler.x = tilt
    return finish(a, mat)


def rod(a, b, radius, mat, R=None, n=10):
    a, b = Vector(g2b(*a)), Vector(g2b(*b))
    bpy.ops.mesh.primitive_cone_add(
        vertices=n,
        radius1=radius,
        radius2=radius if R is None else R,
        depth=(b - a).length,
        location=(a + b) / 2,
    )
    o = bpy.context.object
    o.rotation_euler = (b - a).to_track_quat("Z", "Y").to_euler()
    return finish(o, mat)


def sphere(x, y, z, w, h, d, mat):
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=18, ring_count=8, radius=1, location=g2b(x, y, z)
    )
    a = bpy.context.object
    a.scale = (w * 0.5, d * 0.5, h * 0.5)
    return finish(a, mat)


def ring(x, y, z, rad, tube, mat):
    bpy.ops.mesh.primitive_torus_add(
        location=g2b(x, y, z),
        major_radius=rad,
        minor_radius=tube,
        major_segments=32,
        minor_segments=6,
    )
    return finish(bpy.context.object, mat)


def bench(x, z, w, h, d, mat="Elm", legs="Chestnut"):
    for i in range(5):
        box(x, h - 0.028, z + (i - 2) * d / 5, w, 0.055, d / 5 - 0.003, mat)
    for s in (-1, 1):
        for t in (-1, 1):
            box(
                x + s * (w / 2 - 0.10),
                h * 0.46,
                z + t * (d / 2 - 0.074),
                0.073,
                h * 0.92,
                0.075,
                legs,
            )
        box(x + s * (w / 2 - 0.10), h * 0.28, z, 0.05, 0.05, d - 0.11, legs)
    for t in [-1, 1]:
        box(x, h - 0.101, z + t * (d / 2 - 0.055), w - 0.12, 0.125, 0.051, legs)


def stool(x, z):
    bench(x, z, 0.45, 0.445, 0.40, "Elm")


def easel(x, z, w, h):
    for s in [-1, 1]:
        box(x + s * (w / 2 - 0.05), h * 0.50, z, 0.073, h, 0.087, "Chestnut")
        rod(
            (x + s * (w / 2 - 0.05), 0.02, z - 0.33),
            (x + s * (w / 2 - 0.05), h * 0.84, z),
            0.028,
            "Chestnut",
        )
    box(x, h * 0.72, z + 0.016, w, 0.79, 0.048, "PaleWood")


# The original plant's loading apron now has preparation counters and a masonry oven.
for xx in [-8.67, -7.91, -7.15, -6.39, -5.63]:
    box(xx, 0.415, -0.57, 0.732, 0.80, 0.66, "Plaster")
    box(xx, 0.842, -0.57, 0.742, 0.071, 0.79, "Stone")
    box(xx, 0.42, -0.224, 0.60, 0.60, 0.041, "Elm")
    box(xx, 0.62, -0.197, 0.16, 0.035, 0.036, "Iron")
for x in [-8.84, -5.55]:
    box(x, 1.14, -0.86, 0.06, 0.62, 0.06, "Chestnut")
box(-7.20, 1.40, -0.91, 3.55, 0.066, 0.26, "Elm")
for i in range(10):
    x = -8.67 + i * 0.31
    rod(
        (x, 1.45, -0.92),
        (x, 1.53 + (i % 3) * 0.028, -0.92),
        0.079,
        "Jade" if i % 3 else "Ivory",
        0.097,
        18,
    )
for i in range(2):
    x = -7.82 + i * 0.78
    rod((x, 0.87, -0.56), (x, 0.911, -0.56), 0.227, "Iron", 0.214, 20)
    sphere(x, 0.952, -0.56, 0.48, 0.155, 0.48, "Coal")
    rod((x + 0.202, 0.977, -0.56), (x + 0.425, 1.015, -0.55), 0.024, "Chestnut")
box(-6.04, 0.883, -0.54, 0.54, 0.042, 0.39, "PaleWood")
for x in [-6.20, -6.08, -5.99]:
    rod((x, 0.908, -0.62), (x + 0.078, 0.908, -0.45), 0.011, "Steel")
# Brick bread oven with a dark arch and refractory clay surround.
box(-4.12, 0.36, -0.47, 1.42, 0.70, 1.00, "Plaster")
box(-4.12, 0.75, -0.47, 1.52, 0.12, 1.12, "Stone")
sphere(-4.12, 0.86, -0.49, 1.38, 1.08, 1.01, "Terracotta")
box(-4.12, 0.88, 0.033, 0.45, 0.22, 0.052, "Coal")
sphere(-4.12, 0.998, 0.03, 0.45, 0.20, 0.056, "Coal")
for k in range(9):
    angle = pi * k / 8
    b = box(
        -4.12 + 0.264 * cos(angle),
        0.965 + 0.239 * sin(angle),
        0.077,
        0.108,
        0.084,
        0.091,
        "Grain",
    )
    b.rotation_euler.y = -angle
rod((-4.54, 1.18, -0.71), (-4.54, 1.65, -0.71), 0.109, "Terracotta")
for x in [-4.56, -4.35, -4.13, -3.92]:
    rod((x, 0.21, -0.45), (x + 0.03, 0.23, -0.028), 0.074, "Chestnut")
# Four plates on one uninterrupted, full-length communal table, each with a distinct placement.
bench(-5.58, 2.055, 4.86, 0.825, 1.28)
for x in [-7.22, -6.27, -5.31, -4.35]:
    for z in [1.86, 2.25]:
        rod((x - 0.22, 0.835, z), (x + 0.22, 0.835, z), 0.009, "Grain", n=6)
    for k in [0, 1]:
        rod(
            (x + 0.296 + k * 0.023, 0.845, 2.04),
            (x + 0.309 + k * 0.023, 0.845, 2.32),
            0.005,
            "Chestnut",
            n=6,
        )
for x in [-7.46, -6.53, -5.26, -3.56]:
    stool(x, 1.095)
# One end of the terrace has a writing desk, overnight speakers and a poster board. Another has the books.
bench(-12.35, 1.49, 1.86, 0.80, 0.78)
stool(-12.43, 0.79)
easel(-9.50, 1.07, 1.16, 1.88)
bench(0.35, 1.29, 2.37, 0.83, 0.91)
stool(-0.38, 0.43)
for row in range(3):
    for i in range(2):
        box(
            0.83 + i * 0.36,
            0.866 + 0.057 * row,
            1.27,
            0.32,
            0.052,
            0.44,
            "Indigo" if (i + row) % 2 else "Wine",
        )
        box(0.83 + i * 0.36, 0.867 + 0.057 * row, 1.28, 0.31, 0.021, 0.435, "Ivory")
# A dark green studio chalkboard and two tutorial stations beneath the original timber umbrellas.
easel(8.52, 0.87, 1.84, 1.83)
bench(7.03, 1.13, 1.03, 0.72, 0.54)
for x in [6.78, 6.97]:
    box(x, 0.794, 1.14, 0.25, 0.09, 0.16, "PaleWood")
    box(x, 0.813, 1.196, 0.092, 0.063, 0.23, "Chestnut")
for axis in range(3):
    a = axis * pi / 3
    for i in range(-3, 4):
        u = i * 0.049
        rw = (0.195**2 - u**2) ** 0.5
        x, z = 7.26 - u * sin(a), 1.14 + u * cos(a)
        rod(
            (x - rw * cos(a), 0.738, z - rw * sin(a)),
            (x + rw * cos(a), 0.738 + axis * 0.006, z + rw * sin(a)),
            0.006,
            "Grain",
            n=5,
        )
ring(7.26, 0.753, 1.14, 0.20, 0.013, "Grain")
bench(11.34, 1.20, 1.89, 0.82, 0.84)
for x, z in [(7.04, 0.65), (8.20, 2.12), (10.05, 2.10)]:
    stool(x, z)
# Community yard paving, low planters, persimmon foliage and the bamboo boundary.
for i in range(14):
    x = -17.0 + i * 2.68
    for j in range(2):
        box(
            x + (0.42 if j else 0), -0.047, 3.39 + j * 1.25, 2.64, 0.077, 1.218, "Stone"
        )
for x, z in [(-14.4, -0.36), (-1.76, -0.18), (3.25, -0.52), (15.73, -0.43)]:
    box(x, 0.13, z, 1.34, 0.26, 0.91, "Stone")
    box(x, 0.274, z, 1.20, 0.027, 0.76, "Ash")
    for i in range(6):
        xx = x + r.uniform(-0.51, 0.51)
        zz = z + r.uniform(-0.29, 0.29)
        for k in range(4):
            a = k * pi / 2 + r.random() * 0.8
            rod(
                (xx, 0.27, zz),
                (xx + 0.14 * cos(a), 0.49 + r.random() * 0.14, zz + 0.14 * sin(a)),
                0.014,
                "Leaf",
                0.002,
                6,
            )
forest = FoliageBatch()
for x, z, n, span in [
    (-17, -2, 6, 1.1),
    (-1.42, -4.3, 4, 0.75),
    (3.09, -5.93, 6, 0.88),
    (16.6, -1.5, 5, 0.80),
    (20, -8.3, 6, 1.4),
    (-7, -16, 8, 2.1),
]:
    for _ in range(n):
        forest.add_moso_bamboo(
            r,
            x + r.uniform(-span, span),
            -0.07,
            z + r.uniform(-span, span),
            mats["Bamboo"],
            mats["Node"],
            [mats["Leaf"], mats["LeafDark"], mats["LeafGold"]],
        )
forest.commit(scene, parent, "Bamboo_")
for x, z in [(-14.55, -0.4), (-1.78, -0.14), (15.6, -0.47)]:
    rod((x, 0.27, z), (x + 0.075, 2.13, z - 0.11), 0.074, "Chestnut", 0.040)
    for k in range(11):
        a = tau * k / 11
        q = (x + 0.73 * cos(a), 1.99 + r.uniform(-0.14, 0.42), z + 0.49 * sin(a))
        rod(
            (x + 0.045, 1.18 + r.random() * 0.57, z - 0.05), q, 0.035, "Chestnut", 0.012
        )
        for j in range(4):
            xx = q[0] + r.uniform(-0.22, 0.22)
            yy = q[1] + r.uniform(-0.14, 0.14)
            zz = q[2] + r.uniform(-0.2, 0.2)
            sphere(
                xx,
                yy,
                zz,
                0.23,
                0.072,
                0.13,
                r.choice(["Leaf", "LeafGold", "LeafDark"]),
            )
            if j == 2:
                sphere(xx, yy - 0.083, zz, 0.101, 0.091, 0.098, "Persimmon")
for name, z, h, col in [
    ("BackRidge", -46, 11, "78877c"),
    ("WoodedSlope", -34, 7, "687d6a"),
]:

    def height(x, zz):
        return -0.6 + (1 - abs(zz - z) / 7) * (
            h + 1.55 * sin(x * 0.14) + 1.62 * sin(x * 0.062 + z)
        )

    add_heightfield(
        scene,
        parent,
        name,
        list(range(-76, 77, 3)),
        [z - 7, z - 3, z, z + 3, z + 7],
        height,
        make_matte_material(name, col),
    )
for mat in mats.values():
    pieces = [
        o for o in parent.children if o.type == "MESH" and o.data.materials[0] == mat
    ]
    if not pieces:
        continue
    bpy.ops.object.select_all(action="DESELECT")
    for o in pieces:
        o.select_set(True)
    bpy.context.view_layer.objects.active = pieces[0]
    if len(pieces) > 1:
        bpy.ops.object.join()
    pieces[0].name = "Yard_" + mat.name
bpy.ops.export_scene.gltf(
    filepath=str(OUT / "supper_yard.glb"),
    export_format="GLB",
    export_animations=False,
    export_cameras=False,
    export_lights=False,
)

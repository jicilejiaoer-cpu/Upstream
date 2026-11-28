"""Afen's tea courtyard, split-bamboo workbench, and food for the first market."""

from pathlib import Path
import random, sys, math
from math import sin, cos, pi, tau
import bpy
from mathutils import Vector

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "tools/qingshan/common"))
from botany import FoliageBatch, make_matte_material, g2b, add_heightfield

OUT = Path(__file__).resolve().parents[1] / "assets"
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
r = random.Random(202103)
mats = {
    name: make_matte_material(name, v, double_sided=True)
    for name, v in {
        "Timber": "876c51",
        "Bark": "62513c",
        "Roof": "576169",
        "Lime": "d2c2a5",
        "Stone": "929081",
        "Steel": "6f7770",
        "Paper": "e7d8b9",
        "Bamboo": "8b995f",
        "Reed": "9c9f6d",
        "Leaf": "6e8552",
        "LeafDark": "48674b",
        "LeafLight": "a3ad70",
        "Copper": "a76748",
        "Jute": "ae9979",
        "Rice": "638250",
        "Porcelain": "c5c1a3",
        "Tea": "827154",
        "Honey": "bc8239",
        "BambooShoots": "bfa269",
        "Rind": "8b7147",
        "Red": "a85542",
        "Cloth": "a69d8c",
        "Black": "504e46",
        "Glass": "c9c8af",
        "Clay": "a58a66",
    }.items()
}


def root(name):
    obj = bpy.data.objects.new(name, None)
    scene.collection.objects.link(obj)
    return obj


garden = root("Courtyard")
tea = root("TeaSet")
produce = root("Produce")


def box(parent, loc, dims, mat, tilt=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=g2b(*loc))
    o = bpy.context.object
    o.dimensions = (dims[0], dims[2], dims[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.rotation_euler.x = tilt
    o.parent = parent
    o.data.materials.append(mats[mat])
    return o


def beam(parent, a, b, rad, mat, rad2=None, sides=10):
    A, B = Vector(g2b(*a)), Vector(g2b(*b))
    bpy.ops.mesh.primitive_cone_add(
        vertices=sides,
        radius1=rad,
        radius2=rad if rad2 is None else rad2,
        depth=(B - A).length,
        location=(A + B) / 2,
    )
    o = bpy.context.object
    o.rotation_euler = (B - A).to_track_quat("Z", "Y").to_euler()
    o.parent = parent
    o.data.materials.append(mats[mat])
    return o


def torus(parent, loc, radius, tube, mat):
    bpy.ops.mesh.primitive_torus_add(
        location=g2b(*loc),
        major_radius=radius,
        minor_radius=tube,
        major_segments=36,
        minor_segments=6,
    )
    o = bpy.context.object
    o.parent = parent
    o.data.materials.append(mats[mat])
    return o


def ellipsoid(parent, loc, size, mat):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, location=g2b(*loc))
    o = bpy.context.object
    o.scale = (size[0], size[2], size[1])
    o.parent = parent
    o.data.materials.append(mats[mat])
    for face in o.data.polygons:
        face.use_smooth = True
    return o


def table(parent, x, y, z, w, h, d):
    box(parent, (x, y + h - 0.035, z), (w, 0.07, d), "Timber")
    for i in [-1, 1]:
        for j in [-1, 1]:
            box(
                parent,
                (x + i * (w / 2 - 0.10), y + h * 0.5, z + j * (d / 2 - 0.09)),
                (0.076, h, 0.076),
                "Bark",
            )


# Creek-side house: two whitewashed gables, a recessed timber front and a tiled overhang.
for x in [-5.9, 0.32]:
    box(garden, (x, 1.30, -0.08), (0.25, 2.63, 4.35), "Lime")
box(garden, (-2.8, 1.30, -2.18), (6.43, 2.63, 0.24), "Lime")
box(garden, (-2.79, 0.19, 2.08), (6.57, 0.38, 0.39), "Stone")
for x, w in [(-5.31, 1.16), (-2.18, 1.15), (-0.12, 0.70)]:
    box(garden, (x, 1.47, 2.06), (w, 2.16, 0.18), "Lime")
for x in [-4.32, -0.98]:
    box(garden, (x, 1.58, 2.04), (1.11, 1.27, 0.12), "Bark")
    for k in range(6):
        box(garden, (x - 0.51 + k * 0.20, 1.59, 2.13), (0.029, 1.21, 0.035), "Timber")
    for y in [1.18, 1.56, 1.96]:
        box(garden, (x, y, 2.14), (1.08, 0.033, 0.037), "Timber")
for x in [-5.85, -3.45, -1.62, 0.22]:
    box(garden, (x, 1.43, 2.28), (0.14, 2.84, 0.15), "Bark")
box(garden, (-2.80, 2.70, 2.29), (6.49, 0.17, 0.21), "Bark")
for x in [-6.05 + i * 0.26 for i in range(26)]:
    for side in [-1, 1]:
        az = -0.10 + side * 1.29
        box(garden, (x, 3.21, az), (0.30, 0.13, 2.84), "Roof", side * 0.34)
        beam(
            garden,
            (x, 3.68, -0.10),
            (x, 2.80, -0.10 + side * 2.64),
            0.055,
            "Roof",
            0.045,
            8,
        )
beam(garden, (-6.03, 3.73, -0.10), (0.60, 3.73, -0.10), 0.10, "Roof", sides=12)
# Bench and window tea setting of the lodging.
table(garden, -4.3, 0, 2.68, 1.42, 0.65, 0.49)
for i in range(3):
    beam(
        garden,
        (-4.73 + i * 0.29, 0.66, 2.70),
        (-4.73 + i * 0.29, 0.75, 2.70),
        0.041,
        "Porcelain",
        0.054,
        16,
    )
    torus(garden, (-4.73 + i * 0.29, 0.75, 2.70), 0.049, 0.005, "Jute")
# The western domestic workspace has a weathered siding wall, small shelves, bamboo and slats.
box(garden, (-10.08, 1.20, -0.14), (4.12, 2.40, 0.16), "Lime")
for x in [-12.13, -8.02]:
    box(garden, (x, 1.35, -0.02), (0.13, 2.73, 0.14), "Bark")
box(garden, (-10.08, 2.56, -0.08), (4.6, 0.15, 1.28), "Roof", 0.12)
for i in range(12):
    x = -11.76 + i * 0.18
    beam(
        garden,
        (x, 0.08, 0.26),
        (x + 0.12, 1.85 + 0.27 * sin(i), 0.10),
        0.026,
        "Bamboo",
        0.018,
        7,
    )
table(garden, -10.0, 0, 1.68, 2.73, 0.81, 1.16)
# Small copper bobbin and loose split strips.
for y in [0.845, 0.99]:
    beam(garden, (-11.08, y, 1.55), (-11.08, y + 0.024, 1.55), 0.117, "Timber", sides=18)
beam(garden, (-11.08, 0.86, 1.55), (-11.08, 0.997, 1.55), 0.076, "Copper", sides=20)
for i in range(7):
    torus(garden, (-11.08, 0.858 + i * 0.018, 1.55), 0.078, 0.006, "Copper")
for i in range(5):
    o = box(
        garden,
        (-10.95 + i * 0.024, 0.847 + i * 0.005, 1.94),
        (0.51, 0.008, 0.028),
        "Reed",
    )
    o.rotation_euler.z = 0.12 * i
# Existing bamboo behind the homestay remains when the greywater system is connected.
leaves = FoliageBatch()
for cx, cz, n, spread in [
    (-7, -2.8, 9, 2),
    (-4.8, -3.4, 7, 1.6),
    (-10.7, -2.5, 7, 2.1),
    (-13.5, 2.0, 5, 1.8),
]:
    for _ in range(n):
        xx, zz = cx + r.uniform(-spread, spread), cz + r.uniform(-spread, spread)
        leaves.add_moso_bamboo(
            r,
            xx,
            -0.03,
            zz,
            mats["Bamboo"],
            mats["Reed"],
            [mats["LeafDark"], mats["Leaf"], mats["LeafLight"]],
        )
leaves.commit(scene, garden, "Grove_")
# Food exhibited after market set-up uses two independently re-used groups.
for parent in [tea, produce]:
    beam(parent, (0, 0.012, 0), (0, 0.041, 0), 0.29, "Timber", 0.31, 36)
    torus(parent, (0, 0.045, 0), 0.289, 0.024, "Jute")
for i in range(6):
    a = i * tau / 6
    x, z = 0.178 * cos(a), 0.174 * sin(a)
    leaf = ellipsoid(tea, (x, 0.062, z), (0.106, 0.013, 0.069), "LeafDark")
    leaf.rotation_euler.z = a
    ellipsoid(tea, (x, 0.104, z), (0.069, 0.048, 0.065), "Rice")
beam(tea, (0.39, 0.038, -0.02), (0.39, 0.212, -0.02), 0.075, "Porcelain", 0.10, 24)
torus(tea, (0.39, 0.215, -0.02), 0.094, 0.009, "Porcelain")
beam(tea, (0.39, 0.208, -0.02), (0.39, 0.212, -0.02), 0.083, "Tea", sides=24)
for i in range(12):
    a = r.uniform(0, tau)
    rr = r.uniform(0.05, 0.22)
    x, z = cos(a) * rr, sin(a) * rr
    tipx = x + r.uniform(-0.09, 0.09)
    tipz = z + r.uniform(-0.08, 0.08)
    beam(
        produce,
        (x, 0.060, z),
        (tipx, r.uniform(0.16, 0.31), tipz),
        r.uniform(0.028, 0.045),
        "BambooShoots",
        0.004,
        8,
    )
for x, z in [(0.39, -0.10), (0.43, 0.155), (0.62, 0.04)]:
    beam(produce, (x, 0.030, z), (x, 0.251, z), 0.080, "Honey", sides=20)
    beam(produce, (x, 0.253, z), (x, 0.278, z), 0.085, "Jute", sides=20)
    torus(produce, (x, 0.23, z), 0.078, 0.005, "Copper")
    box(produce, (x, 0.136, z + 0.079), (0.086, 0.075, 0.006), "Paper")
# Existing lanes continue past the market's shoulder-high walls. Slate roofs and
# layered bamboo hills frame the view out through its open circular courtyard.
for x, z, width, levels in [
    (-11, -22, 6.0, 2),
    (-3.6, -20.7, 5.3, 1),
    (2.6, -23.1, 5.9, 2),
    (9.4, -20.7, 5.1, 2),
    (15.3, -22.8, 5.7, 1),
    (22.1, -21.1, 6.0, 2),
    (-3.0, -32.0, 7, 2),
    (5.5, -30.5, 6.1, 2),
    (14.7, -30.6, 6.4, 2),
]:
    height = 2.45 + 2.05 * (levels - 1)
    box(garden, (x, height / 2, z), (width, height, 3.4), "Lime")
    for side in [-1, 1]:
        box(garden, (x, height + 0.37, z + side * 0.94), (width + 0.57, 0.17, 2.08), "Roof", side * 0.37)
    beam(
        garden,
        (x - width * 0.52, height + 0.77, z),
        (x + width * 0.52, height + 0.77, z),
        0.105,
        "Roof",
        sides=8,
    )
    for floor in range(levels):
        for n in range(3):
            wx = x + (n - 1) * width * 0.32
            wy = 1.50 + floor * 2.04
            box(garden, (wx, wy, z + 1.713), (0.78, 0.89, 0.053), "Black")
            box(garden, (wx, wy, z + 1.748), (0.052, 0.89, 0.025), "Bark")
            box(garden, (wx, wy - 0.43, z + 1.765), (0.9, 0.06, 0.11), "Timber")
    box(garden, (x, 0.9, z + 1.73), (0.80, 1.80, 0.075), "Timber")
    if levels == 2:
        box(garden, (x, 2.52, z + 1.97), (width * 0.79, 0.11, 0.64), "Timber")
        for n in range(11):
            xx = x + (n / 10 - 0.5) * width * 0.76
            beam(garden, (xx, 2.54, z + 2.2), (xx, 3.14, z + 2.2), 0.024, "Bark")
        beam(garden, (x - width * 0.39, 3.15, z + 2.2), (x + width * 0.39, 3.15, z + 2.2), 0.044, "Bark")
screen = FoliageBatch()
for x, z in [
    (-9.1, -19),
    (-7.8, -19.9),
    (-0.5, -20),
    (5.6, -19.7),
    (11.8, -19.6),
    (12.2, -19.9),
    (18.4, -20.8),
    (19.0, -21.1),
    (23.8, -20.0),
]:
    screen.add_moso_bamboo(
        r, x, 0, z, mats["Bamboo"], mats["Reed"], [mats["LeafDark"], mats["Leaf"], mats["LeafLight"]]
    )
screen.commit(scene, garden, "Lane_")
for key, col, ridge_z, peak in [("DistantRidge", "87968d", -47, 13), ("LowerRidge", "718276", -38, 8)]:
    mat = make_matte_material(key, col)

    def ridge_height(x, z):
        profile = 1 - abs(z - ridge_z) / 7
        return -0.4 + profile * (peak + 2.5 * sin(x * 0.103 + ridge_z) + 1.45 * sin(x * 0.23))

    add_heightfield(
        scene,
        garden,
        key,
        list(range(-93, 94, 2)),
        [ridge_z - 7, ridge_z - 3, ridge_z, ridge_z + 4, ridge_z + 7],
        ridge_height,
        mat,
    )

# Static geometry is batched per material within each functional group.
for parent in [garden, tea, produce]:
    for material in mats.values():
        parts = [o for o in parent.children if o.type == "MESH" and o.data.materials[0] == material]
        if not parts:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for part in parts:
            part.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        if len(parts) > 1:
            bpy.ops.object.join()
        parts[0].name = parent.name + "_" + material.name
bpy.ops.export_scene.gltf(
    filepath=str(OUT / "courtyard_props.glb"),
    export_format="GLB",
    export_animations=False,
    export_cameras=False,
    export_lights=False,
)

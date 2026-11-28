"""Bake the northern path and props with Blender from the repository root."""

from pathlib import Path
from math import cos, sin, pi, tau
import random
import sys

import bpy
from mathutils import Vector

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "tools/qingshan/common"))
from botany import FoliageBatch, add_heightfield, g2b, make_matte_material

ASSETS = Path(__file__).resolve().parents[1] / "assets"
rng = random.Random(170215)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
palette = {
    "ForestFloor": "69774e",
    "Track": "99784e",
    "Timber": "765035",
    "Thatch": "978356",
    "Bamboo": "758354",
    "Joint": "b0a17a",
    "Foliage": "687e48",
    "FoliageDark": "3b6450",
    "FoliageLight": "9aa66b",
    "Steel": "66757a",
    "Rubber": "292d2d",
    "CartBlue": "476b73",
    "RedCloth": "be4334",
    "Paper": "e8d1a5",
    "BottleCap": "315857",
    "Jute": "b9aa82",
    "Clay": "8b6251",
    "Stone": "7d857b",
    "Honey": "e6af5b",
    "Water": "73969b",
    "RidgeFar": "788b89",
    "RidgeNear": "496759",
    "RidgeSpruce": "63795d",
}
mats = {name: make_matte_material(name, color) for name, color in palette.items()}


def cube(name, loc, dims, mat, tilt=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=g2b(*loc))
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = (dims[0], dims[2], dims[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.x = tilt
    obj.data.materials.append(mats[mat])
    return obj


def rod(a, b, r, mat, r2=None, sides=10):
    va, vb = Vector(g2b(*a)), Vector(g2b(*b))
    bpy.ops.mesh.primitive_cone_add(
        vertices=sides,
        radius1=r,
        radius2=r if r2 is None else r2,
        depth=(vb - va).length,
        location=(va + vb) / 2,
    )
    o = bpy.context.object
    o.rotation_euler = (vb - va).to_track_quat("Z", "Y").to_euler()
    o.data.materials.append(mats[mat])
    return o


def ring(loc, r, thickness, mat, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(
        location=g2b(*loc),
        major_radius=r,
        minor_radius=thickness,
        major_segments=28,
        minor_segments=6,
        rotation=rotation,
    )
    bpy.context.object.data.materials.append(mats[mat])


def ground(x, z):
    # Keep all designated playable points on a level terrace.
    edge = max(0, -8 - x, x - 11, z - 6)
    return max(0, edge * (0.23 + 0.12 * cos(z * 0.33))) + min(0, (z + 6.2) * 0.8) - 0.017


add_heightfield(
    scene,
    None,
    "Footpath",
    [i * 0.7 for i in range(-37, 38)],
    [i * 0.7 for i in range(-15, 24)],
    ground,
    mats["ForestFloor"],
)


# A worn connected lane from the bamboo stand, past the shed and down to the inlet.
def lane(x):
    return 1.55 - 0.12 * (x + 4) - 0.68 * max(x - 5, 0)


add_heightfield(
    scene,
    None,
    "FarmTrack",
    [i * 0.54 for i in range(-24, 25)],
    [-1.0, -0.6, 0, 0.6, 1.0],
    lambda x, z: 0,
    mats["Track"],
)
track = bpy.data.objects["FarmTrack"]
for v in track.data.vertices:
    x, uv = v.co.x, -v.co.y
    z = lane(x) + uv * (1.30 + 0.2 * cos(x * 0.72))
    v.co.y = -z
    v.co.z = ground(x, z) + 0.025 + 0.003 * cos(x * 2.3 + z)
# Distant mist-softened ridges beyond the opposite embankment.
for name, z, base, high, mat in [
    ("FarRidge", -65, 9, 8, "RidgeFar"),
    ("NearRidge", -49, 6, 5, "RidgeNear"),
]:

    def ridge(x, depth):
        phase = cos(x * 0.067 + z * 0.19) * 0.33 + cos(x * 0.149 + z * 0.47) * 0.21 + sin(x * 0.32) * 0.065
        return -2 + (1 - abs(depth - z) / 10) * (base + high * phase)

    add_heightfield(
        scene, None, name, list(range(-110, 111, 2)), [z - 10, z - 3, z, z + 3, z + 10], ridge, mats[mat]
    )

# Reuse the actual two-period Longwu dam, water hut, and restored forested bank
# as the opposite bank, keeping its identifiable silhouette in the winter view.
source = ROOT / "demos/qingshan-landmarks/模型/龙坞水库"
for filename, prefixes in [
    ("发展前.glb", ("坝头", "坝岸", "水源林地", "水边小屋")),
    ("龙坞水库.glb", ("保护后的林下",)),
]:
    bpy.ops.import_scene.gltf(filepath=str(source / filename))
    for o in list(bpy.context.selected_objects):
        if not o.name.startswith(prefixes):
            bpy.data.objects.remove(o, do_unlink=True)
            continue
        o.name = "WinterRegrowth" if o.name.startswith("保护") else "Dam_" + o.name
        # The full-scale working shore looks across at the 2015 dam and forest.
        o.rotation_euler.z = pi + 0.13
        o.scale = (0.82, 0.82, 0.82)
        o.location = g2b(2, -0.48, -31)
        if "林" in o.name or "Regrowth" in o.name:
            mod = o.modifiers.new("Distant bank LOD", "DECIMATE")
            mod.ratio = 0.32
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.modifier_apply(modifier=mod.name)

batch = FoliageBatch()
# Patterned groves leave a clear line of sight from each interaction camera.
for cx, cz, count, spread in [
    (-9, -1, 8, 2.5),
    (-7, -5, 9, 2.8),
    (-2.8, -6, 6, 2),
    (2.5, -6.9, 4, 1.2),
    (13, -5, 8, 2),
    (16, 1, 5, 2.0),
    (-12, 7, 4, 2),
    (17, 7, 4, 2.0),
]:
    for _ in range(count):
        x, z = cx + rng.uniform(-spread, spread), cz + rng.uniform(-spread, spread)
        batch.add_moso_bamboo(
            rng,
            x,
            ground(x, z),
            z,
            mats["Bamboo"],
            mats["Joint"],
            [mats["Foliage"], mats["FoliageDark"], mats["FoliageLight"]],
        )
# Grass tufts and broadleaf understory at the margins of the damp farm track.
for _ in range(900):
    x, z = rng.uniform(-17, 18), rng.uniform(-6.8, 9)
    if abs(z - lane(x)) < 1.5 or (4 < x < 10 and -5.4 < z < 0):
        continue
    y = ground(x, z)
    h = rng.uniform(0.08, 0.39)
    mat = rng.choice([mats["Foliage"], mats["FoliageDark"], mats["FoliageLight"]])
    for k in range(5):
        a = rng.uniform(0, tau)
        batch.leaf(mat, (x + 0.05 * cos(a), y, z + 0.05 * sin(a)), (0.15 * cos(a), h, 0.15 * sin(a)), 0.018)
batch.commit(scene, None, "Bamboo_")

# Patrol shed: lashed posts, raised purlins, overlapping thatch and woven slats.
for x in [4.50, 7.65]:
    for z in [-3.8, -1.8]:
        rod((x, 0, z), (x, 2.29, z), 0.068, "Bamboo")
        for y in [0.24, 0.58, 0.92, 1.26, 1.60, 1.94, 2.2]:
            rod((x, y, z), (x, y + 0.022, z), 0.077, "Joint")
    rod((x, 2.22, -4.11), (x, 2.76, -2.78), 0.065, "Timber")
    rod((x, 2.76, -2.78), (x, 2.20, -1.47), 0.065, "Timber")
for x in [4.35 + i * 0.33 for i in range(12)]:
    for side in [-1, 1]:
        center_z = -2.78 + side * 0.69
        cube("RoofCourse", (x, 2.51, center_z), (0.38, 0.115, 1.57), "Thatch", side * 0.39)
for x in [4.51 + i * 0.091 for i in range(35)]:
    rod((x, 0.24, -3.81), (x, 1.95, -3.81), 0.030, "Bamboo", 0.023, 6)
for y in [0.4, 1.25, 1.77, 2.22]:
    rod((4.47, y, -3.82), (7.70, y, -3.82), 0.046, "Timber")
for x in [4.55, 7.60]:
    rod((x, 0.15, -3.7), (x, 2.0, -1.80), 0.035, "Joint")
cube("ShedSign", (6.07, 2.07, -1.68), (1.50, 0.34, 0.06), "CartBlue")
# Low bench and folded red sleeves, journal.
for x in [6.65, 7.47]:
    for z in [-1.81, -2.27]:
        cube("Leg", (x, 0.41, z), (0.07, 0.82, 0.07), "Timber")
cube("Desk", (7.05, 0.85, -2.05), (1.05, 0.08, 0.65), "Timber")
cube("Journal", (7.23, 0.908, -2.00), (0.29, 0.04, 0.22), "Paper")
cube("Armband", (6.82, 0.914, -1.97), (0.30, 0.046, 0.19), "RedCloth")

# Chen's three-wheel cargo cycle: front bar, fenders, spoked wheels, cargo bed.
for x, z in [(1.35, -2.34), (2.50, -2.78), (2.50, -1.91)]:
    ring((x, 0.39, z), 0.31, 0.052, "Rubber", (pi / 2, 0, 0))
    ring((x, 0.39, z), 0.29, 0.018, "Steel", (pi / 2, 0, 0))
    for i in range(10):
        a = i * pi / 10
        rod(
            (x - 0.29 * cos(a), 0.39 - 0.29 * sin(a), z),
            (x + 0.29 * cos(a), 0.39 + 0.29 * sin(a), z),
            0.008,
            "Steel",
            sides=4,
        )
for z in [-2.62, -2.02]:
    rod((1.38, 0.43, -2.34), (1.55, 0.97, -2.34), 0.031, "Steel")
    rod((1.55, 0.69, -2.34), (2.45, 0.44, z), 0.041, "CartBlue")
    rod((1.55, 0.69, -2.34), (1.97, 0.91, -2.34), 0.044, "CartBlue")
rod((1.54, 1.04, -2.62), (1.54, 1.04, -2.05), 0.026, "Steel")
cube("Saddle", (1.94, 0.93, -2.34), (0.28, 0.09, 0.26), "Rubber")
cube("Bed", (2.61, 0.72, -2.34), (1.09, 0.13, 0.82), "CartBlue")
for z in [-2.75, -1.93]:
    cube("BlueTruckSide", (2.60, 0.92, z), (1.12, 0.33, 0.055), "CartBlue")
for i in range(9):
    xx = 2.12 + (i % 3) * 0.17
    yy = 0.90 + (i // 3) * 0.08
    rod((xx, yy, -2.66), (xx + 0.26, yy + 0.09, -1.92), 0.036, "Bamboo", 0.029)

# Xiaolin's half-tied fertiliser sack and Kangbo's repaired coarse tea bowl.
for x, z in [(-4.10, 0.09), (-4.46, -0.03)]:
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=9, location=g2b(x, 0.29, z))
    o = bpy.context.object
    o.scale = (0.25, 0.17, 0.32)
    o.data.materials.append(mats["Jute"])
    for poly in o.data.polygons:
        poly.use_smooth = True
    rod((x, 0.52, z), (x, 0.68, z), 0.088, "Jute", 0.056)
    ring((x, 0.58, z), 0.079, 0.012, "Timber")
cube("Bench", (-3.14, 0.67, -0.02), (0.86, 0.10, 0.39), "Timber")
for x in [-3.42, -2.85]:
    cube("Leg", (x, 0.31, -0.02), (0.09, 0.62, 0.22), "Timber")
rod((-3.17, 0.73, -0.02), (-3.17, 0.89, -0.02), 0.085, "Clay", 0.135, 24)
ring((-3.17, 0.888, -0.02), 0.126, 0.012, "Honey")
rod((-3.17, 0.893, -0.02), (-3.17, 0.897, -0.02), 0.114, "Timber", sides=24)
cube("TuitionSlip", (-2.89, 0.727, 0.04), (0.21, 0.008, 0.17), "Paper")

# Retest station: rough plank tabletop, rails and hung handled sampling dipper.
for x in [7.31, 8.65]:
    for z in [-5.20, -5.93]:
        cube("StationLeg", (x, 0.47, z), (0.11, 0.94, 0.11), "Timber")
for i in range(4):
    cube("TopPlank", (7.98, 0.97, -5.91 + i * 0.23), (1.70, 0.105, 0.22), "Timber")
for z in [-5.87, -5.25]:
    cube("Brace", (7.98, 0.60, z), (1.44, 0.085, 0.065), "Bamboo")
for x in [6.6, 9.45, 11.45]:
    cube("Post", (x, 0.54, -6.47), (0.10, 1.08, 0.10), "Timber")
for y in [0.39, 0.84]:
    rod((6.6, y, -6.47), (11.45, y, -6.47), 0.041, "Bamboo")
rod((8.50, 1.06, -5.17), (8.74, 1.08, -5.90), 0.022, "Timber")
rod((8.74, 1.05, -5.90), (8.74, 1.17, -5.90), 0.075, "Steel", 0.095)
cube("MarkerPost", (9.05, 0.72, -6.66), (0.09, 1.44, 0.10), "Timber")
cube("StationPlaque", (9.05, 1.42, -6.62), (1.00, 0.46, 0.065), "CartBlue")

# Two trail lanterns, each with a small glowing gauze globe enclosed in a cage.
for x, z in [(-5.72, 0.74), (0.00, -0.50), (7.43, -1.5)]:
    rod((x, 0, z), (x, 1.80, z), 0.043, "Timber")
    rod((x, 1.76, z), (x + 0.29, 1.76, z), 0.027, "Timber")
    rod((x + 0.25, 1.76, z), (x + 0.25, 1.56, z), 0.013, "Steel")
    rod((x + 0.25, 1.26, z), (x + 0.25, 1.52, z), 0.112, "Honey", 0.096, 16)
    for y in [1.24, 1.52]:
        rod((x + 0.25, y, z), (x + 0.25, y + 0.035, z), 0.128, "Steel", sides=12)
    for a in [0, pi / 2, pi, 3 * pi / 2]:
        px = x + 0.25 + 0.10 * cos(a)
        pz = z + 0.10 * sin(a)
        rod((px, 1.27, pz), (px, 1.51, pz), 0.009, "Steel", sides=4)
# Imported landmark finishes use project materials at runtime. Keep only the
# source silhouettes and solid-color placeholders, never embed its shared maps.
stone_palette = {
    "graybrick": "737a74",
    "stone": "7a857b",
    "pave": "a19882",
    "soil": "655d44",
    "bamboo": "7c8052",
    "white": "c3bdab",
    "wood": "74614b",
    "glass": "91a6a2",
    "darkglass": "536865",
    "water": "80a39c",
}
for obj in scene.objects:
    if not (obj.name.startswith("Dam_") or obj.name.startswith("WinterRegrowth")):
        continue
    for slot in obj.material_slots:
        mat = slot.material
        if not mat:
            continue
        name = mat.name.split(".")[0]
        if name in stone_palette:
            replacement = "DamFinish_" + name
            slot.material = bpy.data.materials.get(replacement) or make_matte_material(
                replacement, stone_palette[name]
            )
# Collapse static props by material; retain terrain, the dam and seasonal nodes.
for mat in mats.values():
    parts = [
        o
        for o in scene.objects
        if o.type == "MESH" and len(o.data.materials) == 1 and o.data.materials[0] == mat
    ]
    if not parts:
        continue
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    parts[0].name = "Surface_" + mat.name
bpy.ops.object.select_all(action="DESELECT")
bpy.ops.export_scene.gltf(
    filepath=str(ASSETS / "north_slope.glb"),
    export_format="GLB",
    export_animations=False,
    export_cameras=False,
    export_lights=False,
    export_extras=False,
)

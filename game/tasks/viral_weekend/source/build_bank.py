"""Stone-step creek inlet, queued summer cars, collapsed turf and restored native shore."""

from pathlib import Path
from math import sin, cos, pi, tau, exp
import sys, random
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[4]
OUT = Path(__file__).resolve().parents[1] / "assets"
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/qingshan/common"))
from botany import (
    FoliageBatch,
    add_heightfield,
    add_mesh_godot,
    g2b,
    make_matte_material,
)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
rng = random.Random(202307)


def group(name):
    o = bpy.data.objects.new(name, None)
    scene.collection.objects.link(o)
    return o


land = group("Bank")
camp = group("CampPressure")
turf = group("RestoredBank")
colors = {
    "Soil": "807258",
    "Dirt": "685644",
    "Wet": "4c4939",
    "Moss": "71804e",
    "Green": "738545",
    "Gold": "a8a367",
    "Bamboo": "7a934f",
    "Node": "a7a575",
    "Leaf": "738b55",
    "ShadowLeaf": "426541",
    "Grass": "849060",
    "Rush": "617954",
    "Stone": "9b998c",
    "Basalt": "7e8174",
    "Wood": "987a56",
    "Bark": "65553a",
    "Sheet": "c0bb9f",
    "Iron": "5d6261",
    "Tire": "353838",
    "Chrome": "adb4ac",
    "Glass": "344d54",
    "White": "d6d4c7",
    "Ochre": "a97549",
    "Blue": "627986",
    "Cabin": "8d9588",
    "Teal": "637b73",
    "Sail": "c0ac7d",
    "Hem": "9a724a",
    "Red": "ad5446",
    "Ash": "524d43",
    "Char": "36362e",
    "Cup": "cbbba0",
    "Bottle": "a2aba2",
    "Foam": "d0d9bc",
    "Sand": "b19a75",
    "Daisies": "c1be7f",
    "Lamp": "e5ca7d",
    "Track": "5d523e",
}
mats = {k: make_matte_material(k, v, double_sided=True) for k, v in colors.items()}


def finish(o, p, mat):
    o.parent = p
    o.data.materials.append(mats[mat])
    return o


def box(p, loc, dims, mat):
    bpy.ops.mesh.primitive_cube_add(size=1, location=g2b(*loc))
    o = bpy.context.object
    o.dimensions = (dims[0], dims[2], dims[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(o, p, mat)


def beam(p, a, b, rad, mat, r2=None, n=10):
    a, b = Vector(g2b(*a)), Vector(g2b(*b))
    bpy.ops.mesh.primitive_cone_add(
        vertices=n,
        radius1=rad,
        radius2=rad if r2 is None else r2,
        depth=(b - a).length,
        location=(a + b) / 2,
    )
    o = bpy.context.object
    o.rotation_euler = (b - a).to_track_quat("Z", "Y").to_euler()
    return finish(o, p, mat)


def stone(p, x, y, z, w, h, d, mat):
    bpy.ops.mesh.primitive_ico_sphere_add(
        subdivisions=1, radius=1, location=g2b(x, y, z)
    )
    o = bpy.context.object
    o.scale = w / 2, d / 2, h / 2
    o.rotation_euler.z = rng.uniform(-0.35, 0.35)
    return finish(o, p, mat)


def mesh(p, name, v, f, mat):
    return add_mesh_godot(scene, p, name, v, f, None, mats[mat])


def edge(x):
    # Narrow wooded spurs bring both banks of the inlet back into the ground.
    return (
        -2.30
        + 0.29 * sin(0.53 * x)
        + 0.32 * sin(0.90 * x + 1)
        - 3.80 * exp(-(((x + 5.85) / 1.43) ** 2))
        - 4.42 * exp(-(((x + 0.62) / 1.36) ** 2))
        - 1.63 * exp(-(((x - 1.18) / 1.45) ** 2))
        - 5.9 * exp(-(((x - 10.4) / 2.65) ** 2))
    )


def level(x, z):
    t = max(0, min(1, (edge(x) + 0.54 - z) / 1.18))
    return -0.038 - t * 0.60 + min(t, 1 - t) * 0.13 * sin(x * 4)


add_heightfield(
    scene,
    land,
    "ShoreSoil",
    [x / 2 for x in range(-85, 86)],
    [
        -11,
        -8,
        -6,
        -4.5,
        -4,
        -3.6,
        -3.3,
        -3,
        -2.7,
        -2.4,
        -2.1,
        -1.8,
        -1.4,
        -0.8,
        0,
        1.3,
        3,
        7,
        20,
        36,
    ],
    level,
    mats["Soil"],
)
# Stacked, worn granite steps descend into the creek; turf and boulders sit on the actual edge.
for j in range(7):
    x = -4.11 - j * 0.21
    z = -1.98 - j * 0.30
    y = -0.035 - j * 0.047
    for i in range(3):
        slab = box(
            land,
            (x + (i - 1) * 0.456, y, z),
            (0.448, 0.093, 0.327),
            "Stone" if (i + j) % 3 else "Basalt",
        )
        slab.rotation_euler.z = (i - j + 1) * 0.010
for i in range(115):
    x = rng.uniform(-14.5, 16)
    z = edge(x) + rng.uniform(-0.93, 0.58)
    u = rng.uniform(0.13, 0.70)
    y = level(x, z)
    stone(
        land,
        x,
        y + 0.005,
        z,
        u * 1.33,
        u * 0.51,
        u,
        rng.choice(["Stone", "Basalt", "Moss"]),
    )
for i in range(39):
    x = -5.5 + rng.uniform(-1.35, 1.24)
    z = -3.15 + rng.uniform(-1.66, 1.32)
    u = rng.uniform(0.38, 0.98)
    stone(
        land,
        x,
        level(x, z) + u * 0.15,
        z,
        u * 1.30,
        u * 0.66,
        u,
        rng.choice(["Basalt", "Basalt", "Moss"]),
    )
# The rutted, humid larval bank flanks the shallow shelves.
for side in [-1, 1]:
    points = []
    for j in range(17):
        xx = -2.48 + j * 0.036 + side * 0.31
        zz = -2.30 + j * 0.111
        yy = level(xx, zz) + 0.005
        points.extend([(xx - 0.077, yy, zz), (xx + 0.077, yy, zz)])
        if j % 2 == 0:
            for k in [-1, 1]:
                tread = box(
                    camp,
                    (xx + 0.036 * k, yy + 0.002, zz + 0.011),
                    (0.07, 0.003, 0.015),
                    "Dirt",
                )
                tread.rotation_euler.z = k * 0.37
    mesh(
        camp,
        "TireImpression",
        points,
        [(2 * j, 2 * j + 2, 2 * j + 3, 2 * j + 1) for j in range(16)],
        "Track",
    )


# Clusters of rushes, moss and grass blades are batched by material.
def patch(p, x, z, n, spread, strong=False):
    leaves = []
    faces = []
    for _ in range(n):
        xx = x + rng.uniform(-spread, spread)
        zz = z + rng.uniform(-spread, spread)
        y = level(xx, zz) + 0.002
        a = rng.uniform(-pi, pi)
        w = rng.uniform(0.009, 0.026)
        h = rng.uniform(0.10, 0.31) if strong else rng.uniform(0.065, 0.17)
        dx, dz = cos(a), sin(a)
        j = len(leaves)
        leaves.extend(
            [
                (xx - dz * w, y, zz + dx * w),
                (xx + dz * w, y, zz - dx * w),
                (xx + 0.10 * dx, y + h * 0.64, zz + 0.10 * dz),
                (xx + 0.17 * dx, y + h, zz + 0.17 * dz),
            ]
        )
        faces.extend([(j, j + 1, j + 2), (j + 1, j + 3, j + 2)])
    mesh(p, "RushPatch", leaves, faces, rng.choice(["Grass", "Rush", "Gold", "Leaf"]))


for i in range(115):
    x = rng.uniform(-17, 18)
    z = edge(x) + rng.uniform(0.12, 1.14)
    if -3 < x < -1.5 and z > -2:
        continue
    patch(land, x, z, rng.randrange(12, 27), rng.uniform(0.18, 0.42))
for j in range(52):
    x = rng.uniform(-4.25, -1.05)
    z = edge(x) + rng.uniform(0.18, 1.24)
    patch(turf, x, z, 27, 0.22, True)
for zz, base in [(-35, 8.4), (-48, 13.0), (-59, 16.0)]:

    def ridge(x, z):
        strength = max(0, 1 - abs(z - zz) / 8)
        return -0.42 + strength * (
            base + 1.85 * sin(x * 0.088 + zz) + 1.4 * sin(x * 0.17 + 2)
        )

    add_heightfield(
        scene,
        land,
        "ReservoirRidge",
        list(range(-73, 74, 3)),
        [zz - 8, zz - 4, zz, zz + 4, zz + 8],
        ridge,
        make_matte_material(
            f"Mountain{base}",
            ["617868", "788977", "8a998a"][[8.4, 13.0, 16.0].index(base)],
        ),
    )
# Tall bamboo and a small damp grove frame the inhabitants, leaving the lake view open.
forest = FoliageBatch()
for x, z, n, r in [
    (-14.8, -1, 9, 2),
    (-6.7, -3.5, 7, 0.6),
    (-4.9, -4.6, 5, 0.55),
    (-0.69, -5.35, 9, 0.62),
    (15, -3.9, 13, 1.3),
    (10.3, -7.8, 7, 1.3),
    (-14, 5.8, 12, 1.2),
    (14, 7, 8, 1.0),
]:
    for _ in range(n):
        xx = x + rng.uniform(-r, r)
        zz = z + rng.uniform(-r, r)
        y = level(xx, zz) - 0.04
        forest.add_moso_bamboo(
            rng,
            xx,
            y,
            zz,
            mats["Bamboo"],
            mats["Node"],
            [mats["Leaf"], mats["ShadowLeaf"], mats["Grass"]],
        )
forest.commit(scene, land, "CreekBamboo_")
# A paved, stone-footed landing meets the protected trail, with a dry step at the counter.
for i in range(6):
    for j in range(5):
        xx = -0.48 + i * 0.41 + (0.026 if j % 2 else 0)
        zz = -2.49 + j * 0.39
        box(
            land,
            (xx, -0.031, zz),
            (0.396, 0.085, 0.379),
            "Basalt" if (i + j) % 4 == 1 else "Stone",
        )
# Dense broadleaved shelter across the dam adds a second scale between bamboo and the mountains.
for i in range(73):
    tx = -38 + i * 1.03 + rng.uniform(-0.60, 0.60)
    tz = -25 - rng.uniform(0, 4.2)
    height = rng.uniform(2.35, 4.7)
    beam(
        land,
        (tx, -0.55, tz),
        (tx, height * 0.7, tz),
        rng.uniform(0.07, 0.14),
        "Bark",
        n=6,
    )
    for j in range(3):
        xx = tx + rng.uniform(-0.65, 0.65)
        zz = tz + rng.uniform(-0.72, 0.72)
        stone(
            land,
            xx,
            height - j * 0.35,
            zz,
            1.92 + rng.random(),
            1.44 + rng.random() * 0.8,
            1.53 + rng.random(),
            rng.choice(["Leaf", "ShadowLeaf", "Grass"]),
        )


# Low, angular station wagons; windows are separate sloped quads, with wheel hubs and roof rails.
def car(x, z, yaw, paint, scale=1):
    def at(px, py, pz):
        return (
            x + scale * (cos(yaw) * px + sin(yaw) * pz),
            py * scale,
            z + scale * (cos(yaw) * pz - sin(yaw) * px),
        )

    def block(px, py, pz, w, h, d, mat):
        o = box(camp, at(px, py, pz), (w * scale, h * scale, d * scale), mat)
        o.rotation_euler.z = -yaw

    levels = [
        (-1.91, 0.55, 0.70),
        (-1.63, 0.80, 0.82),
        (1.65, 0.84, 0.82),
        (1.89, 0.63, 0.72),
    ]
    verts = []
    for zz, hh, ww in levels:
        verts.extend(
            [at(-ww, 0.27, zz), at(ww, 0.27, zz), at(ww, hh, zz), at(-ww, hh, zz)]
        )
    fs = [(0, 3, 2, 1), (12, 13, 14, 15)]
    for row in range(3):
        for k in range(4):
            fs.append(
                (
                    4 * row + k,
                    4 * row + (k + 1) % 4,
                    4 * row + 4 + (k + 1) % 4,
                    4 * row + 4 + k,
                )
            )
    mesh(camp, "CarBody", verts, fs, paint)
    a = [
        (-0.71, 0.79, -1.48),
        (0.71, 0.79, -1.48),
        (0.61, 1.45, -1.22),
        (-0.61, 1.45, -1.22),
    ]
    b = [
        (-0.76, 0.81, 0.99),
        (0.76, 0.81, 0.99),
        (0.58, 1.45, 0.41),
        (-0.58, 1.45, 0.41),
    ]
    v = [at(*p) for p in a + b]
    mesh(
        camp,
        "Glazing",
        v,
        [(0, 1, 2, 3), (4, 7, 6, 5), (0, 3, 7, 4), (1, 5, 6, 2), (3, 2, 6, 7)],
        "Glass",
    )
    block(0, 1.458, -0.39, 1.29, 0.085, 1.77, paint)
    for sign in [-1, 1]:
        for zz in [-1.24, 0.05, 0.51]:
            beam(
                camp,
                at(sign * 0.725, 0.79, zz),
                at(sign * 0.60, 1.46, (zz - 0.15)),
                0.034,
                paint,
            )
        beam(
            camp,
            at(sign * 0.51, 1.54, -1.18),
            at(sign * 0.51, 1.54, 0.32),
            0.026,
            "Chrome",
        )
        for wheelz in [-1.16, 1.19]:
            beam(
                camp,
                at(sign * 0.75, 0.344, wheelz),
                at(sign * 0.87, 0.344, wheelz),
                0.326 * scale,
                "Tire",
                n=18,
            )
            beam(
                camp,
                at(sign * 0.875, 0.344, wheelz),
                at(sign * 0.89, 0.344, wheelz),
                0.174 * scale,
                "Chrome",
                n=12,
            )
        block(sign * 0.59, 0.626, 1.857, 0.24, 0.117, 0.071, "Lamp")
        block(sign * 0.61, 0.63, -1.858, 0.22, 0.12, 0.058, "Red")
        block(sign * 0.845, 0.96, 0.61, 0.18, 0.12, 0.22, paint)
    block(0, 0.49, 1.90, 0.457, 0.114, 0.025, "Blue")


for args in [
    (-10.86, -1.73, -1.24, "White", 0.91),
    (-13.30, 1.05, -0.24, "Blue", 0.95),
    (-12.42, 4.63, -0.15, "Ochre", 0.89),
    (-9.20, 5.86, -1.2, "Cabin", 0.82),
    (5.14, -2.18, 1.24, "Teal", 0.91),
    (12.58, -2.65, -0.81, "White", 0.83),
]:
    car(*args)


# Two wind-bent tent awnings, sewn panels with ropes and visible pegs.
def tarp(x, z, w, d):
    v = []
    for i in range(5):
        for j in range(5):
            xx = (i / 4 - 0.5) * w
            zz = (j / 4 - 0.5) * d
            yy = (
                1.08
                + (
                    0.61
                    if i in [0, 4] and j in [0, 4]
                    else 0.35 * (abs(i - 2) + abs(j - 2)) / 4
                )
                + 0.29 * (1 - abs(i - 2) / 2)
            )
            v.append((x + xx, yy, z + zz))
    fs = [
        (i * 5 + j, i * 5 + j + 1, (i + 1) * 5 + j + 1, (i + 1) * 5 + j)
        for i in range(4)
        for j in range(4)
    ]
    mesh(camp, "CanvasSail", v, fs, "Sail")
    for i in [0, 4]:
        for j in [0, 4]:
            a = v[i * 5 + j]
            xx, yy, zz = a
            beam(camp, (xx, 0, zz), a, 0.022, "Iron")
            peg = (xx + (i - 2) * 0.18, 0.045, zz + (j - 2) * 0.17)
            beam(camp, a, peg, 0.009, "Hem", n=6)
            beam(
                camp,
                (peg[0], 0, peg[2]),
                (peg[0] + 0.03, 0.17, peg[2]),
                0.015,
                "Iron",
                n=6,
            )
    for i in range(4):
        beam(camp, v[i * 5 + 2], v[(i + 1) * 5 + 2], 0.009, "Hem", n=6)


tarp(-9.35, -1.33, 2.65, 1.78)
tarp(3.92, -1.75, 2.36, 1.56)
# Collapsible chair, fire bowl, takeaway cups, lids and skewers by the N1 post.
for x, z in [(-9.86, -0.73), (-8.91, -1.33), (4.43, -1.67)]:
    box(camp, (x, 0.42, z), (0.44, 0.047, 0.41), "Sheet")
    o = box(camp, (x, 0.62, z - 0.18), (0.44, 0.37, 0.046), "Sheet")
    o.rotation_euler.x = -0.13
    for s in [-1, 1]:
        beam(
            camp,
            (x + s * 0.17, 0.035, z + 0.19),
            (x + s * 0.17, 0.64, z - 0.20),
            0.014,
            "Iron",
        )
        beam(
            camp,
            (x + s * 0.17, 0.035, z - 0.15),
            (x + s * 0.17, 0.44, z + 0.18),
            0.014,
            "Iron",
        )
for x, z in [
    (-8.23, -1.67),
    (-7.96, -1.51),
    (-8.41, -1.40),
    (-8.07, -1.90),
    (-7.65, -1.82),
]:
    y = level(x, z) + 0.11
    beam(
        camp,
        (x, y - 0.084, z),
        (x + 0.045, y + 0.09, z + 0.021),
        0.044,
        "Cup",
        0.077,
        n=14,
    )
    beam(
        camp,
        (x + 0.045, y + 0.089, z + 0.021),
        (x + 0.047, y + 0.104, z + 0.024),
        0.082,
        "White",
        n=14,
    )
    beam(
        camp,
        (x + 0.052, y + 0.10, z + 0.02),
        (x + 0.081, y + 0.227, z + 0.034),
        0.007,
        "Red",
        n=6,
    )
for x, z in [(-8.72, -1.84), (-8.78, -1.57), (-8.51, -1.89)]:
    stone(camp, x, 0.023, z, 0.38, 0.058, 0.26, "Ash")
    for q in range(4):
        stone(
            camp,
            x + rng.uniform(-0.13, 0.11),
            0.041,
            z + rng.uniform(-0.09, 0.11),
            0.10,
            0.055,
            0.073,
            "Char",
        )
# Negotiation desk is under a practical riverside shelter; the front remains clear at close range.
for i in range(5):
    box(land, (7.55, 0.842, 0.08 + (i - 2) * 0.218), (2.48, 0.081, 0.214), "Wood")
for xx in [6.53, 8.57]:
    for zz in [-0.35, 0.48]:
        box(land, (xx, 0.41, zz), (0.105, 0.82, 0.102), "Bark")
    box(land, (xx, 0.20, 0.08), (0.06, 0.07, 0.91), "Bark")
box(land, (7.55, 0.715, 0.49), (2.37, 0.16, 0.06), "Bark")
for xx in [6.12, 9.02]:
    beam(land, (xx, -0.01, -0.82), (xx, 2.34, -0.82), 0.073, "Wood", n=12)
for x in [6.11 + i * 0.25 for i in range(13)]:
    beam(land, (x, 2.34, -1.35), (x, 2.29, -0.15), 0.055, "Wood", 0.048, 8)
# Two folded, weathered map boards at the reservation path.
for x in [11.05, 13.45]:
    box(land, (x, 0.087, 0.06), (0.42, 0.174, 0.43), "Stone")
    box(land, (x, 1.18, 0.06), (0.125, 2.19, 0.134), "Bark")
box(land, (12.25, 2.19, 0.06), (2.62, 0.19, 0.25), "Wood")
# Collect ornaments in draw-call sized material batches within each mutable group.
for p in [land, camp, turf]:
    for mat in mats.values():
        parts = [
            o for o in p.children if o.type == "MESH" and o.data.materials[0] == mat
        ]
        if not parts:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in parts:
            o.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        if len(parts) > 1:
            bpy.ops.object.join()
        parts[0].name = p.name + "_" + mat.name
bpy.ops.export_scene.gltf(
    filepath=str(OUT / "stone_step_inlet.glb"),
    export_format="GLB",
    export_lights=False,
    export_cameras=False,
    export_animations=False,
)

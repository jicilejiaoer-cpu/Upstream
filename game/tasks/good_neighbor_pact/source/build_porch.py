"""Build the five bays of the visitors' porch, tea house, autumn bamboo and lane in Godot metres."""

from pathlib import Path
import sys, random
from math import sin
import bpy
from mathutils import Vector

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "tools/qingshan/common"))
from botany import FoliageBatch, add_heightfield, g2b, make_matte_material

OUT = Path(__file__).resolve().parents[1] / "assets"
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
rng = random.Random(202209)
colors = {
    "Wood": "9f7853",
    "Frame": "654d39",
    "Oak": "c39158",
    "Roof": "58615d",
    "Plaster": "d5c8ad",
    "Stone": "9a978b",
    "Bamboo": "84935c",
    "Node": "9aa171",
    "Foliage": "587b52",
    "Leaf": "76935c",
    "DryLeaf": "9d9e67",
    "Glass": "424d48",
    "Cloth": "853e38",
    "Metal": "746e5e",
    "Paper": "d6c6a2",
    "Pot": "897460",
    "Jade": "557765",
}
mats = {k: make_matte_material(k, v, double_sided=True) for k, v in colors.items()}
parent = bpy.data.objects.new("VisitorsPorch", None)
scene.collection.objects.link(parent)


def finish(o, m):
    o.data.materials.append(mats[m])
    o.parent = parent
    return o


def box(x, y, z, w, h, d, m, tilt=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=g2b(x, y, z))
    o = bpy.context.object
    o.dimensions = (w, d, h)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.rotation_euler.x = tilt
    return finish(o, m)


def beam(a, b, r, m, R=None, n=10):
    a, b = Vector(g2b(*a)), Vector(g2b(*b))
    bpy.ops.mesh.primitive_cone_add(
        vertices=n,
        radius1=r,
        radius2=r if R is None else R,
        depth=(b - a).length,
        location=(a + b) / 2,
    )
    o = bpy.context.object
    o.rotation_euler = (b - a).to_track_quat("Z", "Y").to_euler()
    return finish(o, m)


def bench(x, z, w, h, d):
    for i in range(4):
        box(x, h - 0.038, z + (i - 1.5) * d / 4, w, 0.075, d / 4 - 0.006, "Wood")
    for s in (-1, 1):
        for t in (-1, 1):
            box(
                x + s * (w / 2 - 0.12),
                h * 0.47,
                z + t * (d / 2 - 0.10),
                0.075,
                h * 0.94,
                0.075,
                "Frame",
            )
        box(x + s * (w / 2 - 0.12), h * 0.26, z, 0.061, 0.05, d - 0.12, "Frame")
    box(x, h * 0.33, z, w - 0.16, 0.055, 0.065, "Oak")
    for side in [-1, 1]:
        box(x, h - 0.113, z + side * (d / 2 - 0.065), w - 0.12, 0.113, 0.048, "Frame")


def house(x, z, w, h=2.82, d=3.9, windows=3):
    box(x, h / 2, z, w, h, d, "Plaster")
    for side in (-1, 1):
        box(
            x,
            h + 0.37,
            z + side * d * 0.27,
            w + 0.6,
            0.13,
            d * 0.61,
            "Roof",
            side * 0.32,
        )
    for j in range(round(w / 0.33)):
        xx = x - w / 2 - 0.12 + j * 0.33
        for side in [-1, 1]:
            beam(
                (xx, h + 0.73, z),
                (xx, h + 0.019, z + side * (d * 0.56)),
                0.052,
                "Roof",
                0.043,
                n=8,
            )
    beam((x - w * 0.52, h + 0.78, z), (x + w * 0.52, h + 0.78, z), 0.105, "Roof", n=10)
    front = z + d / 2
    for side in [-1, 1]:
        box(
            x + side * (w / 2 - 0.21),
            h / 2,
            front + 0.055,
            0.133,
            h + 0.10,
            0.141,
            "Frame",
        )
    for j in range(windows):
        xx = x + (j - (windows - 1) / 2) * w / (windows + 0.4)
        box(xx, 1.44, front + 0.038, 0.85, 1.1, 0.079, "Frame")
        box(xx, 1.45, front + 0.079, 0.70, 0.96, 0.055, "Glass")
        for k in [-1, 0, 1]:
            box(xx + k * 0.21, 1.45, front + 0.114, 0.03, 0.98, 0.021, "Oak")
        for y in [1.17, 1.65]:
            box(xx, y, front + 0.12, 0.73, 0.028, 0.022, "Oak")
    box(x, h - 0.06, front + 0.092, w - 0.22, 0.20, 0.18, "Frame")


# Four work/display bays on the original centre's south apron.
bench(-7.72, 1.36, 2.95, 0.86, 1.08)
bench(-3.32, 1.38, 3.28, 0.86, 1.1)
bench(0.82, 1.4, 2.57, 0.86, 1.08)
bench(-11.38, 0.66, 2.10, 0.88, 0.96)
# Letterpress iron stand, brass type and bounded red borrowing ledger.
for x in [-0.23, 0.03]:
    beam((x, 0.87, 1.09), (x, 1.02, 1.09), 0.038, "Metal", n=8)
    box(x, 1.025, 1.09, 0.096, 0.025, 0.18, "Metal")
for i in range(7):
    box(-0.24 + i * 0.067, 0.885, 1.71, 0.051, 0.047, 0.078, "Metal")
# Braced display wall with dual-framed openings.
for x in [2.66, 6.95]:
    box(x, 1.17, 0.65, 0.14, 2.34, 0.17, "Frame")
    box(x, 0.10, 0.65, 0.35, 0.20, 0.44, "Stone")
box(4.81, 1.35, 0.65, 4.26, 1.91, 0.11, "Wood")
for y in [0.42, 2.29]:
    box(4.81, y, 0.724, 4.42, 0.115, 0.16, "Frame")
for x in [2.72, 5.70, 6.90]:
    box(x, 1.35, 0.73, 0.065, 1.85, 0.075, "Oak")
box(4.81, 2.39, 0.63, 4.66, 0.12, 0.57, "Roof", 0.06)
# Tea host's 08 lodging, across the forecourt; the new plaque fits under the timber lintel.
house(10.55, -1.67, 6.30, 3.10, 3.7, 3)
box(10.35, 1.14, 0.255, 1.48, 2.28, 0.17, "Frame")
for k in range(7):
    box(9.763 + 0.195 * k, 1.05, 0.35, 0.187, 2.08, 0.075, "Wood")
for x in [9.54, 11.16]:
    box(x, 1.27, 0.36, 0.13, 2.57, 0.19, "Frame")
box(10.35, 2.51, 0.37, 1.83, 0.21, 0.22, "Frame")
for x in [10.2, 10.50]:
    beam((x, 1.10, 0.414), (x, 1.1, 0.48), 0.042, "Metal", n=12)
bench(12.12, 0.89, 1.06, 0.59, 0.54)
for i in range(3):
    x = 11.85 + i * 0.23
    beam((x, 0.60, 0.89), (x, 0.68, 0.89), 0.043, "Jade", 0.065, n=18)
    beam((x, 0.681, 0.89), (x, 0.686, 0.89), 0.05, "Pot", n=18)
# Real bamboo bundles register the historical use behind the miniature of the old lumber yard.
for i in range(7):
    y = 0.075 + (i // 4) * 0.11
    z = -0.70 + (i % 4) * 0.13
    beam((-13.23, y, z), (-10.93, y + 0.012, z + 0.05), 0.067, "Bamboo", 0.052)
    for j in range(5):
        beam((-13.1 + j * 0.39, y, z), (-13.08 + j * 0.39, y, z), 0.070, "Node")
# Local paving and a thin strip of autumn verge, adjoining the actual site model.
for i in range(26):
    x = -14.2 + i * 1.13
    for j in range(3):
        box(x + 0.22 * (j % 2), -0.040, 2.0 + j * 1.11, 1.09, 0.068, 1.08, "Stone")
forest = FoliageBatch()
for cx, cz, count in [
    (-15, 0, 8),
    (-13, -6, 7),
    (16, -2, 8),
    (7.5, -7.5, 7),
    (15, -11, 7),
    (-10, -16, 8),
]:
    for _ in range(count):
        forest.add_moso_bamboo(
            rng,
            cx + rng.uniform(-1.6, 1.6),
            -0.06,
            cz + rng.uniform(-1.42, 1.42),
            mats["Bamboo"],
            mats["Node"],
            [mats["Leaf"], mats["Foliage"], mats["DryLeaf"]],
        )
forest.commit(scene, parent, "BambooGrove_")
for x, z, w in [(-18, -15, 5.0), (17, -19, 5.6), (23, -19, 6.2), (6, -23, 5.8)]:
    house(x, z, w, 3.45, 4.4)
for name, depth, peak, hue in [
    ("BackRidge", -39, 10, "86958a"),
    ("NearRidge", -29, 6.5, "718776"),
]:

    def elev(x, z):
        return -0.8 + (1 - abs(z - depth) / 6) * (
            peak + 1.7 * sin(x * 0.105 + depth) + 1.4 * sin(x * 0.29)
        )

    add_heightfield(
        scene,
        parent,
        name,
        list(range(-70, 71, 4)),
        [depth - 6, depth - 3, depth, depth + 3, depth + 6],
        elev,
        make_matte_material(name, hue),
    )
for mat in mats.values():
    parts = [
        o for o in parent.children if o.type == "MESH" and o.data.materials[0] == mat
    ]
    if not parts:
        continue
    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    parts[0].name = "Porch_" + mat.name
bpy.ops.export_scene.gltf(
    filepath=str(OUT / "pact_porch.glb"),
    export_format="GLB",
    export_lights=False,
    export_cameras=False,
    export_animations=False,
)

"""Silt trap stone, emergent reeds and submerged water plants on a three-cell demonstration stream."""

from math import sin, cos, tau
from pathlib import Path
import random, sys
import bpy
from mathutils import Vector

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "tools/qingshan/common"))
from botany import FoliageBatch, make_matte_material, g2b

OUT = Path(__file__).resolve().parents[1] / "assets"
r = random.Random(201909)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def group(name):
    node = bpy.data.objects.new(name, None)
    scene.collection.objects.link(node)
    return node


def sphere(parent, mat, pos, scale):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=1, location=g2b(*pos))
    o = bpy.context.object
    o.data.materials.append(mat)
    o.parent = parent
    o.scale = (scale[0], scale[2], scale[1])
    o.rotation_euler.z = r.uniform(0, tau)
    return o


materials = {
    k: make_matte_material(k, v, double_sided=True)
    for k, v in {
        "silt": "9a886d",
        "riverstone": "938975",
        "pebble": "beb699",
        "gravel": "65766f",
        "reed": "71864e",
        "sedge": "7c944e",
        "leaf": "98a858",
        "straw": "aeab6c",
        "catkin": "856442",
        "flower": "e7ad47",
        "petal": "c4814b",
        "pondweed": "536f54",
        "shell": "bdac88",
        "bark": "746850",
        "leafshadow": "526d47",
        "canopy": "78915c",
    }.items()
}
trap = group("Gravel")
for i in range(125):
    sz = r.uniform(0.031, 0.087)
    sphere(
        trap,
        r.choice([materials[k] for k in ("silt", "riverstone", "pebble", "gravel")]),
        (r.uniform(-0.65, 0.65), r.uniform(0.06, 0.13), r.uniform(-0.50, 0.50)),
        (sz, 0.63 * sz, sz * r.uniform(0.72, 1.13)),
    )
roots = group("Roots")
b = FoliageBatch()
for j in range(17):
    x, z = r.uniform(-0.61, 0.61), r.uniform(-0.50, 0.5)
    height = r.uniform(0.49, 0.99)
    for i in range(5):
        a = r.uniform(0, tau)
        d = r.uniform(0.14, 0.31)
        base = Vector((x, 0.08, z))
        mid = base + Vector((d * 0.36 * cos(a), height * r.uniform(0.5, 0.70), d * 0.36 * sin(a)))
        tip = base + Vector((d * cos(a), height * r.uniform(0.68, 0.92), d * sin(a)))
        side = Vector((-sin(a) * 0.025, 0, cos(a) * 0.025))
        b.face(
            r.choice([materials["sedge"], materials["leaf"], materials["reed"]]),
            [base, mid - side, tip, mid + side],
        )
    if j % 3 == 0:
        a = Vector((x, 0.10, z))
        e = Vector((x + 0.052, height + 0.12, z + 0.035))
        b.twig(materials["reed"], a, e, 0.009, 0.005, 5)
        b.twig(materials["catkin"], e - (e - a) * 0.17, e, 0.019, 0.015, 8)
    elif j % 5 == 0:
        e = Vector((x + 0.035, height, z))
        b.twig(materials["sedge"], Vector((x, 0.10, z)), e, 0.009, 0.005, 5)
        for k in range(5):
            a = k * tau / 5
            b.leaf(materials["flower"], e, (0.075 * cos(a), 0.055, 0.075 * sin(a)), 0.021)
b.commit(scene, roots, "Reed_")
clear = group("Clear")
b = FoliageBatch()
for j in range(18):
    x, z = r.uniform(-0.60, 0.60), r.uniform(-0.50, 0.50)
    a = Vector((x, 0.03, z))
    end = a + Vector((r.uniform(-0.06, 0.06), r.uniform(0.18, 0.32), r.uniform(-0.05, 0.05)))
    b.twig(materials["pondweed"], a, end, 0.009, 0.004, 4)
    for n in range(5):
        s = a.lerp(end, n * 0.18 + 0.1)
        for k in range(5):
            d = k * tau / 5 + n * 0.3
            b.leaf(materials["reed"], s, (0.065 * cos(d), 0.028, 0.065 * sin(d)), 0.008)
    if j % 2 == 0:
        for k in range(3):
            sphere(clear, materials["shell"], (x + 0.045 * k, 0.064, z - 0.03 * k), (0.034, 0.023, 0.057))
b.commit(scene, clear, "WaterHerb_")
# Merge multi-object stones/shells per material.
for parent in [trap, clear]:
    for mat in materials.values():
        subset = [
            o
            for o in parent.children
            if o.type == "MESH" and o.data.materials and o.data.materials[0] == mat
        ]
        if len(subset) < 2:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in subset:
            o.select_set(True)
        bpy.context.view_layer.objects.active = subset[0]
        bpy.ops.object.join()
        subset[0].name = mat.name
bpy.ops.export_scene.gltf(
    filepath=str(OUT / "filter_planting.glb"),
    export_format="GLB",
    export_animations=False,
    export_cameras=False,
    export_lights=False,
)

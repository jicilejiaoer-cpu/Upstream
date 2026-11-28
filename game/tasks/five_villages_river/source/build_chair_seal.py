"""Carve a river-shaped communal stamp with a five-hand lifting ring and make its ink print."""

from pathlib import Path
from math import sin, cos, pi
import bpy, sys
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[4]
OUT = Path(__file__).resolve().parents[1] / "assets"
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/qingshan/common"))
import botany

bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(n, c):
    return botany.make_matte_material(n, c)


heart = mat("CamphorHeart", "825638")
aged = mat("OxidisedEndgrain", "67432e")
rim = mat("RubbedHull", "a77d4d")
ink = mat("Cinnabar", "9e382a")


def block(n, at, dims, material, edge):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at)
    o = bpy.context.object
    o.name = n
    o.dimensions = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    b = o.modifiers.new("RoundedCarving", "BEVEL")
    b.width = edge
    b.segments = 3
    bpy.ops.object.modifier_apply(modifier=b.name)
    o.modifiers.new("WorkedFaces", "WEIGHTED_NORMAL")
    o.data.materials.append(material)


def bar(n, a, b, r, material):
    va, vb = Vector(a), Vector(b)
    dr = vb - va
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=12, radius=r, depth=dr.length, location=(va + vb) * 0.5
    )
    o = bpy.context.object
    o.name = n
    o.rotation_euler = dr.to_track_quat("Z", "Y").to_euler()
    o.data.materials.append(material)
    for p in o.data.polygons:
        p.use_smooth = True


block("InkFoot", (0, 0, 0.01), (0.46, 0.38, 0.02), ink, 0.004)
block("CarvedBlock", (0, 0, 0.071), (0.49, 0.405, 0.133), heart, 0.022)
block("Lip", (0, 0, 0.142), (0.464, 0.381, 0.023), rim, 0.009)
block("Crown", (0, 0, 0.166), (0.383, 0.305, 0.033), aged, 0.014)
for i in range(5):
    theta = i * 2 * pi / 5
    bar(
        "WheelFoot",
        (0.126 * cos(theta), 0.112 * sin(theta), 0.17),
        (0.282 * cos(theta), 0.20 * sin(theta), 0.211),
        0.026,
        heart,
    )
for i in range(44):
    a = i * 2 * pi / 44
    b = (i + 1) * 2 * pi / 44
    bar(
        "FiveHandsRing",
        (0.291 * cos(a), 0.202 * sin(a), 0.217),
        (0.291 * cos(b), 0.202 * sin(b), 0.217),
        0.032,
        rim,
    )
for i in range(16):
    x = -0.212 + 0.027 * i
    bar(
        "GrowthRing",
        (x, -0.204, 0.049),
        (x + 0.012 * sin(i), -0.205, 0.122),
        0.0015,
        aged,
    )
bpy.ops.export_scene.gltf(
    filepath=str(OUT / "council_seal.glb"),
    export_format="GLB",
    export_apply=True,
    export_animations=False,
    export_lights=False,
    export_cameras=False,
)

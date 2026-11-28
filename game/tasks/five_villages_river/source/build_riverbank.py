"""Spring shoreline and the old camphor reused along the six-landmark glide."""

from math import sin, cos, pi
import bpy, sys, random
from pathlib import Path
from mathutils import Vector, Matrix

ROOT = Path(__file__).resolve().parents[4]
OUT = Path(__file__).resolve().parents[1] / "assets"
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/qingshan/common"))
import botany


def save(name):
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / (name + ".glb")),
        export_format="GLB",
        export_image_format="WEBP",
        export_image_quality=75,
        export_lights=False,
        export_cameras=False,
        export_animations=False,
    )


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(
    filepath=str(ROOT / "game/tasks/fund_charter/assets/models/camphor_table.glb")
)
parts = [
    o
    for o in bpy.context.scene.objects
    if o.type == "MESH" and o.name.startswith(("Camphor", "Canopy"))
]
foot = next(o for o in parts if "Trunk" in o.name)
points = [foot.matrix_world @ Vector(p) for p in foot.bound_box]
at = Vector(
    [(max(p[i] for p in points) + min(p[i] for p in points)) * 0.5 for i in range(2)]
    + [min(p.z for p in points)]
)
for o in parts:
    m = o.matrix_world.copy()
    o.parent = None
    o.matrix_world = Matrix.Translation(-at) @ m
for o in list(bpy.context.scene.objects):
    if o not in parts:
        bpy.data.objects.remove(o, do_unlink=True)
save("old_camphor")
bpy.ops.wm.read_factory_settings(use_empty=True)
earth = botany.make_matte_material("WetBankSand", "777b67")
rock = botany.make_matte_material("LakeGravel", "839084")
grass = botany.make_matte_material("Sedge", "788355", double_sided=True)
willow = botany.make_matte_material("MarshGreen", "606f44", double_sided=True)
twig = botany.make_matte_material("ReedStem", "a39763")
batch = botany.FoliageBatch()
rng = random.Random(835)


def height(x, z):
    return (
        0.39
        - 0.019 * x * x
        - 0.048 * z * z
        + 0.069 * sin(x * 1.32 + z * 0.65)
        + 0.066 * cos(z * 2.13 - x * 0.63)
    )


xs = [i * 0.36 for i in range(-21, 22)]
zs = [i * 0.36 for i in range(-16, 17)]
botany.add_heightfield(
    bpy.context.scene, None, "SeasonalShoreShelf", xs, zs, height, earth
)
for _ in range(470):
    x, z = rng.uniform(-6.8, 6.8), rng.uniform(-5, 5)
    h = height(x, z)
    if h < -0.07:
        continue
    if h < 0.23 and rng.random() < 0.70:
        r = rng.uniform(0.035, 0.21)
        ring = [
            (x + cos(i * pi / 3) * r, h - 0.017, z + sin(i * pi / 3) * r * 0.67)
            for i in range(6)
        ]
        tip = (x + 0.021, h + r * 0.49, z + 0.023)
        for i in range(6):
            batch.face(rock, [ring[i], tip, ring[(i + 1) % 6]])
    else:
        for j in range(11):
            a = rng.uniform(0, 2 * pi)
            rr = rng.uniform(0.093, 0.26)
            end = (x + cos(a) * rr, h + rng.uniform(0.15, 0.47), z + sin(a) * rr)
            base = (x + rng.uniform(-0.023, 0.023), h, z + rng.uniform(-0.023, 0.023))
            left = (base[0] + 0.019 * cos(a), h + 0.086, base[2] - 0.013 * sin(a))
            batch.face(grass if j % 3 else willow, [base, left, end])
        if rng.random() < 0.16:
            batch.twig(
                twig, (x, h, z), (x + 0.013, h + 0.61, z - 0.014), 0.005, 0.0025, 5
            )
batch.commit(bpy.context.scene, None)
save("spring_shore")

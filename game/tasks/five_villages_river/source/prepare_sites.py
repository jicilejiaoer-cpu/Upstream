"""Bake the actual seven village landmarks, the surviving working tools and the north-bank bamboo grove."""

from pathlib import Path
import random, shutil, sys
import bpy
from mathutils import Vector, Matrix

ROOT = Path(__file__).resolve().parents[4]
OUT = Path(__file__).resolve().parents[1] / "assets"
TASK = ROOT / "game/tasks"
LAND = ROOT / "demos/qingshan-landmarks/模型"
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/qingshan/common"))
import botany


def empty():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def save(name):
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / (name + ".glb")),
        export_format="GLB",
        export_image_format="WEBP",
        export_image_quality=78,
        export_lights=False,
        export_cameras=False,
        export_animations=False,
    )


def bake(name, path, width, skip=""):
    empty()
    bpy.ops.import_scene.gltf(filepath=str(path))
    meshes = [
        o
        for o in bpy.context.scene.objects
        if o.type == "MESH" and not (skip and skip in o.name)
    ]
    points = [o.matrix_world @ Vector(v) for o in meshes for v in o.bound_box]
    lo = Vector([min(p[i] for p in points) for i in range(3)])
    hi = Vector([max(p[i] for p in points) for i in range(3)])
    scale = (
        width / max(hi.x - lo.x, hi.y - lo.y)
        if name == "cleaver"
        else width / (hi.x - lo.x)
    )
    root = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    for o in meshes:
        m = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = Matrix.Scale(scale, 4) @ Matrix.Translation(-root) @ m
    for o in list(bpy.context.scene.objects):
        if o not in meshes:
            bpy.data.objects.remove(o, do_unlink=True)
    for image in bpy.data.images:
        if image.size[0] and max(image.size) > 512:
            k = 512 / max(image.size)
            image.scale(
                max(1, round(image.size[0] * k)), max(1, round(image.size[1] * k))
            )
    print("FIVE EXTENTS", name, list(lo), list(hi), scale, flush=True)
    save(name)


for name, path, width in [
    ("hall", LAND / "新文化礼堂/新文化礼堂.glb", 25),
    ("market", TASK / "craft_and_stay/assets/market_after.glb", 13),
    ("academy", TASK / "longwuli_home/assets/qingshan_school.glb", 12),
    ("youth_home", TASK / "longwuli_home/assets/youth_coop.glb", 13),
    ("library", LAND / "融设计图书馆/融设计图书馆.glb", 12),
    ("school", TASK / "nature_school_bell/assets/school_after.glb", 12),
    ("visitor", TASK / "good_neighbor_pact/assets/visitor_center.glb", 12),
    ("dam", TASK / "dual_directors_charter/assets/dam.glb", 47),
    ("cleaver", TASK / "fund_charter/assets/models/clue_billhook_vest.glb", 0.35),
]:
    bake(name, path, width, "FoldedCloth" if name == "cleaver" else "")
for name, path in [
    ("plaque", "good_neighbor_pact/assets/cedar_plaque.glb"),
    ("veto_seal", "viral_weekend/assets/veto_stamp.glb"),
    ("basket", "craft_and_stay/assets/basket.glb"),
    ("first_deed", "fund_charter/assets/textures/pledge_slip_signed.webp"),
    ("cohabit", "longwuli_home/assets/covenant.webp"),
]:
    shutil.copyfile(TASK / path, OUT / (name + Path(path).suffix))
empty()
scene = bpy.context.scene
stems = botany.make_matte_material("MosoCulm", "73875b")
node = botany.make_matte_material("BambooRing", "b0af7c")
leaves = [
    botany.make_matte_material("Leaf" + str(i), c, double_sided=True)
    for i, c in enumerate(["638158", "476b54", "859355", "718d65", "547547"])
]
earth = botany.make_matte_material("TeaBank", "808261")
rng = random.Random(2035)
batch = botany.FoliageBatch()
for i in range(32):
    x, z = rng.uniform(-10, 10), rng.uniform(-6, 6)
    if -3 < x < 4 and z > -0.8:
        continue
    batch.add_moso_bamboo(rng, x, 0, z, stems, node, leaves)
batch.commit(scene, None)
botany.add_heightfield(
    scene,
    None,
    "BankAtTheGrove",
    list(range(-11, 12, 2)),
    list(range(-7, 8, 2)),
    lambda x, z: -0.03 + 0.04 * max(0, abs(x) - 5),
    earth,
)
save("moso_grove")

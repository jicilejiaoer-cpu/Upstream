"""Stage the returning villagers, render Afen from her own rig, and repack the two landmark periods."""

from pathlib import Path
import shutil
import sys
import tempfile
import bpy

ROOT = Path(__file__).resolve().parents[4]
TASKS = ROOT / "game/tasks"
OUT = Path(__file__).resolve().parents[1] / "assets"
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/qingshan/common"))
from portrait_badge import render_headshot, print_paper_badge

# Keep the exact hm08 appearance used in the tea house, at school, and at the 2015 tree.
for source, target in [
    ("craft_and_stay/assets/afen.glb", "afen"),
    ("craft_and_stay/assets/zhou.glb", "zhou"),
    ("nature_school_bell/assets/principal.glb", "principal"),
    ("fund_charter/assets/models/wang_kangyun.glb", "wang"),
]:
    shutil.copyfile(TASKS / source, OUT / (target + ".glb"))

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(OUT / "afen.glb"))
rig = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
with tempfile.TemporaryDirectory() as temp:
    raw = Path(temp) / "afen.png"
    render_headshot(rig, raw, head_z=1.51)
    print_paper_badge(raw, OUT / "portraits" / "afen_avatar.webp", grain_seed=202209)

periods = ROOT / "demos/qingshan-landmarks/模型/青山访客中心"
for name, output in [("发展前", "timber_yard"), ("青山访客中心", "visitor_center")]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(periods / (name + ".glb")))
    for n, img in enumerate(bpy.data.images):
        img.name = f"{output}_finish_{n:02d}"
        if max(img.size) > 768:
            factor = 768 / max(img.size)
            img.scale(round(img.size[0] * factor), round(img.size[1] * factor))
            img.pack()
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / (output + ".glb")),
        export_format="GLB",
        export_image_format="WEBP",
        export_image_quality=84,
        export_animations=False,
        export_lights=False,
        export_cameras=False,
    )

"""Bring the returning hm08 cast, Qingshan Academy and the protected Stone-Step inlet into one task pack."""

from pathlib import Path
import sys, shutil, tempfile
import bpy

ROOT = Path(__file__).resolve().parents[4]
TASKS = ROOT / "game/tasks"
TARGET = Path(__file__).resolve().parents[1] / "assets"
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/qingshan/common"))
from portrait_badge import render_headshot, print_paper_badge

for src, name in [
    ("spring_thunder/assets/chen", "chen"),
    ("nature_school_bell/assets/principal", "principal"),
    ("east_hall_beam/assets/zhang", "designer"),
    ("viral_weekend/assets/zhou", "zhou"),
    ("viral_weekend/assets/ajie", "ajie"),
    ("nature_school_bell/assets/guide", "guide"),
    ("nature_school_bell/assets/pupil", "pupil"),
    ("longwuli_home/assets/qingshan_school", "academy"),
    ("viral_weekend/assets/reservoir_dam", "dam"),
]:
    shutil.copyfile(TASKS / (src + ".glb"), TARGET / (name + ".glb"))
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(TARGET / "guide.glb"))
rig = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
with tempfile.TemporaryDirectory() as t:
    png = Path(t) / "guide.png"
    render_headshot(rig, png, head_z=1.525)
    print_paper_badge(
        png, TARGET / "portraits/firefly_guide_avatar.webp", grain_seed=202507
    )
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(
    filepath=str(TASKS / "viral_weekend/assets/stone_step_inlet.glb")
)
# Keep the actual ridgelines, bamboo, sampling ground, bank steps, meadow and rocks from task 10.
for o in list(bpy.context.scene.objects):
    if o.name.startswith("CampPressure"):
        bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.export_scene.gltf(
    filepath=str(TARGET / "stone_steps.glb"),
    export_format="GLB",
    export_lights=False,
    export_cameras=False,
    export_animations=False,
)

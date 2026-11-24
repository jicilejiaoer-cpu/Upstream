"""Render Wang's map badge from his actual game rig, then print it on a paper disc.
blender -b -P portrait.py -- /tmp/wang.png
python portrait.py /tmp/wang.png  # requires Pillow
"""

import math
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[3]
TASK = ROOT / "game/tasks/fund_charter/assets"


def render(path):
    import bpy
    from mathutils import Vector

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(TASK / "models/wang_kangyun.glb"))
    rig = next(obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE")
    if rig.animation_data:
        rig.animation_data.action = None
        for track in rig.animation_data.nla_tracks:
            track.mute = True
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()

    def aim(obj, at):
        obj.rotation_euler = (
            (Vector(at) - obj.location).to_track_quat("-Z", "Y").to_euler()
        )

    scene = bpy.context.scene
    bpy.ops.object.camera_add(location=(0.43, -2.5, 1.65))
    camera = bpy.context.object
    aim(camera, (0, 0, 1.47))
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = 0.58
    scene.camera = camera
    for position, energy, size in [
        ((-1.2, -1.7, 2.8), 90, 1.5),
        ((1.6, -1.0, 2.1), 45, 2),
    ]:
        bpy.ops.object.light_add(type="AREA", location=position)
        lamp = bpy.context.object
        lamp.data.energy = energy
        lamp.data.shape = "DISK"
        lamp.data.size = size
        aim(lamp, (0, 0, 1.48))
    scene.world = bpy.data.worlds.new("Clouded daylight")
    scene.world.color = (0.34, 0.34, 0.34)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 12
    scene.cycles.use_denoising = True
    scene.render.film_transparent = True
    scene.render.resolution_x = scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def print_badge(path):
    import random
    from PIL import Image, ImageDraw, ImageFilter, ImageOps, ImageChops

    im = Image.open(path).convert("RGBA")
    lum = ImageOps.grayscale(im).filter(ImageFilter.MedianFilter(3))
    # Broken contour strokes follow the facial planes, collar and hairline.
    edges = lum.filter(ImageFilter.FIND_EDGES).point(lambda x: max(0, x - 8) * 3)
    shade = ImageOps.posterize(lum, 5)
    ink = ImageOps.colorize(shade, "#4a4840", "#e2d5af", mid="#b8a98b")
    ink = Image.composite(Image.new("RGB", im.size, "#504e44"), ink, edges)
    wash = Image.blend(ink, im.convert("RGB"), 0.24)
    outline = ImageChops.subtract(
        im.getchannel("A").filter(ImageFilter.MaxFilter(5)), im.getchannel("A")
    )
    badge = Image.new("RGB", im.size, "#e4d9b9")
    badge.paste("#4b493c", (0, 0, *im.size), outline)
    badge.paste(wash, mask=im.getchannel("A"))
    d = ImageDraw.Draw(badge)
    d.ellipse((4, 4, 507, 507), outline="#474b3e", width=6)
    d.ellipse((12, 12, 499, 499), outline="#999078", width=2)
    rng = random.Random(2015)
    grain = Image.frombytes(
        "L",
        im.size,
        bytes(rng.randrange(116, 140) for _ in range(im.width * im.height)),
    )
    badge = ImageChops.add(badge, grain.convert("RGB"), offset=-128)
    mask = Image.new("L", im.size)
    ImageDraw.Draw(mask).ellipse((3, 3, 508, 508), fill=255)
    badge.putalpha(mask)
    badge.resize((320, 320), Image.Resampling.LANCZOS).save(
        TASK / "portraits/wang_kangyun_avatar.webp", quality=92, method=6
    )


if "--" in sys.argv:
    render(Path(sys.argv[sys.argv.index("--") + 1]))
else:
    print_badge(Path(sys.argv[1]))

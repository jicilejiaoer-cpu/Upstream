"""Shared Qingshan 2D paper-ink avatar disc generator (zero Pillow dependency).

Renders a neutral front-three-quarter orthographic headshot from any rigged
MakeHuman hm08 NPC in Blender Cycles, then converts it into the standardized
320x320 aged-paper double-ring circular avatar (.webp) used by TaskLink map_pins.
"""

from pathlib import Path
import subprocess


def hex_rgb(code: str) -> tuple[float, float, float]:
    h = code.lstrip("#")
    return tuple(int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4))


def render_headshot(
    rig,
    raw_png: Path,
    head_z: float = 1.49,
    ortho_scale: float = 0.56,
    samples: int = 12,
) -> None:
    """Render a transparent 512x512 headshot matching fund_charter/portrait.py."""
    import bpy
    from mathutils import Vector

    if rig.animation_data:
        rig.animation_data.action = None
        for track in rig.animation_data.nla_tracks:
            track.mute = True
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()

    def aim(obj, at):
        obj.rotation_euler = (Vector(at) - obj.location).to_track_quat("-Z", "Y").to_euler()

    scene = bpy.context.scene
    bpy.ops.object.camera_add(location=(0.43, -2.5, head_z + 0.18))
    camera = bpy.context.object
    aim(camera, (0.0, 0.0, head_z))
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = ortho_scale
    scene.camera = camera

    lights = []
    for position, energy, size in [
        ((-1.2, -1.7, head_z + 1.3), 90, 1.5),
        ((1.6, -1.0, head_z + 0.6), 45, 2.0),
    ]:
        bpy.ops.object.light_add(type="AREA", location=position)
        lamp = bpy.context.object
        lamp.data.energy = energy
        lamp.data.shape = "DISK"
        lamp.data.size = size
        aim(lamp, (0.0, 0.0, head_z + 0.01))
        lights.append(lamp)

    scene.world = bpy.data.worlds.new("QingshanPortraitLight")
    scene.world.color = (0.34, 0.34, 0.34)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.render.film_transparent = True
    scene.render.resolution_x = scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.color_mode = "RGBA"
    raw_png.parent.mkdir(parents=True, exist_ok=True)
    scene.render.filepath = str(raw_png)
    bpy.ops.render.render(write_still=True)

    for obj in [camera, *lights]:
        bpy.data.objects.remove(obj, do_unlink=True)


def print_paper_badge(raw_png: Path, out_webp: Path, grain_seed: int = 2015) -> None:
    """Apply the Qingshan ink-wash contour & double-ring paper disc filter (320x320 webp)."""
    import bpy
    import numpy as np

    img = bpy.data.images.load(str(raw_png))
    w, h = img.size
    rgba = np.array(list(img.pixels), dtype=np.float32).reshape(h, w, 4)[::-1]
    bpy.data.images.remove(img)

    rgb = np.clip(rgba[:, :, :3], 0.0, 1.0)
    alpha = np.clip(rgba[:, :, 3], 0.0, 1.0)
    lum = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]

    pad = np.pad(lum, 1, mode="edge")
    med = np.median(
        np.stack([pad[dy : dy + h, dx : dx + w] for dy in range(3) for dx in range(3)], axis=-1),
        axis=-1,
    )

    pad_m = np.pad(med, 1, mode="edge")
    neighbors = (
        pad_m[:-2, :-2] + pad_m[:-2, 1:-1] + pad_m[:-2, 2:]
        + pad_m[1:-1, :-2] + pad_m[1:-1, 2:]
        + pad_m[2:, :-2] + pad_m[2:, 1:-1] + pad_m[2:, 2:]
    )
    edge = np.clip((np.abs(8.0 * med - neighbors) - 8.0 / 255.0) * 2.6, 0.0, 1.0)

    shade = np.floor(med * 31.0 + 0.5) / 31.0
    c_dark = np.array(hex_rgb("#4a4840"), dtype=np.float32)
    c_mid = np.array(hex_rgb("#b8a98b"), dtype=np.float32)
    c_hi = np.array(hex_rgb("#e2d5af"), dtype=np.float32)
    ink = np.where(
        shade[:, :, None] <= 0.5,
        c_dark * (1.0 - shade[:, :, None] * 2.0) + c_mid * (shade[:, :, None] * 2.0),
        c_mid * (1.0 - (shade[:, :, None] - 0.5) * 2.0) + c_hi * ((shade[:, :, None] - 0.5) * 2.0),
    )
    edge_col = np.array(hex_rgb("#504e44"), dtype=np.float32)
    ink = ink * (1.0 - edge[:, :, None]) + edge_col * edge[:, :, None]
    wash = ink * 0.76 + rgb * 0.24

    pad_a = np.pad(alpha, 2, mode="constant", constant_values=0.0)
    dilated = np.max(
        np.stack([pad_a[dy : dy + h, dx : dx + w] for dy in range(5) for dx in range(5)], axis=-1),
        axis=-1,
    )
    outline = np.clip(dilated - alpha, 0.0, 1.0)

    paper_bg = np.array(hex_rgb("#e4d9b9"), dtype=np.float32)
    outline_col = np.array(hex_rgb("#4b493c"), dtype=np.float32)
    badge = np.broadcast_to(paper_bg, (h, w, 3)).copy()
    badge = badge * (1.0 - outline[:, :, None]) + outline_col * outline[:, :, None]
    badge = badge * (1.0 - alpha[:, :, None]) + wash * alpha[:, :, None]

    rng = np.random.default_rng(grain_seed)
    grain = rng.uniform(-12.0 / 255.0, 12.0 / 255.0, size=(h, w, 1)).astype(np.float32)
    badge = np.clip(badge + grain, 0.0, 1.0)

    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    cx = (w - 1) * 0.5
    cy = (h - 1) * 0.5
    r = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
    badge[(r >= 246.0) & (r <= 253.0)] = np.array(hex_rgb("#474b3e"), dtype=np.float32)
    badge[(r >= 240.0) & (r <= 242.5)] = np.array(hex_rgb("#999078"), dtype=np.float32)
    disc_alpha = np.clip((253.2 - r) * 1.4, 0.0, 1.0)

    out_rgba = np.concatenate([badge, disc_alpha[:, :, None]], axis=-1)
    out_img = bpy.data.images.new("qingshan_badge_tmp", width=w, height=h, alpha=True)
    out_img.pixels.foreach_set(out_rgba[::-1].reshape(-1))
    out_img.scale(320, 320)
    tmp_png = raw_png.with_name(raw_png.stem + "_320.png")
    out_img.filepath_raw = str(tmp_png)
    out_img.file_format = "PNG"
    out_img.save()
    bpy.data.images.remove(out_img)

    out_webp.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["cwebp", "-quiet", "-q", "92", str(tmp_png), "-o", str(out_webp)], check=True)

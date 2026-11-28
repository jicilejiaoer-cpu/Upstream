"""Web-size exports of the existing youth cooperative and the rebuilt school with three radial timber shelters."""

from pathlib import Path
import bpy

ROOT = Path(__file__).resolve().parents[4]
OUT = Path(__file__).resolve().parents[1] / "assets"
for zh, out in [("龙坞里青年社", "youth_coop"), ("青山学堂", "qingshan_school")]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    src = ROOT / "demos/qingshan-landmarks/模型" / zh / (zh + ".glb")
    bpy.ops.import_scene.gltf(filepath=str(src))
    for i, img in enumerate(bpy.data.images):
        img.name = f"{out}_finish_{i:02d}"
        if max(img.size) > 768:
            scale = 768 / max(img.size)
            img.scale(int(img.size[0] * scale), int(img.size[1] * scale))
            img.pack()
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / (out + ".glb")),
        export_format="GLB",
        export_image_format="WEBP",
        export_image_quality=84,
        export_lights=False,
        export_cameras=False,
        export_animations=False,
    )

"""Repack the Ta Bian sheds and bamboo-roof courtyard; retain original canopy weaving textures."""

from pathlib import Path
import bpy

ROOT = Path(__file__).resolve().parents[4]
SRC = ROOT / "demos/qingshan-landmarks/模型/塔边市场"
OUT = Path(__file__).resolve().parents[1] / "assets"
for src, dest in [("发展前.glb", "market_before"), ("塔边市场.glb", "market_after")]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SRC / src))
    if dest == "market_before":
        for o in bpy.context.scene.objects:
            if o.type != "MESH":
                continue
            for slot in o.material_slots:
                mat = slot.material
                if not mat or not any(
                    n.type == "TEX_IMAGE" for n in mat.node_tree.nodes
                ):
                    continue
                name = "Old_" + mat.name.split(".")[0].lower()
                new = bpy.data.materials.get(name) or bpy.data.materials.new(name)
                new.node_tree.nodes["Principled BSDF"].inputs[
                    "Roughness"
                ].default_value = 0.90
                slot.material = new
    else:
        for img in bpy.data.images:
            img.name = "weathered_eaves" if "竹梢" in img.name else "woven_soffit"
            if max(img.size) > 768:
                scale = 768 / max(img.size)
                img.scale(int(img.size[0] * scale), int(img.size[1] * scale))
                img.pack()
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / (dest + ".glb")),
        export_format="GLB",
        export_animations=False,
        export_image_format="WEBP",
        export_image_quality=86,
        export_cameras=False,
        export_lights=False,
    )

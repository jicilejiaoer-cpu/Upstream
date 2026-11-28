"""Repack both archived seasons of the school and wetland without embedded material copies."""

from pathlib import Path
import bpy

ROOT = Path(__file__).resolve().parents[4]
ASSETS = Path(__file__).resolve().parents[1] / "assets"
BASE = ROOT / "demos/qingshan-landmarks/模型"
TINTS = {
    "water": "70a5a4",
    "lawn": "8fa16f",
    "moss": "858b61",
    "rice": "90a355",
    "earth": "b49565",
    "tile": "666f70",
    "roof": "697478",
    "wood": "806449",
    "stone": "979387",
    "frame": "584c40",
    "glass": "819997",
    "darkglass": "586c6b",
    "soil": "9a805b",
    "pave": "a49e8c",
    "nature": "a59479",
    "brick": "98745e",
    "metal": "65706e",
    "concrete": "b0aa98",
    "lime": "c8b89a",
    "darkwood": "64563f",
    "pigment": "aa9a7b",
}


def rgb(s):
    return [pow(int(s[i : i + 2], 16) / 255, 2.2) for i in (0, 2, 4)] + [1.0]


for folder, src, out in [
    ("青山自然学校", "发展前", "school_before"),
    ("青山自然学校", "青山自然学校", "school_after"),
    ("田间小微湿地", "发展前", "field_before"),
    ("田间小微湿地", "田间小微湿地", "field_after"),
]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(BASE / folder / (src + ".glb")))
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        for slot in obj.material_slots:
            source = slot.material
            if not source:
                continue
            if not any(n.type == "TEX_IMAGE" for n in source.node_tree.nodes):
                continue
            key = source.name.split(".")[0].lower()
            name = "Landmark_" + key
            new = bpy.data.materials.get(name)
            if new is None:
                new = bpy.data.materials.new(name)
                bsdf = new.node_tree.nodes.get("Principled BSDF")
                bsdf.inputs["Base Color"].default_value = rgb(TINTS.get(key, "ac9f83"))
                bsdf.inputs["Roughness"].default_value = 0.91
            slot.material = new
    bpy.ops.export_scene.gltf(
        filepath=str(ASSETS / (out + ".glb")),
        export_format="GLB",
        export_animations=False,
        export_cameras=False,
        export_lights=False,
    )

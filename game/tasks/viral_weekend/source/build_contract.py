"""Build the contract pages and repack the original village veto seal for WebGL.

Pass the output of draw_contract.py after Blender's -- separator.
"""

from pathlib import Path
from math import pi, sin
import sys
import bpy

TASK = Path(__file__).resolve().parents[1]
OUT = TASK / "assets"
ART = Path(sys.argv[sys.argv.index("--") + 1])
OUT.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, rgb, roughness, metallic=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*rgb, 1.0)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    return mat


def print_stock(name, filename):
    mat = material(name, (0.9, 0.8, 0.66), 0.96)
    ink = mat.node_tree.nodes.new("ShaderNodeTexImage")
    ink.image = bpy.data.images.load(str(ART / filename))
    ink.image.pack()
    shader = mat.node_tree.nodes.get("Principled BSDF")
    mat.node_tree.links.new(ink.outputs["Color"], shader.inputs["Base Color"])
    return mat


def page(name, width, depth, height, mat, dx=0, angle=0):
    cols, rows = 14, 19
    verts, faces, uvs = [], [], []
    for j in range(rows + 1):
        for i in range(cols + 1):
            u, v = i / cols, j / rows
            # Slight curl at the far right corner and an old transverse fold at the foot.
            lift = (
                0.009 * u**6 * v**6
                + 0.0024 * u**2 * (1 - v) ** 5
                + 0.0013 * sin(v * pi)
            )
            verts.append(((u - 0.5) * width, (v - 0.5) * depth, height + lift))
            uvs.append((u, v))
    for y in range(rows):
        for x in range(cols):
            a = y * (cols + 1) + x
            faces.append((a, a + 1, a + cols + 2, a + cols + 1))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    uv = mesh.uv_layers.new()
    for face in mesh.polygons:
        for loop in face.loop_indices:
            uv.data[loop].uv = uvs[mesh.loops[loop].vertex_index]
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    obj.rotation_euler.z = angle
    obj.location.x = dx
    return obj


paper = material("Uncut rag paper", (0.73, 0.66, 0.48), 0.97)
board = material("Brown document wallet", (0.235, 0.145, 0.075), 0.88)
base = page("Buff backing", 0.621, 0.783, 0.001, board)
base.modifiers.new("Card stock", "SOLIDIFY").thickness = 0.004
for i in range(5):
    page(
        "File leaf %02d" % i,
        0.60,
        0.77,
        0.002 + i * 0.0008,
        paper,
        0.001 * (i % 2),
        0.0025 * (2 - i),
    )
page("Proposal", 0.60, 0.77, 0.007, print_stock("Proposal face", "proposal.webp"))
page("VetoImprint", 0.60, 0.77, 0.0083, print_stock("Stamped face", "vetoed.webp"))
bpy.ops.export_scene.gltf(
    filepath=str(OUT / "camp_contract.glb"),
    export_format="GLB",
    export_image_format="WEBP",
    export_image_quality=94,
    export_animations=False,
)

# This is the same carved pearwood seal the villagers received at the camphor tree.
bpy.ops.wm.read_factory_settings(use_empty=True)
original = TASK.parent / "fund_charter/assets/models/charter_seal.glb"
bpy.ops.import_scene.gltf(filepath=str(original))
bpy.ops.export_scene.gltf(
    filepath=str(OUT / "veto_stamp.glb"),
    export_format="GLB",
    export_image_format="WEBP",
    export_image_quality=90,
    export_animations=False,
)

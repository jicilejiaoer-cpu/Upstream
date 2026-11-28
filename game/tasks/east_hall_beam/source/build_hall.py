"""Derive two lightweight playable shells from the 11-bay Dongwu hall models.

The restored landmark uses the same Rong_Library_LOD1 as 图书馆3D/游戏资产
(the matching copy in demos/qingshan-landmarks/制作/底模 is the repository source).
Both versions keep the common world origin. A central opening through the doors
and vestibule leaves room for the third-person character and camera.
"""

from pathlib import Path
import sys
import bmesh
import bpy
from mathutils import Vector

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[4]
SOURCE = ROOT / "demos/qingshan-landmarks/模型/融设计图书馆"
ASSETS = Path(__file__).resolve().parents[1] / "assets"
# Names used by the generative landmark importer and the archived LOD1.
FINISHES = {
    "stone": "8c8c80",
    "soil": "716545",
    "earth": "9e8966",
    "darkwood": "4d4035",
    "wood": "7c6850",
    "roof": "626b68",
    "pebble": "847f6e",
    "lime": "c0b498",
    "brick": "96735c",
    "concrete": "a7a093",
    "glass": "779299",
    "metal": "45494a",
    "old_timber": "674f3c",
    "pine": "bb986d",
    "plaster": "ccbda4",
    "roof_tiles": "5a625f",
    "washed_stone": "918776",
    "terrazzo": "b2b1a4",
    "roof_bamboo": "b49e80",
    "oak_top": "b6996c",
    "darkglass": "667577",
    "pave": "988f7b",
    "clay": "ad8166",
}


def linear(h):
    return tuple(pow(int(h[k : k + 2], 16) / 255, 2.2) for k in (0, 2, 4)) + (1,)


def open_portal(obj):
    """Cut an open door through the facade, keeping its sills, jambs and pediment."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    # Input is in Blender world coordinates (Y north; Godot's south porch is -Y).
    for axis, plane in [(0, -1.27), (0, 1.27), (1, -18.15), (2, 0.43), (2, 3.22)]:
        co = Vector((0, 0, 0))
        no = Vector((0, 0, 0))
        co[axis] = plane
        no[axis] = 1.0
        bmesh.ops.bisect_plane(
            bm,
            geom=list(bm.verts) + list(bm.edges) + list(bm.faces),
            plane_co=co,
            plane_no=no,
            dist=0.00001,
        )
    remove = []
    for face in bm.faces:
        x, y, z = face.calc_center_median()
        if abs(x) < 1.27 and y < -18.15 and 0.43 < z < 3.22:
            remove.append(face)
    bmesh.ops.delete(bm, geom=remove, context="FACES")
    bm.to_mesh(obj.data)
    bm.free()


def bake(filename, dest):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE / filename))
    if dest == "library.glb":
        # The exterior landmark intentionally keeps just the front rooms. Restore
        # the archive's full reading tables and sample racks for a walk inside.
        source_lod = ROOT / "demos/qingshan-landmarks/制作/底模/Rong_Library_LOD1.glb"
        bpy.ops.import_scene.gltf(filepath=str(source_lod))
        for obj in list(bpy.context.selected_objects):
            if not obj.name.startswith(("Rong_Furniture_Z1", "Rong_Furniture_Z2",
                                        "Rong_Display_Z2", "Rong_Display_Z3")):
                bpy.data.objects.remove(obj, do_unlink=True)
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH":
            continue
        obj.data = obj.data.copy()
        world = obj.matrix_world.copy()
        obj.parent = None
        obj.matrix_world.identity()
        obj.data.transform(world)
        obj.matrix_world = world.Identity(4)
        if any(t in obj.name for t in ("EntranceAndBalcony", "EarthenHall", "Envelope_Z0", "门厅")):
            open_portal(obj)
        # Clear the first reading cluster for the local three-material shelf.
        if "Furniture_Z0" in obj.name:
            bpy.data.objects.remove(obj, do_unlink=True)
            continue
        for slot in obj.material_slots:
            src = slot.material
            if src is None:
                continue
            key = src.name.split(".")[0].lower()
            if key not in FINISHES and not any(n.type == "TEX_IMAGE" for n in src.node_tree.nodes):
                continue
            name = "Finish_" + key
            finish = bpy.data.materials.get(name)
            if not finish:
                finish = bpy.data.materials.new(name)
                bsdf = finish.node_tree.nodes.get("Principled BSDF")
                color = linear(FINISHES.get(key, "ab9e87"))
                bsdf.inputs["Base Color"].default_value = color
                bsdf.inputs["Roughness"].default_value = 0.86
            slot.material = finish
    bpy.ops.export_scene.gltf(
        filepath=str(ASSETS / dest),
        export_format="GLB",
        export_animations=False,
        export_cameras=False,
        export_lights=False,
    )


for name, out in [("发展前.glb", "old_hall.glb"), ("融设计图书馆.glb", "library.glb")]:
    bake(name, out)

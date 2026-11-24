"""Bake indirect window light and the shadows of the desk props into the wooden planks."""
import bpy
from pathlib import Path

project = Path(__file__).resolve().parents[3]
scene = bpy.context.scene
for obj in scene.objects:
    if obj.type in {"MESH", "CURVE"} and not obj.name.startswith(("ElmPlank", "UnderPlanks")):
        # Keep prop silhouettes in the light transport, hidden in the downward view.
        obj.visible_camera = False
camera = scene.camera
camera.animation_data_clear()
camera.data.animation_data_clear()
camera.location = (0, 0, 15)
camera.rotation_euler = (0, 0, 0)
camera.data.ortho_scale = 20
scene.render.resolution_x = 2400
scene.render.resolution_y = 1560
scene.render.resolution_percentage = 100
scene.cycles.samples = 20
scene.render.image_settings.file_format = "WEBP"
scene.render.image_settings.quality = 88
scene.render.filepath = str(project / "game/assets/field_desk/wood_light.webp")
bpy.ops.render.render(write_still=True)

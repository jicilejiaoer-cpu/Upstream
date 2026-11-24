"""Run with Blender 5.2 on the adjacent, packed fieldworker.blend."""

from pathlib import Path
import sys
import bpy

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE))
from gait import bake_stride

rig = next(obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE")
animation = rig.animation_data
animation.nla_tracks["idle_walker"].name = "idle"
for name in ("walk", "jog"):
    action = bpy.data.actions.new(name)
    animation.action = action
    bake_stride(rig, jogging=name == "jog")
    animation.action = None
    track = animation.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, action)
    track.mute = True
bpy.context.scene.render.fps = 24
bpy.ops.export_scene.gltf(
    filepath=str(HERE.parents[2] / "game/characters/fieldworker/fieldworker.glb"),
    export_format="GLB",
    export_animation_mode="NLA_TRACKS",
    export_force_sampling=True,
    export_frame_step=1,
    export_skins=True,
    export_yup=True,
)

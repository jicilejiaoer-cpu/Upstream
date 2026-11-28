"""Add the creek surveyor's kneel and a returning vlogger's gimbal grip to their hm08 rigs."""

from pathlib import Path
from math import sin, pi
import bpy
from mathutils import Quaternion, Vector


def add_field_pose(path, clip):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    rig = next(obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE")
    data = rig.animation_data_create()
    for track in data.nla_tracks:
        if track.name == clip:
            data.nla_tracks.remove(track)
        else:
            track.mute = True
    action = bpy.data.actions.new(clip)
    data.action = action
    rest = {b.name: (b.tail_local - b.head_local).normalized() for b in rig.data.bones}
    quats = {b.name: b.matrix_local.to_quaternion() for b in rig.data.bones}
    inverse = rig.data.bones["Hips"].matrix_local.to_3x3().inverted()

    def aim(name, direction, parent):
        current = parent @ rest[name]
        total = current.rotation_difference(Vector(direction).normalized()) @ parent
        rig.pose.bones[name].rotation_quaternion = (
            quats[name].inverted() @ (parent.inverted() @ total) @ quats[name]
        )
        return total

    for step in range(5):
        frame = 1 + step * 18
        a = sin(step * pi / 2)
        identity = Quaternion((1, 0, 0, 0))
        for b in rig.pose.bones:
            b.rotation_mode = "QUATERNION"
            b.rotation_quaternion = identity
        hips = rig.pose.bones["Hips"]
        hips.location = inverse @ Vector(
            (0, 0, -0.47 + 0.004 * a if clip == "inspect_bank" else 0.002 * a)
        )
        hips.keyframe_insert("location", frame=frame, group=hips.name)
        for side, s in [("L", 1), ("R", -1)]:
            if clip == "inspect_bank":
                thigh = aim("Thigh." + side, (s * 0.18, -0.91, -0.42), identity)
                shin = aim("Shin." + side, (s * 0.05, 0.69, -0.72), thigh)
                aim("Foot." + side, (0, -1, -0.09), shin)
                if side == "L":
                    arm = aim("Arm.L", (0.42, -0.48, -0.77), identity)
                    aim("Forearm.L", (0.22, -0.86, -0.45), arm)
                else:
                    arm = aim("Arm.R", (-0.05, -0.40, -0.88), identity)
                    aim("Forearm.R", (0.35, -0.91, 0.15), arm)
            elif side == "R":
                arm = aim("Arm.R", (-0.48, -0.43, -0.71), identity)
                fore = aim("Forearm.R", (0.21, -0.92, 0.23), arm)
                aim("Hand.R", (0.32, -0.48, 0.80), fore)
            else:
                arm = aim("Arm.L", (0.18, -0.06, -0.94), identity)
                aim("Forearm.L", (0.10, -0.22, -0.96), arm)
        if clip == "inspect_bank":
            aim("Head", (0, -0.23, 1), identity)
        for b in rig.pose.bones:
            b.keyframe_insert("rotation_quaternion", frame=frame, group=b.name)
    data.action = None
    track = data.nla_tracks.new()
    track.name = clip
    track.strips.new(clip, 1, action)
    track.mute = True
    bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLB",
        export_animation_mode="NLA_TRACKS",
        export_force_sampling=True,
        export_frame_step=1,
        export_skins=True,
        export_image_format="WEBP",
        export_image_quality=85,
        export_cameras=False,
        export_lights=False,
    )


if __name__ == "__main__":
    root = Path(__file__).resolve().parents[1] / "assets"
    add_field_pose(root / "advisor.glb", "inspect_bank")
    add_field_pose(root / "ajie.glb", "hold_gimbal")

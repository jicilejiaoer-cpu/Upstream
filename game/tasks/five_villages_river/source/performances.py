"""Bake the five-party grip and Kangbo's last sip into the returning hm08 armatures."""

from pathlib import Path
from math import sqrt
import bpy
from mathutils import Quaternion, Vector

OUT = Path(__file__).resolve().parents[1] / "assets"


def bake(name, clip, drinking=False):
    path = OUT / (name + ".glb")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    rig = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
    data = rig.animation_data_create()
    for track in data.nla_tracks:
        track.mute = True
    action = bpy.data.actions.new(clip)
    data.action = action
    bones = rig.data.bones
    axes = {b.name: (b.tail_local - b.head_local).normalized() for b in bones}
    rests = {b.name: b.matrix_local.to_quaternion() for b in bones}
    identity = Quaternion((1, 0, 0, 0))

    def aim(id, direction, parent):
        total = (parent @ axes[id]).rotation_difference(
            Vector(direction).normalized()
        ) @ parent
        rig.pose.bones[id].rotation_quaternion = (
            rests[id].inverted() @ (parent.inverted() @ total) @ rests[id]
        )
        return total

    def reach(tag, sign, wrist, pelvis_offset):
        arm, fore, hand = ["Arm." + tag, "Forearm." + tag, "Hand." + tag]
        shoulder = bones[arm].head_local + Vector((0, 0, pelvis_offset))
        direction = wrist - shoulder
        length_a = (bones[fore].head_local - bones[arm].head_local).length
        length_b = (bones[hand].head_local - bones[fore].head_local).length
        distance = min(length_a + length_b - 0.002, max(0.08, direction.length))
        axis = direction.normalized()
        pole = Vector((sign * 0.93, 0.06, -0.72))
        side = (pole - axis * axis.dot(pole)).normalized()
        projection = (distance**2 + length_a**2 - length_b**2) / (2 * distance)
        elbow = (
            shoulder
            + axis * projection
            + side * sqrt(max(0, length_a**2 - projection**2))
        )
        upper = aim(arm, elbow - shoulder, identity)
        lower = aim(fore, wrist - elbow, upper)
        aim(hand, (-sign * 0.91, -0.27, 0.08 if drinking else -0.27), lower)

    for step in range(9):
        t = step / 8
        f = 1 + step * 8
        for bone in rig.pose.bones:
            bone.rotation_mode = "QUATERNION"
            bone.rotation_quaternion = identity
        h = -0.395 if drinking else -0.019 * t
        hips = rig.pose.bones["Hips"]
        hips.location = bones["Hips"].matrix_local.to_3x3().inverted() @ Vector(
            (0, 0, h)
        )
        hips.keyframe_insert("location", frame=f, group="Hips")
        for tag, s in [("R", -1), ("L", 1)]:
            if drinking:
                thigh = aim("Thigh." + tag, (s * 0.14, -0.96, -0.15), identity)
                shin = aim("Shin." + tag, (s * 0.04, -0.06, -1), thigh)
                aim("Foot." + tag, (0, -0.93, -0.24), shin)
                if s < 0:
                    start = Vector((-0.23, -0.26, 0.88))
                    mouth = Vector((-0.083, -0.149, 1.096))
                    end = Vector((-0.15, -0.225, 1.025))
                    wrist = start.lerp(mouth, min(1, t * 1.63)).lerp(
                        end, max(0, (t - 0.72) / 0.28)
                    )
                else:
                    wrist = Vector((0.245, -0.245, 0.60))
            else:
                wrist = Vector((s * 0.13, -0.455, 1.08 - 0.114 * t))
            reach(tag, s, wrist, h)
            for digit in ("finger2-1", "finger3-1", "finger4-1"):
                b = rig.pose.bones.get(digit + "." + tag)
                if b:
                    b.rotation_quaternion = Quaternion((0, 0, 1), s * 0.23)
        for bone in rig.pose.bones:
            bone.keyframe_insert("rotation_quaternion", frame=f, group=bone.name)
    data.action = None
    tr = data.nla_tracks.new()
    tr.name = clip
    tr.strips.new(clip, 1, action)
    tr.mute = True
    for image in bpy.data.images:
        if image.size[0] and max(image.size) > 512:
            k = 512 / max(image.size)
            image.scale(
                max(1, round(image.size[0] * k)), max(1, round(image.size[1] * k))
            )
    bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLB",
        export_animation_mode="NLA_TRACKS",
        export_skins=True,
        export_force_sampling=True,
        export_image_format="WEBP",
        export_image_quality=82,
        export_lights=False,
        export_cameras=False,
    )


def stage_performances():
    for name in (
        "delegate_wang",
        "delegate_hu",
        "delegate_ci",
        "delegate_qing",
        "wang",
    ):
        bake(name, "share_seal")
    bake("kangbo", "last_sip", True)


if __name__ == "__main__":
    stage_performances()

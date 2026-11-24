"""Bake in-place strides in Blender's armature space (the walker faces -Y)."""

import math

from mathutils import Euler, Matrix, Quaternion, Vector


def angles(x=0, y=0, z=0):
    return Euler(tuple(math.radians(a) for a in (x, y, z))).to_quaternion()


def key_rotation(bone, rotation, frame):
    basis = bone.bone.matrix_local.to_quaternion()
    bone.rotation_quaternion = basis.inverted() @ rotation @ basis
    bone.keyframe_insert("rotation_quaternion", frame=frame, group=bone.name)


def ground_step(phase, stride, support, ankle_height, jogging):
    """Stationary heel, sole, then toe during stance; swing back for the next contact."""
    front = -stride * support * 0.5
    if phase <= support:
        t = phase / support
        travel = front + stride * phase
        pitch = -15 * max(0, 1 - t / 0.24) + 36 * (max(0, (t - 0.58) / 0.42) ** 1.4)
        lift = 0
    else:
        t = (phase - support) / (1 - support)
        smooth = t * t * (3 - 2 * t)
        # The ankle continues back briefly after toe-off and before heel-strike.
        travel = (
            -front
            + 2 * front * smooth
            + stride * (1 - support) * t * (1 - t) * (1 - 2 * t)
        )
        pitch = 36 * (1 - smooth) - 15 * smooth
        lift = (0.235 if jogging else 0.115) * math.sin(math.pi * t) ** 1.5
    sole = angles(x=pitch)
    pivot = Vector((0, 0.064 if pitch < 0 else -0.149, -ankle_height))
    return Vector((0, travel, lift)) + pivot - sole @ pivot, sole


def key_leg(rig, side, ankle, foot_rotation, pelvis, displacement, frame):
    """Solve the two-link leg to the planted ankle, then level the shoe independently."""
    thigh, shin, foot = [
        rig.pose.bones[part + "." + side] for part in ("Thigh", "Shin", "Foot")
    ]
    origin = rig.data.bones["Hips"].head_local
    hip = origin + displacement + pelvis @ (thigh.bone.head_local - origin)
    to_ankle = ankle - hip
    axis = to_ankle.normalized()
    upper, lower = thigh.bone.length, shin.bone.length
    reach = min(to_ankle.length, upper + lower - 0.0001)
    along = (upper**2 - lower**2 + reach**2) / (2 * reach)
    pole = Vector((0, -1, 0))
    toward_knee = (pole - axis * axis.dot(pole)).normalized()
    knee = hip + axis * along + toward_knee * math.sqrt(max(0, upper**2 - along**2))
    upper_rot = (thigh.bone.tail_local - thigh.bone.head_local).rotation_difference(
        knee - hip
    )
    lower_rot = (shin.bone.tail_local - shin.bone.head_local).rotation_difference(
        hip + axis * reach - knee
    )
    key_rotation(thigh, pelvis.inverted() @ upper_rot, frame)
    key_rotation(shin, upper_rot.inverted() @ lower_rot, frame)
    key_rotation(foot, lower_rot.inverted() @ foot_rotation, frame)


def axes(forward, across):
    """Orthonormal frame built from a limb direction and its actual roll reference."""
    forward = forward.normalized()
    across = (across - forward * across.dot(forward)).normalized()
    return Matrix((forward, across, forward.cross(across))).transposed().to_quaternion()


def key_jog_arm(rig, side, sign, phase, frame):
    bones = rig.pose.bones

    def bone(name):
        return bones[name + "." + side]

    def segment(b):
        return b.bone.tail_local - b.bone.head_local

    upper, forearm, hand = (bone(name) for name in ("Arm", "Forearm", "Hand"))
    # Targets in the chest frame: elbows pass the side seams, wrists pass the
    # low ribs, and the leading hand stays on its own side of the sternum.
    upper_dir = Vector((sign * 0.040, 0.00 + 0.17 * phase, -0.258))
    fore_dir = Vector((-sign * 0.048, -0.229, 0.025 - 0.23 * phase))
    rest_hinge = segment(upper).cross(segment(forearm))
    hinge = upper_dir.cross(fore_dir)
    upper_rot = axes(upper_dir, hinge) @ axes(segment(upper), rest_hinge).inverted()

    knuckles = [bone(f"finger{digit}-1").bone.head_local for digit in range(1, 6)]
    radial = knuckles[1] - knuckles[4]
    palm_dir = knuckles[2] - hand.bone.head_local
    thumb_up = Vector((-sign * 0.22, -0.10, 1))
    fore_rot = axes(fore_dir, thumb_up) @ axes(segment(forearm), radial).inverted()
    hand_dir = fore_dir + Vector((sign * 0.008, 0, -0.013 + 0.005 * phase))
    hand_rot = axes(hand_dir, thumb_up) @ axes(palm_dir, radial).inverted()
    key_rotation(upper, upper_rot, frame)
    key_rotation(forearm, upper_rot.inverted() @ fore_rot, frame)
    key_rotation(hand, fore_rot.inverted() @ hand_rot, frame)

    # Each digit bends toward the palm about its own knuckle. The thumb rests
    # outside the index finger; the smaller fingers close slightly further.
    inward = palm_dir.cross(radial).normalized() * sign
    for digit in range(1, 6):
        base = bone(f"finger{digit}-1")
        direction = bone(f"finger{digit}-3").bone.tail_local - base.bone.head_local
        toward = (knuckles[1] - knuckles[0]).normalized() if digit == 1 else inward
        axis = direction.cross(toward).normalized()
        bends = (
            (22, 24, 18)
            if digit == 1
            else (36 + digit * 2, 53 + digit * 2, 26 + digit * 2)
        )
        for phalanx, bend in enumerate(bends, 1):
            key_rotation(
                bone(f"finger{digit}-{phalanx}"),
                Quaternion(axis, math.radians(bend)),
                frame,
            )


def bake_stride(rig, jogging=False):
    duration, stride, support = (18, 2.13, 0.40) if jogging else (24, 1.48, 0.59)
    hips = rig.pose.bones["Hips"]
    for index in range(duration + 1):
        t = index / duration
        frame = index
        a = t * math.tau
        swing = math.cos(a)
        shift = math.sin(a)
        bounce = math.cos(2 * (a - 0.48))
        pelvis = angles(y=-3.2 * shift, z=-5.5 * swing)
        offset = Vector(
            (
                0.023 * shift,
                0,
                (-0.056 if jogging else -0.045)
                - (0.040 if jogging else 0.024) * bounce,
            )
        )
        hips.location = hips.bone.matrix_local.to_quaternion().inverted() @ offset
        hips.keyframe_insert("location", frame=frame, group=hips.name)
        key_rotation(hips, pelvis, frame)
        key_rotation(
            rig.pose.bones["Chest"],
            angles(8 if jogging else 3, 5 * shift, 12 * swing),
            frame,
        )
        key_rotation(rig.pose.bones["Neck"], angles(-2, -2 * shift, -3 * swing), frame)
        key_rotation(
            rig.pose.bones["Head"],
            angles(-1.8 * bounce, -1.3 * shift, -3 * swing),
            frame,
        )
        if "Satchel" in rig.pose.bones:
            trail = math.sin(a - 0.44)
            key_rotation(
                rig.pose.bones["Satchel"],
                angles(7 * trail, 3 * bounce, -3 * trail),
                frame,
            )
        for side, sign in (("L", 1), ("R", -1)):
            phase = (t + (0 if sign == 1 else 0.5)) % 1
            rest = rig.data.bones["Foot." + side].head_local
            step, sole = ground_step(phase, stride, support, rest.z, jogging)
            ankle = Vector((sign * 0.104, rest.y, rest.z)) + step
            key_leg(rig, side, ankle, sole, pelvis, offset, frame)
            # The bag sits on a cross-body strap. The palm passes beside the hip.
            arm_phase = sign * math.cos(a - 0.13)
            if jogging:
                key_rotation(
                    rig.pose.bones["Clavicle." + side],
                    angles(y=sign * 1.2 * shift, z=sign * 1.8 * arm_phase),
                    frame,
                )
                key_jog_arm(rig, side, sign, arm_phase, frame)
                continue
            arm = angles(
                29 * arm_phase + 26,
                sign * 35,
                sign * 1.6,
            )
            elbow = angles(-16 + 10 * arm_phase)
            key_rotation(
                rig.pose.bones["Clavicle." + side],
                angles(y=sign * 1.8 * shift, z=sign * 2.8 * arm_phase),
                frame,
            )
            key_rotation(rig.pose.bones["Arm." + side], arm, frame)
            key_rotation(rig.pose.bones["Forearm." + side], elbow, frame)
            key_rotation(
                rig.pose.bones["Hand." + side],
                angles(x=-3 * arm_phase, y=sign * 3),
                frame,
            )
            for finger in range(1, 6):
                curl = 6 if finger == 1 else 12 + finger * 2
                for phalanx in range(1, 4):
                    bone = rig.pose.bones[f"finger{finger}-{phalanx}.{side}"]
                    key_rotation(
                        bone, angles(y=sign * curl, z=-sign * curl * 0.68), frame
                    )

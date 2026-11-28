"""Universal MakeHuman hm08 48-bone NPC & paper-ink avatar builder for Upstream tasks.

Derives new Qingshan villagers/guests directly from the repository's shipped CC0
48-bone MakeHuman hm08 base rigs so every task (04-13) shares identical anatomical
realism, bone naming (Hips/Chest/Neck/Head/Arm.*/Forearm.*/Hand.*/Thigh.*/Shin.*/Foot.*),
scale (1 unit = 1m, feet at y=0, facing +Z in Godot), matte cloth shading, and
matching 320x320 paper-ink map_pin avatars.

CLI usage:
  blender --background --python tools/qingshan/common/npc_builder.py -- \\
    --base male_work \\
    --name accountant \\
    --out-glb game/tasks/shanshui_ledger/assets/accountant.glb \\
    --out-avatar game/tasks/shanshui_ledger/assets/accountant_avatar.webp \\
    --jacket "#253139,#526773,#9ca8aa" \\
    --trousers "#242623,#4d514a,#84877d" \\
    --hair "#22201e,#48433c,#857e72" \\
    --poses standing
"""

import argparse
from collections import deque
import math
from pathlib import Path
import sys

sys.dont_write_bytecode = True
COMMON_DIR = Path(__file__).resolve().parent
if str(COMMON_DIR) not in sys.path:
    sys.path.insert(0, str(COMMON_DIR))

from portrait_badge import hex_rgb, print_paper_badge, render_headshot

ROOT = Path(__file__).resolve().parents[3]
BASE_RIGS = {
    "male_work": ROOT / "game/tasks/fund_charter/assets/models/villager_rep.glb",
    "male_elder": ROOT / "game/tasks/fund_charter/assets/models/wang_kangyun.glb",
    "female_young": ROOT / "game/tasks/fund_charter/assets/models/trust_witness.glb",
}


def parse_palette(raw: str) -> tuple[str, str, str]:
    parts = [p.strip() for p in raw.split(",") if p.strip()]
    if len(parts) != 3:
        raise ValueError(f"Palette must contain 3 comma-separated hex colors, got: {raw}")
    return (parts[0], parts[1], parts[2])


def colorize_pixels(pixels, palette: tuple[str, str, str], preserve_alpha: bool = False):
    import numpy as np

    arr = np.array(pixels, dtype=np.float32).reshape(-1, 4)
    lum = np.clip(0.299 * arr[:, 0] + 0.587 * arr[:, 1] + 0.114 * arr[:, 2], 0.0, 1.0)
    c0 = np.array(hex_rgb(palette[0]), dtype=np.float32)
    c1 = np.array(hex_rgb(palette[1]), dtype=np.float32)
    c2 = np.array(hex_rgb(palette[2]), dtype=np.float32)
    mid = 120.0 / 255.0
    out = np.empty_like(arr)
    low = lum <= mid
    t_low = np.clip(lum[low] / mid, 0.0, 1.0)[:, None]
    t_hi = np.clip((lum[~low] - mid) / (1.0 - mid), 0.0, 1.0)[:, None]
    out[low, :3] = c0 * (1.0 - t_low) + c1 * t_low
    out[~low, :3] = c1 * (1.0 - t_hi) + c2 * t_hi
    out[:, 3] = arr[:, 3] if preserve_alpha else 1.0
    return out.reshape(-1)


def _find_image(mat):
    if not mat or not getattr(mat, "node_tree", None):
        return None
    for node in mat.node_tree.nodes:
        if node.type == "TEX_IMAGE" and node.image:
            return node.image
    return None


def _clone_dyed_image(src_img, name: str, palette: tuple[str, str, str], preserve_alpha: bool = False, max_dim: int = 1024):
    import bpy

    w, h = src_img.size
    dst = bpy.data.images.new(name, width=w, height=h, alpha=True)
    dst.pixels.foreach_set(colorize_pixels(list(src_img.pixels), palette, preserve_alpha))
    if max(w, h) > max_dim:
        scale = max_dim / float(max(w, h))
        dst.scale(max(1, int(round(w * scale))), max(1, int(round(h * scale))))
    dst.pack()
    return dst


def _make_mat(name: str, img, roughness: float = 0.86, alpha: bool = False):
    import bpy

    mat = bpy.data.materials.new(name)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = 0.0
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if alpha:
        mat.surface_render_method = "DITHERED"
        mat.node_tree.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    return mat


def _split_suit_materials(suit_obj, jacket_mat, trouser_mat):
    mesh = suit_obj.data
    adj = [set() for _ in range(len(mesh.vertices))]
    for poly in mesh.polygons:
        vs = list(poly.vertices)
        for v in vs:
            adj[v].update(vs)
    lowest_v = min(range(len(mesh.vertices)), key=lambda i: mesh.vertices[i].co.z)
    trouser_verts = {lowest_v}
    q = deque([lowest_v])
    while q:
        cur = q.popleft()
        for nxt in adj[cur]:
            if nxt not in trouser_verts:
                trouser_verts.add(nxt)
                q.append(nxt)
    mesh.materials.clear()
    mesh.materials.append(jacket_mat)
    mesh.materials.append(trouser_mat)
    for poly in mesh.polygons:
        poly.material_index = 1 if poly.vertices[0] in trouser_verts else 0


def bake_standard_poses(rig, pose_set: str = "standing") -> None:
    """Author standard looping NLA tracks driven by FieldNpcRig (idle, talk, nod, listen)."""
    import bpy
    from mathutils import Euler, Quaternion, Vector

    if rig.animation_data:
        rig.animation_data_clear()
    data = rig.animation_data_create()

    hips_bone = rig.data.bones["Hips"]
    hips_inv3 = hips_bone.matrix_local.to_3x3().inverted()
    rest_dir = {b.name: (b.tail_local - b.head_local).normalized() for b in rig.data.bones}
    rest_quat = {b.name: b.matrix_local.to_quaternion() for b in rig.data.bones}

    def set_aim(bone_name: str, desired_dir: Vector, parent_world: Quaternion) -> Quaternion:
        cur_dir = parent_world @ rest_dir[bone_name]
        delta_w = cur_dir.rotation_difference(desired_dir.normalized())
        total_w = delta_w @ parent_world
        q_local = rest_quat[bone_name].inverted() @ (parent_world.inverted() @ total_w) @ rest_quat[bone_name]
        rig.pose.bones[bone_name].rotation_quaternion = q_local
        return total_w

    def set_euler(bone_name: str, deg_xyz: tuple[float, float, float], parent_world: Quaternion) -> Quaternion:
        q_delta = Euler(tuple(math.radians(v) for v in deg_xyz)).to_quaternion()
        total_w = q_delta @ parent_world
        rig.pose.bones[bone_name].rotation_quaternion = rest_quat[bone_name].inverted() @ q_delta @ rest_quat[bone_name]
        return total_w

    clips = (
        ["seated_idle", "seated_talk", "seated_nod"]
        if pose_set == "seated"
        else ["idle", "talk", "nod", "listen"]
    )

    for clip in clips:
        act = bpy.data.actions.new(clip)
        data.action = act
        seated = clip.startswith("seated_")
        duration = 72
        for i in range(9):
            t = i / 8.0
            phase = math.sin(t * math.tau)
            accent = (1.0 - math.cos(t * math.tau)) * 0.5
            frame = 1 + t * duration

            for bone in rig.pose.bones:
                bone.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))

            hips = rig.pose.bones["Hips"]
            drop = Vector((0.0, 0.0, -0.40 + phase * 0.004)) if seated else Vector((0.0, 0.0, phase * 0.003))
            hips.location = hips_inv3 @ drop
            hips.keyframe_insert("location", frame=frame, group=hips.name)

            q_hips = set_euler("Hips", (2.0 if seated else 0.0, 0.0, 0.0), Quaternion())
            q_chest = set_euler("Chest", (3.0 + phase * 1.1, 0.0, 0.0), q_hips)
            q_neck = set_euler("Neck", (0.0, 0.0, 0.0), q_chest)

            head_x = 2.0 + phase * 1.5
            head_z = phase * 1.6
            if "nod" in clip:
                head_x += accent * 10.0
            elif "listen" in clip:
                head_z += 5.0
            set_euler("Head", (head_x, 0.0, head_z), q_neck)

            for side_tag, s in (("L", 1.0), ("R", -1.0)):
                if seated:
                    q_thigh = set_aim(f"Thigh.{side_tag}", Vector((s * 0.10, -0.98, -0.08)), q_hips)
                    q_shin = set_aim(f"Shin.{side_tag}", Vector((s * 0.04, -0.06, -0.99)), q_thigh)
                    set_aim(f"Foot.{side_tag}", Vector((s * 0.05, -0.96, -0.25)), q_shin)
                q_clav = set_euler(f"Clavicle.{side_tag}", (0.0, 0.0, 0.0), q_chest)
                if seated:
                    arm_v = Vector((s * 0.16, -0.44, -0.88))
                    fore_v = Vector((-s * 0.22, -0.95, -0.08 + (0.08 * accent if "talk" in clip and s < 0 else 0.0)))
                else:
                    talk_lift = -0.34 - 0.18 * accent if ("talk" in clip and s < 0) else -0.06
                    arm_v = Vector((s * 0.18, talk_lift, -0.94))
                    fore_v = Vector((-s * 0.08 if "talk" in clip and s < 0 else s * 0.10, -0.68 if "talk" in clip and s < 0 else -0.22, -0.72 if "talk" in clip and s < 0 else -0.96))
                q_arm = set_aim(f"Arm.{side_tag}", arm_v, q_clav)
                set_aim(f"Forearm.{side_tag}", fore_v, q_arm)

            for bone in rig.pose.bones:
                bone.keyframe_insert("rotation_quaternion", frame=frame, group=bone.name)

        data.action = None
        track = data.nla_tracks.new()
        track.name = clip
        track.strips.new(clip, 1, act)
        track.mute = True


def _clean_and_cap_images(max_cloth: int = 768, max_skin: int = 512, max_detail: int = 256) -> None:
    """Cap embedded texture resolutions and purge orphaned data blocks for compact WebGL2 GLBs."""
    import bpy

    bpy.ops.outliner.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)
    for img in list(bpy.data.images):
        if img.users == 0:
            bpy.data.images.remove(img)
            continue
        w, h = img.size
        if w <= 0 or h <= 0:
            continue
        lname = img.name.lower()
        if "jacket" in lname:
            limit = max_cloth
        elif any(k in lname for k in ("eye", "brow")):
            limit = max_detail
        else:
            limit = max_skin
        if max(w, h) > limit:
            scale = limit / float(max(w, h))
            img.scale(max(1, int(round(w * scale))), max(1, int(round(h * scale))))
            img.pack()


def build_npc(
    base_key: str,
    name: str,
    out_glb: Path,
    out_avatar: Path | None,
    jacket_palette: tuple[str, str, str],
    trouser_palette: tuple[str, str, str],
    hair_palette: tuple[str, str, str],
    pose_set: str = "standing",
) -> None:
    import bpy

    src = BASE_RIGS[base_key]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(src))

    for obj in list(bpy.context.scene.objects):
        if obj.name.startswith("Icosphere"):
            bpy.data.objects.remove(obj, do_unlink=True)

    rig = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
    rig.name = f"{name}_rig"

    for obj in bpy.context.scene.objects:
        if obj.type != "MESH" or not obj.data.materials:
            continue
        img = _find_image(obj.data.materials[0])
        if img is None:
            continue
        lname = obj.name.lower()
        if "casualsuit" in lname:
            j_img = _clone_dyed_image(img, f"{name}_jacket_tex", jacket_palette, False, 768)
            t_img = _clone_dyed_image(img, f"{name}_trouser_tex", trouser_palette, False, 512)
            _split_suit_materials(
                obj,
                _make_mat(f"{name}_jacket", j_img, 0.88, False),
                _make_mat(f"{name}_trousers", t_img, 0.90, False),
            )
        elif "short" in lname or "bob" in lname or "hair" in lname:
            h_img = _clone_dyed_image(img, f"{name}_hair_tex", hair_palette, True, 512)
            obj.data.materials[0] = _make_mat(f"{name}_hair", h_img, 0.84, True)
        elif "eyebrow" in lname:
            b_img = _clone_dyed_image(img, f"{name}_brow_tex", hair_palette, True, 256)
            obj.data.materials[0] = _make_mat(f"{name}_eyebrow", b_img, 0.86, True)

    if out_avatar is not None:
        raw_png = Path(f"/tmp/{name}_portrait_raw.png")
        head_z = 1.44 if base_key == "female_young" else 1.49
        render_headshot(rig, raw_png, head_z=head_z)
        print_paper_badge(raw_png, out_avatar, grain_seed=abs(hash(name)) % 100000)

    bake_standard_poses(rig, pose_set)
    _clean_and_cap_images()
    out_glb.parent.mkdir(parents=True, exist_ok=True)
    bpy.context.scene.render.fps = 24
    bpy.ops.export_scene.gltf(
        filepath=str(out_glb),
        export_format="GLB",
        export_animation_mode="NLA_TRACKS",
        export_force_sampling=True,
        export_frame_step=1,
        export_yup=True,
        export_image_format="WEBP",
        export_image_quality=82,
        export_skins=True,
    )
    print(f"Exported NPC GLB: {out_glb} ({out_glb.stat().st_size / 1024:.1f} KiB)", flush=True)


def main(argv: list[str]) -> None:
    parser = argparse.ArgumentParser(description="Build a Qingshan 48-bone MakeHuman hm08 NPC + avatar.")
    parser.add_argument("--base", choices=sorted(BASE_RIGS.keys()), default="male_work")
    parser.add_argument("--name", required=True)
    parser.add_argument("--out-glb", required=True, type=Path)
    parser.add_argument("--out-avatar", type=Path, default=None)
    parser.add_argument("--jacket", default="#202b34,#5a6b73,#a5aeb0")
    parser.add_argument("--trousers", default="#242724,#4e534c,#85887e")
    parser.add_argument("--hair", default="#221f1d,#4a443c,#8a8273")
    parser.add_argument("--poses", choices=["standing", "seated"], default="standing")
    args = parser.parse_args(argv)
    build_npc(
        base_key=args.base,
        name=args.name,
        out_glb=args.out_glb,
        out_avatar=args.out_avatar,
        jacket_palette=parse_palette(args.jacket),
        trouser_palette=parse_palette(args.trousers),
        hair_palette=parse_palette(args.hair),
        pose_set=args.poses,
    )


if __name__ == "__main__":
    cli_args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    main(cli_args)

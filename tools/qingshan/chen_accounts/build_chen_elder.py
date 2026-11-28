"""Bake Lao Chen's rigged 48-bone MakeHuman hm08 GLB and 2D ink-wash map portrait.

Usage:
  blender --background --python tools/qingshan/chen_accounts/build_chen_elder.py
  python3 tools/qingshan/chen_accounts/build_chen_elder.py --badge /tmp/chen_portrait_raw.png

Derives Lao Chen from the shipped MakeHuman hm08 villager rig (CC0) so all tasks share
the exact same 48-bone humanoid realism while giving Lao Chen a distinct slate-indigo
peasant jacket, dark olive-charcoal trousers, weathered elder skin, silver-grey hair,
and seated desk animations (`seated_worried`, `seated_attentive`, `seated_relieved`).
"""

from collections import deque
import math
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[3]
SRC_GLB = ROOT / "game/tasks/fund_charter/assets/models/villager_rep.glb"
OUT_DIR = ROOT / "game/tasks/chen_accounts/assets"
OUT_GLB = OUT_DIR / "chen_elder.glb"
OUT_AVATAR = OUT_DIR / "chen_avatar.webp"
RAW_PORTRAIT = Path("/tmp/chen_portrait_raw.png")


def hex_rgb(code: str) -> tuple[float, float, float]:
    h = code.lstrip("#")
    return tuple(int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4))


def colorize_pixels(pixels, palette: tuple[str, str, str], preserve_alpha: bool = False):
    """Apply a 3-stop duotone/tritone dye matching tools/qingshan/fund_charter/textiles.py."""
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


def clone_dyed_image(src_img, new_name: str, palette: tuple[str, str, str], preserve_alpha: bool = False):
    import bpy

    w, h = src_img.size
    dst = bpy.data.images.new(new_name, width=w, height=h, alpha=True)
    dst.pixels.foreach_set(colorize_pixels(list(src_img.pixels), palette, preserve_alpha))
    dst.pack()
    return dst


def find_image_in_material(mat):
    if not mat or not mat.use_nodes:
        return None
    for node in mat.node_tree.nodes:
        if node.type == "TEX_IMAGE" and node.image:
            return node.image
    return None


def make_textured_material(name: str, img, roughness: float = 0.86, alpha: bool = False):
    import bpy

    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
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


def split_garment_materials(suit_obj, jacket_mat, trouser_mat):
    """Assign separate materials to the sewn jacket and trouser islands by connectivity."""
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


def warm_weather_skin(src_img):
    import bpy
    import numpy as np

    w, h = src_img.size
    arr = np.array(list(src_img.pixels), dtype=np.float32).reshape(-1, 4)
    # Slightly weathered, sunlit village elder complexion matching Qingshan's muted tone.
    arr[:, 0] = np.clip(arr[:, 0] * 0.96 + 0.015, 0.0, 1.0)
    arr[:, 1] = np.clip(arr[:, 1] * 0.92 + 0.008, 0.0, 1.0)
    arr[:, 2] = np.clip(arr[:, 2] * 0.87, 0.0, 1.0)
    dst = bpy.data.images.new("chen_elder_skin", width=w, height=h, alpha=True)
    dst.pixels.foreach_set(arr.reshape(-1))
    dst.pack()
    return dst


def bake_seated_actions(rig):
    """Author looping seated desk and standing poses using exact character-space aim rotations."""
    import bpy
    from mathutils import Euler, Quaternion, Vector

    if rig.animation_data:
        rig.animation_data_clear()
    data = rig.animation_data_create()

    hips_bone = rig.data.bones["Hips"]
    hips_inv3 = hips_bone.matrix_local.to_3x3().inverted()
    seated_drop_local = hips_inv3 @ Vector((0.0, 0.0, -0.41))

    # Precompute rest bone unit directions and rest quaternions in armature/character space.
    rest_dir = {}
    rest_quat = {}
    for b in rig.data.bones:
        rest_dir[b.name] = (b.tail_local - b.head_local).normalized()
        rest_quat[b.name] = b.matrix_local.to_quaternion()

    def set_aim_world(bone_name: str, desired_world_dir: Vector, parent_world_delta: Quaternion) -> Quaternion:
        """Compute local bone rotation_quaternion so bone points along desired_world_dir in character space."""
        cur_dir = parent_world_delta @ rest_dir[bone_name]
        delta_world = cur_dir.rotation_difference(desired_world_dir.normalized())
        total_world = delta_world @ parent_world_delta
        # Bone local rotation relative to parent: inv(rest_q) * inv(parent_delta) * total_world * rest_q
        q_local = rest_quat[bone_name].inverted() @ (parent_world_delta.inverted() @ total_world) @ rest_quat[bone_name]
        rig.pose.bones[bone_name].rotation_quaternion = q_local
        return total_world

    def set_euler_world(bone_name: str, deg_xyz: tuple[float, float, float], parent_world_delta: Quaternion) -> Quaternion:
        q_delta = Euler(tuple(math.radians(v) for v in deg_xyz)).to_quaternion()
        total_world = q_delta @ parent_world_delta
        q_local = rest_quat[bone_name].inverted() @ q_delta @ rest_quat[bone_name]
        rig.pose.bones[bone_name].rotation_quaternion = q_local
        return total_world

    poses = [
        "seated_worried",
        "seated_attentive",
        "seated_relieved",
        "idle_standing",
    ]

    for pose in poses:
        act = bpy.data.actions.new(pose)
        data.action = act
        seated = pose.startswith("seated_")
        duration = 72
        for i in range(9):
            t = i / 8.0
            phase = math.sin(t * math.tau)
            accent = (1.0 - math.cos(t * math.tau)) * 0.5
            frame = 1 + t * duration

            # Reset all bones first.
            for bone in rig.pose.bones:
                bone.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))

            hips = rig.pose.bones["Hips"]
            if seated:
                bob = Vector((0.0, 0.0, phase * 0.004))
                hips.location = seated_drop_local + (hips_inv3 @ bob)
            else:
                hips.location = Vector((0.0, 0.0, 0.0))
            hips.keyframe_insert("location", frame=frame, group=hips.name)

            if seated:
                q_hips = set_euler_world("Hips", (2.0, 0.0, 0.0), Quaternion())
                chest_x = (6.0 + phase * 1.1) if pose == "seated_worried" else ((3.0 + phase * 1.0) if pose == "seated_attentive" else (-1.0 + phase * 1.0))
                q_chest = set_euler_world("Chest", (chest_x, 0.0, 0.0), q_hips)
                q_neck = set_euler_world("Neck", (-6.0 if pose == "seated_worried" else -10.0, 0.0, 0.0), q_chest)

                # Tilt head gently UP toward the 45° overhead camera so Lao Chen's face & expression read clearly!
                if pose == "seated_worried":
                    head_deg = (-10.0 + phase * 2.0, 0.0, -4.0 + math.sin(t * math.tau) * 5.0)
                elif pose == "seated_attentive":
                    head_deg = (-14.0 + accent * 6.0, 0.0, -3.0 + phase * 2.0)
                else:
                    head_deg = (-20.0 + accent * 8.0, 0.0, phase * 2.5)
                set_euler_world("Head", head_deg, q_neck)

                # Legs bent cleanly at 90 degrees underneath the accounting table.
                for side_tag, s in (("L", 1.0), ("R", -1.0)):
                    q_thigh = set_aim_world(f"Thigh.{side_tag}", Vector((s * 0.10, -0.98, -0.08)), q_hips)
                    q_shin = set_aim_world(f"Shin.{side_tag}", Vector((s * 0.04, -0.06, -0.99)), q_thigh)
                    set_aim_world(f"Foot.{side_tag}", Vector((s * 0.05, -0.96, -0.25)), q_shin)

                # Arms lowered naturally beside torso, forearms resting forward on the wooden table!
                for side_tag, s in (("L", 1.0), ("R", -1.0)):
                    q_clav = set_euler_world(f"Clavicle.{side_tag}", (0.0, 0.0, 0.0), q_chest)
                    if pose == "seated_worried":
                        arm_dir = Vector((s * 0.14, -0.42, -0.89))
                        fore_dir = Vector((-s * 0.30, -0.93, -0.14 + phase * 0.02))
                        hand_dir = Vector((-s * 0.22, -0.96, -0.10))
                    elif pose == "seated_attentive":
                        arm_dir = Vector((s * 0.16, -0.48 - (0.06 * accent if s < 0 else 0.0), -0.86))
                        fore_dir = Vector((-s * 0.24, -0.95, -0.08 + (0.06 * accent if s < 0 else 0.0)))
                        hand_dir = Vector((-s * 0.18, -0.97, -0.04))
                    else:
                        arm_dir = Vector((s * 0.18, -0.46, -0.86))
                        fore_dir = Vector((-s * 0.16, -0.96, -0.06 + 0.08 * accent * (1.0 if s < 0 else 0.3)))
                        hand_dir = Vector((-s * 0.10, -0.98, 0.02))
                    q_arm = set_aim_world(f"Arm.{side_tag}", arm_dir, q_clav)
                    q_fore = set_aim_world(f"Forearm.{side_tag}", fore_dir, q_arm)
                    set_aim_world(f"Hand.{side_tag}", hand_dir, q_fore)
                    for digit in range(1, 6):
                        curl = (16.0 + digit * 2.0) if pose == "seated_worried" else (8.0 + digit * 1.4)
                        if digit == 1:
                            curl *= 0.45
                        for ph in range(1, 4):
                            fn = f"finger{digit}-{ph}.{side_tag}"
                            b_q = rest_quat[fn]
                            fq = Euler((0.0, math.radians(s * curl), math.radians(-s * curl * 0.5))).to_quaternion()
                            rig.pose.bones[fn].rotation_quaternion = b_q.inverted() @ fq @ b_q
            else:
                q_hips = set_euler_world("Hips", (0.0, 0.0, 0.0), Quaternion())
                q_chest = set_euler_world("Chest", (4.0 + phase * 1.0, 0.0, 0.0), q_hips)
                q_neck = set_euler_world("Neck", (0.0, 0.0, 0.0), q_chest)
                set_euler_world("Head", (2.0 + phase * 1.2, 0.0, phase * 1.0), q_neck)
                for side_tag, s in (("L", 1.0), ("R", -1.0)):
                    q_clav = set_euler_world(f"Clavicle.{side_tag}", (0.0, 0.0, 0.0), q_chest)
                    q_arm = set_aim_world(f"Arm.{side_tag}", Vector((s * 0.18, -0.05, -0.98)), q_clav)
                    set_aim_world(f"Forearm.{side_tag}", Vector((s * 0.12, -0.22, -0.96)), q_arm)

            for bone in rig.pose.bones:
                bone.keyframe_insert("rotation_quaternion", frame=frame, group=bone.name)

        data.action = None
        track = data.nla_tracks.new()
        track.name = pose
        track.strips.new(pose, 1, act)
        track.mute = True


def render_raw_portrait(rig, path: Path):
    """Render Lao Chen's bust with the exact camera and lights from fund_charter/portrait.py."""
    import bpy
    from mathutils import Vector

    if rig.animation_data:
        rig.animation_data.action = None
        for track in rig.animation_data.nla_tracks:
            track.mute = True
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()

    def aim(obj, at):
        obj.rotation_euler = (Vector(at) - obj.location).to_track_quat("-Z", "Y").to_euler()

    scene = bpy.context.scene
    bpy.ops.object.camera_add(location=(0.43, -2.5, 1.67))
    camera = bpy.context.object
    aim(camera, (0.0, 0.0, 1.49))
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = 0.56
    scene.camera = camera

    lights = []
    for position, energy, size in [
        ((-1.2, -1.7, 2.8), 90, 1.5),
        ((1.6, -1.0, 2.1), 45, 2.0),
    ]:
        bpy.ops.object.light_add(type="AREA", location=position)
        lamp = bpy.context.object
        lamp.data.energy = energy
        lamp.data.shape = "DISK"
        lamp.data.size = size
        aim(lamp, (0.0, 0.0, 1.50))
        lights.append(lamp)

    scene.world = bpy.data.worlds.new("Clouded daylight")
    scene.world.color = (0.34, 0.34, 0.34)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 12
    scene.cycles.use_denoising = True
    scene.render.film_transparent = True
    scene.render.resolution_x = scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)

    # Remove temporary portrait camera/lights before exporting the GLB.
    for obj in [camera, *lights]:
        bpy.data.objects.remove(obj, do_unlink=True)


def bake_paper_badge_numpy(raw_path: Path, out_webp: Path):
    """Apply the exact Qingshan paper-ink portrait disc filter using numpy + Blender + cwebp."""
    import subprocess
    import bpy
    import numpy as np

    img = bpy.data.images.load(str(raw_path))
    w, h = img.size
    # Blender stores bottom-to-top rows; flip vertically for standard top-to-bottom coordinates.
    rgba = np.array(list(img.pixels), dtype=np.float32).reshape(h, w, 4)[::-1]
    bpy.data.images.remove(img)

    rgb = np.clip(rgba[:, :, :3], 0.0, 1.0)
    alpha = np.clip(rgba[:, :, 3], 0.0, 1.0)
    lum = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]

    # 3x3 median approximation via sorted 3x3 neighborhood for broken ink contours.
    pad = np.pad(lum, 1, mode="edge")
    stack = np.stack(
        [pad[dy : dy + h, dx : dx + w] for dy in range(3) for dx in range(3)],
        axis=-1,
    )
    med = np.median(stack, axis=-1)

    # Laplacian edge detector matching PIL FIND_EDGES.
    pad_m = np.pad(med, 1, mode="edge")
    neighbors = (
        pad_m[:-2, :-2] + pad_m[:-2, 1:-1] + pad_m[:-2, 2:]
        + pad_m[1:-1, :-2] + pad_m[1:-1, 2:]
        + pad_m[2:, :-2] + pad_m[2:, 1:-1] + pad_m[2:, 2:]
    )
    edge = np.clip((np.abs(8.0 * med - neighbors) - 8.0 / 255.0) * 2.6, 0.0, 1.0)

    # 5-bit posterized ink wash colorized onto paper tones.
    shade = np.floor(med * 31.0 + 0.5) / 31.0
    c_dark = np.array(hex_rgb("#4a4840"), dtype=np.float32)
    c_mid = np.array(hex_rgb("#b8a98b"), dtype=np.float32)
    c_hi = np.array(hex_rgb("#e2d5af"), dtype=np.float32)
    ink = np.where(
        shade[:, :, None] <= 0.5,
        c_dark * (1.0 - shade[:, :, None] * 2.0) + c_mid * (shade[:, :, None] * 2.0),
        c_mid * (1.0 - (shade[:, :, None] - 0.5) * 2.0) + c_hi * ((shade[:, :, None] - 0.5) * 2.0),
    )
    edge_col = np.array(hex_rgb("#504e44"), dtype=np.float32)
    ink = ink * (1.0 - edge[:, :, None]) + edge_col * edge[:, :, None]
    wash = ink * 0.76 + rgb * 0.24

    # 5x5 dilation of silhouette alpha for crisp dark ink contour around shoulders & head.
    pad_a = np.pad(alpha, 2, mode="constant", constant_values=0.0)
    dilated = np.max(
        np.stack([pad_a[dy : dy + h, dx : dx + w] for dy in range(5) for dx in range(5)], axis=-1),
        axis=-1,
    )
    outline = np.clip(dilated - alpha, 0.0, 1.0)

    paper_bg = np.array(hex_rgb("#e4d9b9"), dtype=np.float32)
    outline_col = np.array(hex_rgb("#4b493c"), dtype=np.float32)
    badge = np.broadcast_to(paper_bg, (h, w, 3)).copy()
    badge = badge * (1.0 - outline[:, :, None]) + outline_col * outline[:, :, None]
    badge = badge * (1.0 - alpha[:, :, None]) + wash * alpha[:, :, None]

    # Subtle paper grain matching portrait.py (seed 201501).
    rng = np.random.default_rng(201501)
    grain = rng.uniform(-12.0 / 255.0, 12.0 / 255.0, size=(h, w, 1)).astype(np.float32)
    badge = np.clip(badge + grain, 0.0, 1.0)

    # Double concentric ink rings and circular alpha mask.
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    cx = (w - 1) * 0.5
    cy = (h - 1) * 0.5
    r = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
    outer_ring = (r >= 246.0) & (r <= 253.0)
    inner_ring = (r >= 240.0) & (r <= 242.5)
    badge[outer_ring] = np.array(hex_rgb("#474b3e"), dtype=np.float32)
    badge[inner_ring] = np.array(hex_rgb("#999078"), dtype=np.float32)
    disc_alpha = np.clip((253.2 - r) * 1.4, 0.0, 1.0)

    out_rgba = np.concatenate([badge, disc_alpha[:, :, None]], axis=-1)
    # Write via Blender image API (flip back to bottom-to-top) and resize to 320x320.
    out_img = bpy.data.images.new("chen_badge_out", width=w, height=h, alpha=True)
    out_img.pixels.foreach_set(out_rgba[::-1].reshape(-1))
    out_img.scale(320, 320)
    tmp_png = Path("/tmp/chen_avatar_320.png")
    out_img.filepath_raw = str(tmp_png)
    out_img.file_format = "PNG"
    out_img.save()
    bpy.data.images.remove(out_img)

    out_webp.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["cwebp", "-quiet", "-q", "92", str(tmp_png), "-o", str(out_webp)], check=True)
    print(f"Saved paper-ink avatar {out_webp}", flush=True)


def build_glb():
    import bpy

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SRC_GLB))

    # Remove stray helper icosphere if glTF importer created one.
    for obj in list(bpy.context.scene.objects):
        if obj.name.startswith("Icosphere"):
            bpy.data.objects.remove(obj, do_unlink=True)

    rig = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
    rig.name = "ChenElderRig"

    # Retexture each mesh to match Lao Chen's visual identity (slate-indigo peasant jacket,
    # olive-charcoal trousers, salt-and-pepper hair, weathered elder skin).
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH" or not obj.data.materials:
            continue
        orig_mat = obj.data.materials[0]
        img = find_image_in_material(orig_mat)
        if img is None:
            continue
        if obj.name == "male_casualsuit03":
            jacket_img = clone_dyed_image(
                img, "chen_jacket_tex", ("#1d292f", "#4a5d66", "#97a5a7"), False
            )
            trouser_img = clone_dyed_image(
                img, "chen_trouser_tex", ("#202421", "#484e46", "#81867b"), False
            )
            trouser_img.scale(512, 512)
            trouser_img.pack()
            jacket_mat = make_textured_material("chen_elder_jacket", jacket_img, 0.88, False)
            trouser_mat = make_textured_material("chen_elder_trousers", trouser_img, 0.90, False)
            split_garment_materials(obj, jacket_mat, trouser_mat)
        elif obj.name == "short02":
            hair_img = clone_dyed_image(
                img, "chen_hair_tex", ("#454740", "#8f9086", "#d2d1c3"), True
            )
            obj.data.materials[0] = make_textured_material("chen_elder_hair", hair_img, 0.84, True)
        elif obj.name == "eyebrow001":
            brow_img = clone_dyed_image(
                img, "chen_brow_tex", ("#383934", "#6b6b63", "#a5a498"), True
            )
            obj.data.materials[0] = make_textured_material("chen_elder_eyebrow", brow_img, 0.86, True)
        elif obj.name == "FaceAndHands":
            skin_img = warm_weather_skin(img)
            obj.data.materials[0] = make_textured_material("chen_elder_skin", skin_img, 0.82, False)
        elif obj.name == "shoes02":
            shoe_img = clone_dyed_image(
                img, "chen_shoes_tex", ("#1e211f", "#464a42", "#868473"), False
            )
            obj.data.materials[0] = make_textured_material("chen_elder_shoes", shoe_img, 0.86, False)

    # Render the neutral headshot portrait & bake circular paper-ink avatar before seated poses.
    render_raw_portrait(rig, RAW_PORTRAIT)
    bake_paper_badge_numpy(RAW_PORTRAIT, OUT_AVATAR)

    # Bake seated desk NLA tracks and export GLB.
    bake_seated_actions(rig)
    bpy.context.scene.render.fps = 24
    bpy.ops.export_scene.gltf(
        filepath=str(OUT_GLB),
        export_format="GLB",
        export_animation_mode="NLA_TRACKS",
        export_force_sampling=True,
        export_frame_step=1,
        export_yup=True,
        export_image_format="AUTO",
        export_skins=True,
    )
    print(f"Exported {OUT_GLB}", flush=True)


def print_badge(raw_path: Path):
    """Apply the shared Qingshan paper-ink disc filter (matches portrait.py)."""
    import random
    from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageOps

    im = Image.open(raw_path).convert("RGBA")
    lum = ImageOps.grayscale(im).filter(ImageFilter.MedianFilter(3))
    edges = lum.filter(ImageFilter.FIND_EDGES).point(lambda x: max(0, x - 8) * 3)
    shade = ImageOps.posterize(lum, 5)
    ink = ImageOps.colorize(shade, "#4a4840", "#e2d5af", mid="#b8a98b")
    ink = Image.composite(Image.new("RGB", im.size, "#504e44"), ink, edges)
    wash = Image.blend(ink, im.convert("RGB"), 0.24)
    outline = ImageChops.subtract(
        im.getchannel("A").filter(ImageFilter.MaxFilter(5)), im.getchannel("A")
    )
    badge = Image.new("RGB", im.size, "#e4d9b9")
    badge.paste("#4b493c", (0, 0, *im.size), outline)
    badge.paste(wash, mask=im.getchannel("A"))
    d = ImageDraw.Draw(badge)
    d.ellipse((4, 4, 507, 507), outline="#474b3e", width=6)
    d.ellipse((12, 12, 499, 499), outline="#999078", width=2)
    rng = random.Random(201501)
    grain = Image.frombytes(
        "L",
        im.size,
        bytes(rng.randrange(116, 140) for _ in range(im.width * im.height)),
    )
    badge = ImageChops.add(badge, grain.convert("RGB"), offset=-128)
    mask = Image.new("L", im.size)
    ImageDraw.Draw(mask).ellipse((3, 3, 508, 508), fill=255)
    badge.putalpha(mask)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    badge.resize((320, 320), Image.Resampling.LANCZOS).save(
        OUT_AVATAR, quality=92, method=6
    )
    print(f"Saved paper-ink avatar {OUT_AVATAR}", flush=True)


if __name__ == "__main__":
    if "--badge" in sys.argv:
        idx = sys.argv.index("--badge") + 1
        print_badge(Path(sys.argv[idx]) if idx < len(sys.argv) else RAW_PORTRAIT)
    else:
        build_glb()

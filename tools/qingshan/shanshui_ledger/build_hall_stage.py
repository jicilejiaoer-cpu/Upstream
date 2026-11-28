"""Build the 3D Old Cultural Hall doorway courtyard & public ledger desk stage for Task 04.

Uses tools/qingshan/common/botany.py for guaranteed +Y upward terrain normals and
folded-leaf Moso bamboo groves. Architectural surfaces are grouped by material name
so Godot binds shared res://assets/textures/qingshan/ PBR maps via FieldPropKit
without duplicating a single shared texture inside the task folder.
"""

from pathlib import Path
import random
import sys

import bpy

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[3]
COMMON = ROOT / "tools/qingshan/common"
if str(COMMON) not in sys.path:
    sys.path.insert(0, str(COMMON))

from botany import FoliageBatch, add_heightfield, add_mesh_godot, make_matte_material, smoothstep

OUT_GLB = ROOT / "game/tasks/shanshui_ledger/assets/hall_stage.glb"


def terrain_height(x: float, z: float) -> float:
    """Level courtyard apron at y=0, gentle Qingshan bamboo hills around perimeter."""
    h = 0.0
    if x < -7.5:
        t = smoothstep(-7.5, -18.0, x)
        h += t * (2.6 + 0.35 * ((z + 4.0) * 0.12))
    if x > 8.0:
        t = smoothstep(8.0, 19.0, x)
        h += t * 2.2
    if z < -7.4:
        t = smoothstep(-7.4, -18.0, z)
        h += t * 3.4
    return max(0.0, h)


def box_geom(cx: float, cy: float, cz: float, sx: float, sy: float, sz: float):
    """Axis-aligned box in Godot coords (x right, y up, z south) with +outward winding."""
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
    x0, x1 = cx - hx, cx + hx
    y0, y1 = cy - hy, cy + hy
    z0, z1 = cz - hz, cz + hz
    # Build each face with independent vertices so UVs and flat normals stay crisp.
    faces_spec = [
        # +Y top
        ([(x0, y1, z0), (x0, y1, z1), (x1, y1, z1), (x1, y1, z0)], [(0, 0), (0, sz), (sx, sz), (sx, 0)]),
        # -Y bottom
        ([(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)], [(0, 0), (sx, 0), (sx, sz), (0, sz)]),
        # +Z south front
        ([(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], [(0, 0), (sx, 0), (sx, sy), (0, sy)]),
        # -Z north back
        ([(x1, y0, z0), (x0, y0, z0), (x0, y1, z0), (x1, y1, z0)], [(0, 0), (sx, 0), (sx, sy), (0, sy)]),
        # +X east right
        ([(x1, y0, z1), (x1, y0, z0), (x1, y1, z0), (x1, y1, z1)], [(0, 0), (sz, 0), (sz, sy), (0, sy)]),
        # -X west left
        ([(x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0)], [(0, 0), (sz, 0), (sz, sy), (0, sy)]),
    ]
    verts, faces, uvs = [], [], []
    for pts, q_uvs in faces_spec:
        base = len(verts)
        verts.extend(pts)
        uvs.extend([(u * 0.45, v * 0.45) for (u, v) in q_uvs])
        # Compensate for g2b Z-flip with reversed quad winding so outward normals face out in Godot.
        faces.append((base, base + 3, base + 2, base + 1))
    return verts, faces, uvs


class PartBatch:
    def __init__(self, mat, uv_scale: float = 1.0):
        self.mat = mat
        self.uv_scale = uv_scale
        self.verts = []
        self.faces = []
        self.uvs = []

    def add_box(self, cx: float, cy: float, cz: float, sx: float, sy: float, sz: float):
        v, f, u = box_geom(cx, cy, cz, sx, sy, sz)
        off = len(self.verts)
        self.verts.extend(v)
        self.uvs.extend([(a * self.uv_scale, b * self.uv_scale) for (a, b) in u])
        self.faces.extend([tuple(idx + off for idx in poly) for poly in f])

    def add_quad(self, p0, p1, p2, p3, u0=(0, 0), u1=(1, 0), u2=(1, 1), u3=(0, 1)):
        off = len(self.verts)
        self.verts.extend([p0, p1, p2, p3])
        self.uvs.extend([u0, u1, u2, u3])
        self.faces.append((off, off + 3, off + 2, off + 1))

    def commit(self, scene, parent, name: str):
        if not self.verts:
            return None
        return add_mesh_godot(scene, parent, name, self.verts, self.faces, self.uvs, self.mat, smooth=False)


def build_stage():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    root = bpy.data.objects.new("HallStageRoot", None)
    scene.collection.objects.link(root)

    # Named materials (Godot overrides architectural ones with FieldPropKit.qingshan_pbr)
    m_ground = make_matte_material("Mat_GroundApron", "a99f89", 0.96)
    m_hill = make_matte_material("Mat_Hillside", "536746", 0.95)
    m_stone = make_matte_material("Mat_Stone", "74726c", 0.92)
    m_brick = make_matte_material("Mat_Brick", "9d563c", 0.91)
    m_plaster = make_matte_material("Mat_Plaster", "dfd5bf", 0.94)
    m_concrete = make_matte_material("Mat_Concrete", "b0aba0", 0.92)
    m_terrazzo = make_matte_material("Mat_Terrazzo", "9b968a", 0.88)
    m_roof = make_matte_material("Mat_Roof", "3b3d3e", 0.89)
    m_timber = make_matte_material("Mat_Timber", "5f432b", 0.86)
    m_desk_wood = make_matte_material("Mat_DeskWood", "6e4c30", 0.82)
    m_ledger_cover = make_matte_material("Mat_LedgerCover", "7b251c", 0.86)
    m_inkpad = make_matte_material("Mat_InkpadVermilion", "b82b1d", 0.72)
    m_window_glass = make_matte_material("Mat_WindowPane", "3a4648", 0.45)

    # 1. Ground apron & rolling Qingshan hillsides (heightfield with guaranteed +Y normals)
    xs = [float(x) for x in range(-18, 19, 1)]
    zs = [float(z) for z in range(-18, 15, 1)]
    add_heightfield(scene, root, "HillsideGround", xs, zs, terrain_height, m_hill, uv_scale=0.14)

    apron = PartBatch(m_ground)
    apron.add_box(0.0, -0.02, 5.2, 16.4, 0.06, 10.6)
    apron.commit(scene, root, "CourtyardApron")

    # 2. Old Cultural Hall (faithful to hall.webp: red brick exterior, grey tile gable, concrete porch, stone steps)
    stone = PartBatch(m_stone)
    brick = PartBatch(m_brick)
    plaster = PartBatch(m_plaster)
    concrete = PartBatch(m_concrete)
    terrazzo = PartBatch(m_terrazzo)
    roof = PartBatch(m_roof)
    timber = PartBatch(m_timber)
    desk = PartBatch(m_desk_wood)
    glass = PartBatch(m_window_glass)

    # Hall stone foundation plinth & interior terrazzo floor (y = 0.36)
    stone.add_box(0.0, 0.18, -3.3, 14.6, 0.36, 7.2)
    terrazzo.add_box(0.0, 0.365, -3.3, 13.8, 0.02, 6.4)

    # 3-tier bluestone entrance steps (z: 0.25 -> 1.45, rising y=0 -> y=0.36)
    stone.add_box(0.0, 0.06, 1.25, 4.8, 0.12, 0.44)
    stone.add_box(0.0, 0.18, 0.85, 4.8, 0.12, 0.44)
    stone.add_box(0.0, 0.30, 0.45, 4.8, 0.12, 0.46)

    # Front south red-brick facade (z = 0.15, leaving wide-open doorway x in [-1.6, 1.6], y in [0.36, 2.95])
    # Left front wall & right front wall (split around windows at x=±3.8 and ±5.8)
    for side in (-1.0, 1.0):
        # Pier beside door: |x| in [1.6, 3.0]
        brick.add_box(side * 2.30, 2.23, 0.15, 1.40, 3.74, 0.34)
        # Under-window & over-window spandrel 1: |x| in [3.0, 4.6]
        brick.add_box(side * 3.80, 0.88, 0.15, 1.60, 1.04, 0.34)
        brick.add_box(side * 3.80, 3.45, 0.15, 1.60, 1.30, 0.34)
        # Middle pier: |x| in [4.6, 5.2]
        brick.add_box(side * 4.90, 2.23, 0.15, 0.60, 3.74, 0.34)
        # Under/over window 2: |x| in [5.2, 6.5]
        brick.add_box(side * 5.85, 0.88, 0.15, 1.30, 1.04, 0.34)
        brick.add_box(side * 5.85, 3.45, 0.15, 1.30, 1.30, 0.34)
        # Corner pier: |x| in [6.5, 7.25]
        brick.add_box(side * 6.875, 2.23, 0.15, 0.75, 3.74, 0.34)

        # Window timber frames & mullions
        for wx, ww in ((side * 3.80, 1.56), (side * 5.85, 1.26)):
            timber.add_box(wx, 1.44, 0.15, ww, 0.08, 0.24)
            timber.add_box(wx, 2.78, 0.15, ww, 0.08, 0.24)
            timber.add_box(wx - ww * 0.48, 2.11, 0.15, 0.08, 1.34, 0.24)
            timber.add_box(wx + ww * 0.48, 2.11, 0.15, 0.08, 1.34, 0.24)
            timber.add_box(wx, 2.11, 0.15, 0.05, 1.30, 0.10)
            timber.add_box(wx, 2.11, 0.15, ww - 0.1, 0.05, 0.10)
            glass.add_box(wx, 2.11, 0.15, ww - 0.12, 1.26, 0.03)

    # Header above open doorway
    brick.add_box(0.0, 3.52, 0.15, 3.20, 1.16, 0.34)
    # Doorway timber jambs + wide-open double wooden doors swung inward
    timber.add_box(-1.58, 1.66, 0.15, 0.10, 2.60, 0.38)
    timber.add_box(1.58, 1.66, 0.15, 0.10, 2.60, 0.38)
    timber.add_box(0.0, 2.95, 0.15, 3.26, 0.12, 0.38)
    # Open left door leaf (swung inward against left jamb)
    timber.add_box(-1.50, 1.64, -0.58, 0.08, 2.52, 1.35)
    # Open right door leaf (swung inward against right jamb)
    timber.add_box(1.50, 1.64, -0.58, 0.08, 2.52, 1.35)

    # Side & back brick walls (with warm lime-plaster inner lining)
    brick.add_box(-7.10, 2.23, -3.3, 0.32, 3.74, 6.8)
    brick.add_box(7.10, 2.23, -3.3, 0.32, 3.74, 6.8)
    brick.add_box(0.0, 2.23, -6.75, 14.5, 3.74, 0.34)
    plaster.add_box(-6.90, 2.23, -3.3, 0.08, 3.70, 6.5)
    plaster.add_box(6.90, 2.23, -3.3, 0.08, 3.70, 6.5)
    plaster.add_box(0.0, 2.23, -6.54, 13.8, 3.70, 0.08)
    plaster.add_box(-4.25, 2.23, -0.04, 5.2, 3.70, 0.06)
    plaster.add_box(4.25, 2.23, -0.04, 5.2, 3.70, 0.06)

    # End gable triangles (brick exterior)
    for gx, flip in ((-7.10, True), (7.10, False)):
        v0, v1, v2 = (gx, 4.10, 0.25), (gx, 4.10, -6.85), (gx, 6.25, -3.30)
        pts = [v0, v1, v2, v2] if flip else [v1, v0, v2, v2]
        brick.add_quad(*pts)

    # Pitched dark-tile gable roof (south & north slopes with generous eaves overhang)
    eave_y, ridge_y = 3.96, 6.28
    roof_thick = 0.18
    # South roof slope (z from -3.30 to +0.85)
    roof.add_quad((-7.6, ridge_y, -3.30), (7.6, ridge_y, -3.30), (7.6, eave_y, 0.85), (-7.6, eave_y, 0.85),
                  (0, 0), (8, 0), (8, 4), (0, 4))
    roof.add_quad((-7.6, eave_y - roof_thick, 0.85), (7.6, eave_y - roof_thick, 0.85),
                  (7.6, ridge_y - roof_thick, -3.30), (-7.6, ridge_y - roof_thick, -3.30))
    # North roof slope (z from -3.30 to -7.45)
    roof.add_quad((7.6, ridge_y, -3.30), (-7.6, ridge_y, -3.30), (-7.6, eave_y, -7.45), (7.6, eave_y, -7.45),
                  (0, 0), (8, 0), (8, 4), (0, 4))
    roof.add_quad((7.6, eave_y - roof_thick, -7.45), (-7.6, eave_y - roof_thick, -7.45),
                  (-7.6, ridge_y - roof_thick, -3.30), (7.6, ridge_y - roof_thick, -3.30))
    # Ridge cap & exposed eaves rafter tails
    roof.add_box(0.0, ridge_y + 0.06, -3.30, 15.3, 0.16, 0.28)
    for rx in range(-7, 8):
        timber.add_box(float(rx) * 1.0, eave_y - 0.08, 0.55, 0.09, 0.11, 0.85)
    # Interior tie beams
    for bx in (-4.2, 0.0, 4.2):
        timber.add_box(bx, 4.02, -3.30, 0.18, 0.22, 6.8)

    # Concrete flat entrance porch canopy + 2 columns (faithful to hall.webp!)
    concrete.add_box(0.0, 3.16, 1.20, 5.20, 0.18, 2.05)
    concrete.add_box(-2.32, 1.56, 2.05, 0.26, 3.12, 0.26)
    concrete.add_box(2.32, 1.56, 2.05, 0.26, 3.12, 0.26)
    # White plaster signboard backing parapet above porch
    plaster.add_box(0.0, 3.68, 0.36, 3.30, 0.86, 0.14)

    # 3. Roofed Wooden Noticeboard (宣传栏) right of the porch (x=4.15, z=1.95)
    nb_x, nb_z = 4.15, 1.95
    timber.add_box(nb_x - 0.92, 1.16, nb_z, 0.12, 2.32, 0.12)
    timber.add_box(nb_x + 0.92, 1.16, nb_z, 0.12, 2.32, 0.12)
    timber.add_box(nb_x, 1.48, nb_z, 1.92, 1.16, 0.10)  # backboard
    timber.add_box(nb_x, 2.09, nb_z, 2.04, 0.08, 0.16)
    timber.add_box(nb_x, 0.88, nb_z, 2.04, 0.08, 0.16)
    # Noticeboard tiled mini-roof
    roof.add_quad((nb_x - 1.18, 2.46, nb_z), (nb_x + 1.18, 2.46, nb_z),
                  (nb_x + 1.18, 2.20, nb_z + 0.44), (nb_x - 1.18, 2.20, nb_z + 0.44))
    roof.add_quad((nb_x + 1.18, 2.46, nb_z), (nb_x - 1.18, 2.46, nb_z),
                  (nb_x - 1.18, 2.20, nb_z - 0.44), (nb_x + 1.18, 2.20, nb_z - 0.44))

    # 4. Doorway Public Ledger Table (right inside open doorway, x=0, z=-1.68, floor y=0.36, top y=1.14)
    floor_y = 0.36
    desk_z = -1.68
    # Tabletop (2.56m wide x 1.06m deep, thickness 0.06m, top surface at y=1.14)
    desk.add_box(0.0, 1.11, desk_z, 2.56, 0.06, 1.06)
    # Apron rails & four stout legs
    desk.add_box(0.0, 1.02, desk_z + 0.45, 2.32, 0.11, 0.05)
    desk.add_box(0.0, 1.02, desk_z - 0.45, 2.32, 0.11, 0.05)
    desk.add_box(-1.14, 1.02, desk_z, 0.05, 0.11, 0.86)
    desk.add_box(1.14, 1.02, desk_z, 0.05, 0.11, 0.86)
    for lx in (-1.14, 1.14):
        for lz in (desk_z - 0.44, desk_z + 0.44):
            desk.add_box(lx, floor_y + 0.36, lz, 0.085, 0.72, 0.085)

    # Wooden stool for seated village accountant behind table (x=0.28, z=-2.45)
    timber.add_box(0.28, floor_y + 0.46, -2.45, 0.44, 0.05, 0.34)
    for sx in (-0.16, 0.16):
        for sz in (-0.12, 0.12):
            timber.add_box(0.28 + sx, floor_y + 0.22, -2.45 + sz, 0.05, 0.44, 0.05)

    # Classic wooden village benches inside hall flanks + one beside open doorway
    for bx, bz in ((-3.5, -2.1), (3.6, -2.1), (-3.2, -4.3), (3.2, -4.3)):
        timber.add_box(bx, floor_y + 0.45, bz, 1.85, 0.06, 0.30)
        timber.add_box(bx - 0.72, floor_y + 0.22, bz, 0.08, 0.44, 0.26)
        timber.add_box(bx + 0.72, floor_y + 0.22, bz, 0.08, 0.44, 0.26)

    # Physical red-bound ledger cover base sitting on right side of desk (top y=1.165)
    ledger_cover = PartBatch(m_ledger_cover)
    ledger_cover.add_box(0.56, 1.152, desk_z - 0.02, 0.76, 0.024, 0.54)
    ledger_cover.commit(scene, root, "LedgerCoverBase")

    # Round/square ceramic vermilion inkpad resting beside seal (x=1.08, z=-1.46)
    desk.add_box(1.08, 1.156, desk_z + 0.22, 0.13, 0.032, 0.13)
    inkpad = PartBatch(m_inkpad)
    inkpad.add_box(1.08, 1.174, desk_z + 0.22, 0.095, 0.008, 0.095)
    inkpad.commit(scene, root, "InkpadVermilion")

    # Commit architectural batches
    stone.commit(scene, root, "HallStone")
    brick.commit(scene, root, "HallBrick")
    plaster.commit(scene, root, "HallPlaster")
    concrete.commit(scene, root, "HallConcrete")
    terrazzo.commit(scene, root, "HallTerrazzo")
    roof.commit(scene, root, "HallRoof")
    timber.commit(scene, root, "HallTimber")
    desk.commit(scene, root, "HallDeskWood")
    glass.commit(scene, root, "HallWindows")

    # 5. Authentic Moso bamboo grove on left & rear Qingshan hillside via common/botany.py
    mat_culm = make_matte_material("BambooCulm", "5b7042", 0.74)
    mat_node = make_matte_material("BambooNode", "3c4b2b", 0.80)
    mat_leaf_a = make_matte_material("BambooLeafA", "4a6539", 0.82, double_sided=True)
    mat_leaf_b = make_matte_material("BambooLeafB", "5e7845", 0.84, double_sided=True)
    foliage = FoliageBatch()
    rng = random.Random(201509)
    bamboo_spots = [
        (-9.4, 2.8), (-10.6, 1.2), (-9.8, -0.5), (-11.2, -2.0), (-9.5, -3.8),
        (-10.8, -5.6), (-8.8, -7.8), (-6.2, -9.2), (-3.0, -9.8), (1.2, -9.6),
        (5.2, -9.2), (8.6, -7.4), (9.6, -4.0), (10.4, -1.2), (9.8, 1.8), (11.2, 3.6),
    ]
    for bx, bz in bamboo_spots:
        for _ in range(2):
            jx = bx + rng.uniform(-0.9, 0.9)
            jz = bz + rng.uniform(-0.9, 0.9)
            foliage.add_moso_bamboo(rng, jx, terrain_height(jx, jz) - 0.08, jz, mat_culm, mat_node, [mat_leaf_a, mat_leaf_b])
    foliage.commit(scene, root, prefix="Bamboo_")

    OUT_GLB.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(OUT_GLB),
        export_format="GLB",
        export_yup=True,
        export_materials="EXPORT",
    )
    print(f"Exported Hall Stage GLB: {OUT_GLB} ({OUT_GLB.stat().st_size / 1024:.1f} KiB)", flush=True)


if __name__ == "__main__":
    build_stage()

"""Build the walkable 3D Qingshan mini-world level for Task 3 (fund_charter) in Blender 5.2.
Includes:
1. Upper Terrace (z = -19..-2m, y = 1.60m):
   - Open-front 3-bay Zhejiang mountain farmhouse (敞厅堂屋, y=1.68m) with Eight-Immortals Table,
     benches, east side cabinet, west porch firewood & chopping stump, curved grey-tile roof.
   - West Moso bamboo slope & bamboo tool shed (竹棚) with wooden crate for herbicide clue.
   - East courtyard wall, bamboo drying rack, ceramic water vat & stone washstand for water notice clue.
2. Connecting Village Footpath & Creek (z = -2..+10m):
   - Stone steps ramp, murky-green mountain creek, weathered stone-slab bridge (青石板桥).
3. Lower Village Plaza (z = +10..+25m, y = 0.00m):
   - Flagstone square, stone balustrade, wooden village notice board (村口公告栏),
     majestic 10m gnarled Old Camphor Tree (百年老樟树), and stone-cedar covenant table (立契石桌).

Coordinate mapping (Blender export_yup=True -> Godot):
  Godot (xg, yg, zg)  <==>  Blender (xg, -zg, yg)
"""

import math
from pathlib import Path
import random

import bpy
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from landscape import dress

OUT_PATH = (
    Path(__file__).resolve().parents[3]
    / "game/tasks/fund_charter/assets/models/bamboo_courtyard_world.glb"
)
OUT_PATH.parent.mkdir(parents=True, exist_ok=True)


def g2b(xg: float, yg: float, zg: float):
    return (xg, -zg, yg)


def rot_y_godot_to_blender(yaw_rad: float):
    # Rotating around +Y in Godot corresponds to rotating around +Z in Blender
    return (0.0, 0.0, yaw_rad)


def terrain_y(xg: float, zg: float) -> float:
    """Base natural hillside + flattened upper courtyard, path, creek bed, and lower plaza."""
    # Creek channel centered at zg = 4.2
    creek_dist = abs(zg - 4.2)
    # Base terrace profile along zg
    if zg <= -2.0:
        base = 1.60
        # Rise into lush mountain bamboo hillside behind house (zg < -18.5) and west (xg < -9.5) and east (xg > 10.5)
        back_rise = max(0.0, (-18.5 - zg) * 0.42)
        west_rise = max(0.0, (-9.5 - xg) * 0.36)
        east_rise = max(0.0, (xg - 10.5) * 0.28)
        y = base + back_rise + west_rise + east_rise
    elif zg < 10.0:
        t = (zg - (-2.0)) / 12.0
        # Smooth slope outside path
        base = 1.60 * (1.0 - t)
        west_rise = max(0.0, (-9.5 - xg) * 0.32)
        east_rise = max(0.0, (xg - 10.5) * 0.25)
        y = base + west_rise + east_rise
        # Carve creek bed where bridge isn't covering
        if creek_dist < 2.1:
            dip = (1.0 - (creek_dist / 2.1) ** 2) * 1.15
            # Keep path embankment slightly firmer right at bridge abutments
            y -= dip
    else:
        base = 0.0
        # Gentle drop south of z=24.5 for scenic valley overlook, rise on far flanks
        south_drop = max(0.0, (zg - 24.5) * 0.28)
        west_rise = max(0.0, (-12.5 - xg) * 0.26)
        east_rise = max(0.0, (xg - 12.5) * 0.24)
        y = base - south_drop + west_rise + east_rise
    return y


def make_mat(
    name: str, hex_col: str, rough: float = 0.88, metal: float = 0.0, alpha: float = 1.0
):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    srgb = [int(hex_col[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = [v / 12.92 if v < 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in srgb]
    bsdf.inputs["Base Color"].default_value = (*lin, alpha)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = "BLEND"
    return mat


def add_mesh_godot(scene, parent, name: str, verts_g, faces, uvs, mat, smooth=True):
    verts_b = [g2b(x, y, z) for (x, y, z) in verts_g]
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts_b, [], faces)
    me.update()
    if uvs:
        uv_layer = me.uv_layers.new(name="UVMap")
        for poly in me.polygons:
            if smooth:
                poly.use_smooth = True
            for li in poly.loop_indices:
                vi = me.loops[li].vertex_index
                uv_layer.data[li].uv = uvs[vi]
    else:
        for poly in me.polygons:
            poly.use_smooth = smooth
    me.materials.append(mat)
    obj = bpy.data.objects.new(name, me)
    scene.collection.objects.link(obj)
    obj.parent = parent
    return obj


def add_box_g(
    scene,
    parent,
    name: str,
    size_g,
    center_g,
    mat,
    yaw_rad=0.0,
    tilt_x=0.0,
    bevel=0.0,
    uv_scale=0.5,
):
    """Box specified in Godot coords: size_g=(sx, sy, sz), center_g=(xg, yg, zg)."""
    bpy.ops.mesh.primitive_cube_add(
        size=1.0, location=g2b(*center_g), rotation=(tilt_x, 0.0, yaw_rad)
    )
    obj = bpy.context.object
    obj.name = name
    obj.parent = parent
    # In Blender: X = sx, Y = sz, Z = sy
    sx, sy, sz = size_g
    for v in obj.data.vertices:
        v.co.x *= sx
        v.co.y *= sz
        v.co.z *= sy
    # Scale UVs proportionally to world meters for crisp tiling textures in Godot
    if obj.data.uv_layers:
        uv_layer = obj.data.uv_layers.active
        for polygon in obj.data.polygons:
            axis = max(range(3), key=lambda i: abs(polygon.normal[i]))
            for li in polygon.loop_indices:
                v = obj.data.vertices[obj.data.loops[li].vertex_index].co
                uv = [(v.y, v.z), (v.x, v.z), (v.x, v.y)][axis]
                uv_layer.data[li].uv = tuple(coord * uv_scale for coord in uv)
    obj.data.materials.append(mat)
    if bevel > 0.0:
        b = obj.modifiers.new("Bevel", "BEVEL")
        b.width = bevel
        b.segments = 2
    return obj


def add_cyl_g(
    scene,
    parent,
    name: str,
    r1,
    r2,
    height,
    center_g,
    mat,
    rot_b=(0.0, 0.0, 0.0),
    verts=16,
):
    bpy.ops.mesh.primitive_cone_add(
        vertices=verts,
        radius1=r1,
        radius2=r2,
        depth=height,
        location=g2b(*center_g),
        rotation=rot_b,
    )
    obj = bpy.context.object
    obj.name = name
    obj.parent = parent
    for p in obj.data.polygons:
        p.use_smooth = True
    obj.data.materials.append(mat)
    return obj


def add_ico_g(
    scene, parent, name: str, radius, center_g, mat, scale_g=(1.0, 1.0, 1.0), subdiv=2
):
    bpy.ops.mesh.primitive_ico_sphere_add(
        subdivisions=subdiv, radius=radius, location=g2b(*center_g)
    )
    obj = bpy.context.object
    obj.name = name
    obj.parent = parent
    obj.scale = (scale_g[0], scale_g[2], scale_g[1])
    for p in obj.data.polygons:
        p.use_smooth = True
    obj.data.materials.append(mat)
    return obj


def build_grid_patch(
    scene, parent, name: str, x0, x1, z0, z1, nx, nz, y_fn, mat, uv_tile=3.2
):
    verts, uvs, faces = [], [], []
    for j in range(nz + 1):
        vz = j / nz
        zg = z0 + vz * (z1 - z0)
        for i in range(nx + 1):
            vx = i / nx
            xg = x0 + vx * (x1 - x0)
            yg = y_fn(xg, zg)
            verts.append((xg, yg, zg))
            uvs.append((xg / uv_tile, zg / uv_tile))
    for j in range(nz):
        for i in range(nx):
            a = j * (nx + 1) + i
            # Winding so normal points +Y in Godot (+Z in Blender: X_b x Y_b -> since Y_b = -zg,
            # increasing i is +X_b, increasing j is -Y_b, so (a, a+nx+1, a+nx+2, a+1) has +Z_b normal!)
            faces.append((a, a + nx + 1, a + nx + 2, a + 1))
    return add_mesh_godot(scene, parent, name, verts, faces, uvs, mat, smooth=True)


def build_pitched_roof(
    scene,
    parent,
    name: str,
    cx,
    y_eave,
    cz,
    width_x,
    depth_z,
    ridge_h,
    mat_tile,
    mat_timber,
):
    """Traditional pitched Chinese rural tile roof with ridge beam and eaves."""
    hw = width_x * 0.5
    hd = depth_z * 0.5
    # Two roof slopes (front +Z and back -Z) with subtle upward curve near eaves
    nx, nz = 12, 8
    for side in (-1, 1):
        verts, uvs, faces = [], [], []
        for j in range(nz + 1):
            t = j / nz  # 0 at ridge, 1 at eave
            zg = cz + side * t * hd
            sag = -0.09 * math.sin(t * math.pi)
            yg = y_eave + ridge_h * (1.0 - t) + sag
            for i in range(nx + 1):
                u = i / nx
                xg = cx - hw + u * width_x
                verts.append((xg, yg, zg))
                uvs.append((xg / 1.6, t * 2.2))
        for j in range(nz):
            for i in range(nx):
                a = j * (nx + 1) + i
                if side == 1:
                    faces.append((a, a + nx + 1, a + nx + 2, a + 1))
                else:
                    faces.append((a, a + 1, a + nx + 2, a + nx + 1))
        add_mesh_godot(
            scene,
            parent,
            f"{name}_Slope_{side}",
            verts,
            faces,
            uvs,
            mat_tile,
            smooth=True,
        )
    # Dark grey roof ridge cap
    add_box_g(
        scene,
        parent,
        f"{name}_Ridge",
        (width_x + 0.16, 0.22, 0.26),
        (cx, y_eave + ridge_h + 0.06, cz),
        mat_tile,
        bevel=0.02,
    )
    # Timber purlins under eaves
    for side in (-1, 1):
        add_box_g(
            scene,
            parent,
            f"{name}_Purlin_{side}",
            (width_x - 0.1, 0.12, 0.12),
            (cx, y_eave - 0.04, cz + side * (hd - 0.15)),
            mat_timber,
        )


def build_gable_triangle(
    scene, parent, name: str, xg, y_base, cz, depth_z, ridge_h, mat
):
    hd = depth_z * 0.5
    verts = [
        (xg, y_base, cz - hd),
        (xg, y_base, cz + hd),
        (xg, y_base + ridge_h, cz),
    ]
    uvs = [(0.0, 0.0), (depth_z / 2.5, 0.0), (depth_z / 5.0, ridge_h / 2.5)]
    # Both-sided or outward normal
    faces = [(0, 1, 2), (0, 2, 1)]
    add_mesh_godot(scene, parent, name, verts, faces, uvs, mat, smooth=False)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    root = bpy.data.objects.new("BambooCourtyardWorld", None)
    scene.collection.objects.link(root)

    # Named materials (mapped to authentic Qingshan PBR textures in Godot!)
    m_forest = make_mat("MatForestFloor", "5e6548", 0.95)
    m_earth = make_mat("MatEarth", "8c7b65", 0.94)
    m_paving = make_mat("MatPaving", "8f8b82", 0.88)
    m_stone_block = make_mat("MatStoneBlock", "74736c", 0.90)
    m_footpath = make_mat("MatFootpath", "9a8c78", 0.92)
    m_plaster = make_mat("MatPlaster", "dfd8c8", 0.92)
    m_brick = make_mat("MatBrick", "7c5c4b", 0.90)
    m_timber = make_mat("MatTimber", "4d3828", 0.78)
    m_roof = make_mat("MatRoof", "47494c", 0.84)
    m_bark = make_mat("MatBark", "524538", 0.92)
    m_bamboo_culm = make_mat("MatBambooCulm", "5b7844", 0.62)
    m_withered = make_mat("MatWitheredGrass", "9c884c", 0.95)
    m_water = make_mat("MatCreekWater", "495c52", 0.18, alpha=0.84)
    m_ceramic = make_mat("MatCeramicVat", "4f3b2f", 0.45)
    m_scroll_paper = make_mat("MatWallPaper", "e6dcc2", 0.94)
    m_cinnabar = make_mat("MatNoticeRed", "983829", 0.88)
    m_hills = make_mat("MatDistantHills", "5a6d63", 0.96)

    # 1. Surrounding Qingshan Hillside Terrain Mesh (-34..+34 x -30..+36)
    build_grid_patch(
        scene,
        root,
        "HillsideTerrain",
        -34.0,
        34.0,
        -30.0,
        36.0,
        56,
        56,
        terrain_y,
        m_forest,
        uv_tile=4.0,
    )

    # Distant scenic mountain silhouettes ringing the horizon for true open-world depth
    rng = random.Random(201504)
    for layer, (radius, crest, ridge_mat) in enumerate(
        [
            (59, 13, m_hills),
            (83, 20, make_mat("FarTeaRidge", "728279")),
            (117, 30, make_mat("MistRidge", "899991")),
        ]
    ):
        points, faces = [], []
        for k in range(145):
            a = math.tau * (k % 144) / 144
            hill = (
                crest
                + 3.8 * math.sin(3 * a + layer * 0.8)
                + 2.7 * math.cos(5 * a + layer)
                + 1.2 * math.sin(13 * a)
            )
            for step, lift in (
                (-0.29, -5),
                (-0.10, hill * 0.57),
                (0.03, hill),
                (0.13, hill * 0.82),
            ):
                r = radius * (1 + step + 0.04 * math.cos(a * 5 + layer))
                points.append((r * math.cos(a), lift, r * math.sin(a)))
            if k:
                for m in range(3):
                    j = (k - 1) * 4 + m
                    faces.append((j, j + 4, j + 5, j + 1))
        add_mesh_godot(scene, root, "Ridge_%d" % layer, points, faces, [], ridge_mat)

    # The slope continues into the inhabited valley behind the meeting place.
    for i, (x, z, width, depth) in enumerate(
        [(-14, 33, 6.6, 4.4), (-4, 36, 5.2, 4.6), (8, 32, 7, 4.3), (16, 36, 5.9, 4.5)]
    ):
        floor = terrain_y(x, z)
        height = 3.15 if i % 2 else 3.55
        db = depth * 0.5
        add_box_g(
            scene,
            root,
            f"ValleyCottage{i}",
            (width, height, depth),
            (x, floor + height * 0.5, z),
            m_plaster,
        )
        for offset in (-width * 0.29, width * 0.26):
            add_box_g(
                scene,
                root,
                "Shutter",
                (1.0, 0.87, 0.08),
                (x + offset, floor + 1.65, z - db - 0.03),
                m_timber,
            )
        add_box_g(
            scene,
            root,
            "RearDoor",
            (0.81, 1.91, 0.09),
            (x - 0.26, floor + 0.955, z - db - 0.04),
            m_timber,
        )
        build_pitched_roof(
            scene,
            root,
            f"ValleyGreyRoof{i}",
            x,
            floor + height,
            z,
            width + 0.74,
            depth + 0.68,
            0.97,
            m_roof,
            m_timber,
        )
    # 2. Upper Terrace Paved Courtyard & Earthen Yard (z = -18.6..-2.0, y = 1.61m)
    build_grid_patch(
        scene,
        root,
        "WangCourtyardPaving",
        -7.2,
        8.2,
        -12.4,
        -2.1,
        14,
        10,
        lambda x, z: 1.615,
        m_paving,
        uv_tile=2.6,
    )
    build_grid_patch(
        scene,
        root,
        "WangSideEarth",
        -10.0,
        10.2,
        -18.6,
        -2.0,
        16,
        12,
        lambda x, z: 1.605,
        m_earth,
        uv_tile=3.2,
    )
    # Herbicide-scorched yellow grass patch right beside the bamboo shed!
    build_grid_patch(
        scene,
        root,
        "ScorchedGrassPatch",
        -9.6,
        -6.6,
        -10.8,
        -7.6,
        6,
        6,
        lambda x, z: 1.618,
        m_withered,
        uv_tile=2.0,
    )

    # Retaining dry-stone wall along the south edge of Wang's upper terrace (z = -2.0), leaving gate gap at x = -2.1..+2.1
    add_box_g(
        scene,
        root,
        "TerraceRetainingWest",
        (8.4, 1.45, 0.55),
        (-6.3, 0.92, -2.0),
        m_stone_block,
        bevel=0.03,
    )
    add_box_g(
        scene,
        root,
        "TerraceRetainingEast",
        (8.4, 1.45, 0.55),
        (6.3, 0.92, -2.0),
        m_stone_block,
        bevel=0.03,
    )
    # Low courtyard brick/stone walls & open stone gate pillars
    add_box_g(
        scene,
        root,
        "CourtyardWallWest",
        (5.2, 0.95, 0.34),
        (-4.7, 2.08, -2.0),
        m_brick,
        bevel=0.02,
    )
    add_box_g(
        scene,
        root,
        "CourtyardWallEast",
        (5.6, 0.95, 0.34),
        (4.9, 2.08, -2.0),
        m_brick,
        bevel=0.02,
    )
    add_box_g(
        scene,
        root,
        "CourtyardWallRightSide",
        (0.34, 1.10, 10.6),
        (7.8, 2.15, -7.2),
        m_brick,
        bevel=0.02,
    )
    for gx in (-2.05, 2.05):
        add_box_g(
            scene,
            root,
            f"GatePillar_{gx:.1f}",
            (0.48, 1.55, 0.48),
            (gx, 2.38, -2.0),
            m_stone_block,
            bevel=0.025,
        )
        add_box_g(
            scene,
            root,
            f"GateCap_{gx:.1f}",
            (0.60, 0.14, 0.60),
            (gx, 3.20, -2.0),
            m_roof,
            bevel=0.02,
        )

    # 3. Wang Family 3-Bay Open-Front Zhejiang Farmhouse (王家三开间敞厅老屋)
    # Plinth: x in [-5.4, +5.4], z in [-18.2, -12.4], top y = 1.68
    hy = 1.68
    add_box_g(
        scene,
        root,
        "HouseStonePlinth",
        (11.0, 0.24, 6.0),
        (0.0, 1.56, -15.3),
        m_stone_block,
        bevel=0.02,
    )
    build_grid_patch(
        scene,
        root,
        "HouseHallFloor",
        -5.3,
        5.3,
        -18.1,
        -12.4,
        10,
        6,
        lambda x, z: hy + 0.005,
        m_paving,
        uv_tile=2.2,
    )

    wall_h = 3.25
    wall_cy = hy + wall_h * 0.5
    # Back wall (solid whitewashed plaster)
    add_box_g(
        scene,
        root,
        "HouseBackWall",
        (10.6, wall_h, 0.26),
        (0.0, wall_cy, -18.05),
        m_plaster,
    )
    add_box_g(
        scene,
        root,
        "HouseBackWainscot",
        (10.5, 0.95, 0.30),
        (0.0, hy + 0.48, -18.03),
        m_timber,
    )
    # West & East gable walls + pitched gable triangles
    for sx, sname in ((-5.2, "West"), (5.2, "East")):
        add_box_g(
            scene,
            root,
            f"HouseWall_{sname}",
            (0.26, wall_h, 5.6),
            (sx, wall_cy, -15.3),
            m_plaster,
        )
        build_gable_triangle(
            scene,
            root,
            f"HouseGable_{sname}",
            sx,
            hy + wall_h,
            -15.3,
            5.8,
            1.55,
            m_plaster,
        )
    # Front side-bay partial walls (leaving a generous 4.6m wide open 敞厅 entrance in the center x in [-2.3, +2.3]!)
    for sx, sname in ((-3.8, "FrontLeft"), (3.8, "FrontRight")):
        # Lower brick/plaster apron + upper lattice window opening!
        add_box_g(
            scene,
            root,
            f"{sname}_Lower",
            (2.6, 1.05, 0.24),
            (sx, hy + 0.525, -12.55),
            m_plaster,
        )
        add_box_g(
            scene,
            root,
            f"{sname}_Upper",
            (2.6, 0.72, 0.24),
            (sx, hy + wall_h - 0.36, -12.55),
            m_plaster,
        )
        # Wooden window frame mullions so player can see right into the side bays too!
        for wx in (-0.85, -0.28, 0.28, 0.85):
            add_box_g(
                scene,
                root,
                f"{sname}_Mullion_{wx:.2f}",
                (0.06, 1.48, 0.08),
                (sx + wx, hy + 1.79, -12.55),
                m_timber,
            )
        add_box_g(
            scene,
            root,
            f"{sname}_Sill",
            (2.64, 0.08, 0.30),
            (sx, hy + 1.06, -12.55),
            m_timber,
        )

    # Dark timber structural columns & crossbeams
    for px in (-5.15, -2.30, 2.30, 5.15):
        for pz in (-12.55, -18.0):
            add_cyl_g(
                scene,
                root,
                f"HousePost_{px:.1f}_{pz:.1f}",
                0.13,
                0.12,
                wall_h,
                (px, wall_cy, pz),
                m_timber,
                verts=14,
            )
    add_box_g(
        scene,
        root,
        "FrontMainBeam",
        (10.8, 0.22, 0.24),
        (0.0, hy + wall_h - 0.10, -12.55),
        m_timber,
        bevel=0.015,
    )
    # Folded wooden lattice doors flanking the open central hall
    for sx in (-2.12, 2.12):
        add_box_g(
            scene,
            root,
            f"OpenDoorLeaf_{sx:.1f}",
            (0.52, 2.75, 0.07),
            (sx, hy + 1.38, -12.78),
            m_timber,
            yaw_rad=(0.35 if sx < 0 else -0.35),
            bevel=0.01,
        )

    # Traditional pitched grey-tile roof with generous overhang eaves
    build_pitched_roof(
        scene,
        root,
        "MainHouseRoof",
        0.0,
        hy + wall_h,
        -15.3,
        11.6,
        6.9,
        1.58,
        m_roof,
        m_timber,
    )

    # Interior 堂屋 furnishings:
    # Ancestral wall scroll on back wall
    add_box_g(
        scene,
        root,
        "CenterScrollBacking",
        (1.35, 1.85, 0.03),
        (0.0, hy + 2.05, -17.88),
        m_scroll_paper,
    )
    add_box_g(
        scene,
        root,
        "CenterScrollTopBar",
        (1.48, 0.06, 0.06),
        (0.0, hy + 2.98, -17.87),
        m_timber,
    )
    add_box_g(
        scene,
        root,
        "CenterScrollBotBar",
        (1.48, 0.06, 0.06),
        (0.0, hy + 1.12, -17.87),
        m_timber,
    )
    for side in (-0.88, 0.88):
        add_box_g(
            scene,
            root,
            f"Couplet_{side:.2f}",
            (0.26, 1.65, 0.025),
            (side, hy + 1.98, -17.88),
            m_cinnabar,
        )

    # Eight-Immortals Table (八仙桌) in center of 堂屋: center (0.0, hy, -15.2), tabletop y = hy + 0.78 = 2.46m
    tx, tz = 0.0, -15.2
    add_box_g(
        scene,
        root,
        "EightImmortalsTop",
        (1.32, 0.07, 1.32),
        (tx, hy + 0.745, tz),
        m_timber,
        bevel=0.012,
    )
    add_box_g(
        scene,
        root,
        "EightImmortalsApron",
        (1.16, 0.14, 1.16),
        (tx, hy + 0.64, tz),
        m_timber,
    )
    for lx in (-0.56, 0.56):
        for lz in (-0.56, 0.56):
            add_box_g(
                scene,
                root,
                f"TableLeg_{lx:.2f}_{lz:.2f}",
                (0.08, 0.74, 0.08),
                (tx + lx, hy + 0.37, tz + lz),
                m_timber,
                bevel=0.008,
            )
    # Two wooden benches (条凳) beside the Eight-Immortals Table
    for bx in (-0.92, 0.92):
        add_box_g(
            scene,
            root,
            f"HallBench_{bx:.2f}",
            (0.30, 0.05, 1.08),
            (bx, hy + 0.45, tz),
            m_timber,
            bevel=0.008,
        )
        for bz in (-0.42, 0.42):
            add_box_g(
                scene,
                root,
                f"HallBenchLeg_{bx:.2f}_{bz:.2f}",
                (0.24, 0.44, 0.06),
                (bx, hy + 0.22, tz + bz),
                m_timber,
            )

    # East window weathered wooden side cabinet (老木柜 for Clue 4 Tuition Slip: top y = hy + 0.78 = 2.46m)
    cx_cab, cz_cab = 3.35, -14.2
    add_box_g(
        scene,
        root,
        "EastSideCabinet",
        (1.35, 0.78, 0.62),
        (cx_cab, hy + 0.39, cz_cab),
        m_timber,
        bevel=0.015,
    )

    # West Porch Eaves Firewood & Chopping Stump (for Clue 2 Billhook & Vest: top y = 1.60 + 0.58 = 2.18m)
    add_cyl_g(
        scene,
        root,
        "WestChoppingStump",
        0.36,
        0.33,
        0.58,
        (-6.0, 1.60 + 0.29, -12.6),
        m_bark,
        verts=16,
    )
    for fi in range(6):
        add_cyl_g(
            scene,
            root,
            f"Firewood_{fi}",
            0.09,
            0.08,
            0.85,
            (-5.7 + (fi % 3) * 0.19, 1.60 + 0.10 + (fi // 3) * 0.16, -14.2),
            m_bark,
            rot_b=(0.0, math.pi * 0.5, 0.1),
            verts=10,
        )

    # West Bamboo Tool Shed (竹棚 at x=-8.2, z=-9.2, ground y=1.60m, crate top y = 1.60 + 0.56 = 2.16m)
    sx_shed, sz_shed = -8.2, -9.2
    for px in (-1.2, 1.2):
        for pz in (-1.0, 1.0):
            h_post = 2.35 if pz > 0 else 2.65
            add_cyl_g(
                scene,
                root,
                f"ShedPole_{px:.1f}_{pz:.1f}",
                0.06,
                0.055,
                h_post,
                (sx_shed + px, 1.60 + h_post * 0.5, sz_shed + pz),
                m_bamboo_culm,
                verts=10,
            )
    add_box_g(
        scene,
        root,
        "ShedRoof",
        (2.8, 0.08, 2.4),
        (sx_shed, 1.60 + 2.52, sz_shed),
        m_timber,
        tilt_x=0.13,
        bevel=0.01,
    )
    add_box_g(
        scene,
        root,
        "ShedCrate",
        (0.96, 0.56, 0.72),
        (sx_shed, 1.60 + 0.28, sz_shed),
        m_timber,
        yaw_rad=0.18,
        bevel=0.012,
    )

    # East Courtyard Water Vat & Stone Washstand (水缸角 at x=+6.2, z=-8.6, stand top y = 1.60 + 0.68 = 2.28m)
    add_cyl_g(
        scene,
        root,
        "WaterVat",
        0.44,
        0.56,
        0.86,
        (6.5, 1.60 + 0.43, -9.8),
        m_ceramic,
        verts=20,
    )
    add_cyl_g(
        scene,
        root,
        "VatWater",
        0.48,
        0.48,
        0.04,
        (6.5, 1.60 + 0.78, -9.8),
        m_water,
        verts=18,
    )
    add_box_g(
        scene,
        root,
        "StoneWashstand",
        (0.95, 0.68, 0.68),
        (6.1, 1.60 + 0.34, -8.5),
        m_stone_block,
        yaw_rad=-0.15,
        bevel=0.02,
    )
    # Bamboo shoot drying rack in courtyard (晒笋架)
    add_cyl_g(
        scene,
        root,
        "DryingTray",
        0.68,
        0.72,
        0.08,
        (4.8, 1.60 + 0.76, -5.8),
        m_earth,
        verts=20,
    )
    for rleg in (-0.45, 0.45):
        add_cyl_g(
            scene,
            root,
            f"RackLeg_{rleg:.2f}",
            0.04,
            0.04,
            0.78,
            (4.8 + rleg, 1.60 + 0.39, -5.8),
            m_bamboo_culm,
            verts=8,
        )

    # 4. Connecting Stone Steps, Creek & Stone-Slab Bridge (z = -2.0..+10.0)
    # Stone steps from z = -2.0 (y=1.60) down to z = +2.2 (y=0.76)
    num_steps = 8
    for si in range(num_steps):
        t0 = si / num_steps
        t1 = (si + 1) / num_steps
        sz = -2.0 + (t0 + t1) * 0.5 * 4.2
        sy = 1.60 - t1 * (1.60 - 0.76)
        add_box_g(
            scene,
            root,
            f"StoneStep_{si}",
            (2.9, 0.22, 0.58),
            (0.0, sy - 0.09, sz),
            m_stone_block,
            bevel=0.02,
        )

    # Flowing Mountain Creek Water Ribbon across z ~ 4.2
    build_grid_patch(
        scene,
        root,
        "MountainCreekWater",
        -28.0,
        28.0,
        2.7,
        5.7,
        28,
        4,
        lambda x, z: 0.16 + 0.03 * math.sin(x * 0.25),
        m_water,
        uv_tile=2.5,
    )
    # Creek bank boulders
    for bi, bx in enumerate((-7.5, -4.2, -2.4, 2.5, 4.8, 8.2, -5.5, 6.1)):
        bz = 2.9 if bi % 2 == 0 else 5.5
        add_ico_g(
            scene,
            root,
            f"CreekRock_{bi}",
            0.48,
            (bx, 0.22, bz),
            m_stone_block,
            scale_g=(1.3, 0.65, 1.0),
            subdiv=1,
        )

    # Weathered Stone-Slab Bridge (青石板小桥: z = 2.1..6.3, x = -1.55..+1.55)
    add_box_g(
        scene,
        root,
        "BridgeAbutmentNorth",
        (3.2, 0.95, 0.65),
        (0.0, 0.32, 2.3),
        m_stone_block,
        bevel=0.02,
    )
    add_box_g(
        scene,
        root,
        "BridgeAbutmentSouth",
        (3.2, 0.95, 0.65),
        (0.0, 0.32, 6.1),
        m_stone_block,
        bevel=0.02,
    )
    for slab_i, sx in enumerate((-0.95, 0.0, 0.95)):
        add_box_g(
            scene,
            root,
            f"BridgeSlab_{slab_i}",
            (0.88, 0.18, 4.35),
            (sx, 0.72, 4.2),
            m_paving,
            bevel=0.02,
        )
    for curb_x in (-1.48, 1.48):
        add_box_g(
            scene,
            root,
            f"BridgeCurb_{curb_x:.2f}",
            (0.18, 0.22, 4.2),
            (curb_x, 0.88, 4.2),
            m_stone_block,
            bevel=0.015,
        )

    # Lower footpath ramp from z = 6.2 (y=0.76) down to z = 10.0 (y=0.00)
    build_grid_patch(
        scene,
        root,
        "LowerFootpathRamp",
        -1.65,
        1.65,
        6.15,
        10.1,
        4,
        8,
        lambda x, z: max(0.01, 0.76 * (1.0 - (z - 6.15) / 3.85)),
        m_footpath,
        uv_tile=2.2,
    )

    # 5. Lower Village Entrance Plaza & Ancient Camphor Tree (z = +10.0..+24.2, y = 0.00m)
    build_grid_patch(
        scene,
        root,
        "CamphorPlazaPaving",
        -11.5,
        11.5,
        10.0,
        24.0,
        18,
        14,
        lambda x, z: 0.012,
        m_paving,
        uv_tile=2.8,
    )
    # Stone overlook parapet along southern edge (z = 24.0)
    add_box_g(
        scene,
        root,
        "PlazaSouthCurb",
        (22.0, 0.42, 0.45),
        (0.0, 0.21, 24.0),
        m_stone_block,
        bevel=0.025,
    )
    for px in range(-10, 11, 4):
        add_box_g(
            scene,
            root,
            f"PlazaBollard_{px}",
            (0.36, 0.72, 0.36),
            (float(px), 0.36, 24.0),
            m_stone_block,
            bevel=0.02,
        )

    # Village Bulletin Pavilion (村口老陈核算公告栏 at x = -5.8, z = +13.6)
    bx_nb, bz_nb = -5.8, 13.6
    for npx in (-1.05, 1.05):
        add_cyl_g(
            scene,
            root,
            f"BoardPost_{npx:.2f}",
            0.09,
            0.085,
            2.35,
            (bx_nb + npx, 1.175, bz_nb),
            m_timber,
            verts=12,
        )
    add_box_g(
        scene,
        root,
        "BoardPanel",
        (1.96, 1.12, 0.10),
        (bx_nb, 1.48, bz_nb),
        m_timber,
        yaw_rad=0.22,
        bevel=0.01,
    )
    add_box_g(
        scene,
        root,
        "BoardPaperA",
        (0.76, 0.82, 0.02),
        (bx_nb - 0.44, 1.48, bz_nb + 0.06),
        m_scroll_paper,
        yaw_rad=0.22,
    )
    add_box_g(
        scene,
        root,
        "BoardPaperB",
        (0.72, 0.78, 0.02),
        (bx_nb + 0.46, 1.48, bz_nb - 0.14),
        m_cinnabar,
        yaw_rad=0.22,
    )
    build_pitched_roof(
        scene, root, "BoardRoof", bx_nb, 2.32, bz_nb, 2.55, 1.15, 0.42, m_roof, m_timber
    )

    # Majestic Ancient Camphor Tree (村口百年老樟树 at x = +4.2, z = +19.2)
    tx_tr, tz_tr = 4.2, 19.2
    # Circular stone tree-ring bench around trunk
    add_cyl_g(
        scene,
        root,
        "CamphorStoneRing",
        2.05,
        2.15,
        0.44,
        (tx_tr, 0.22, tz_tr),
        m_stone_block,
        verts=24,
    )
    add_cyl_g(
        scene,
        root,
        "CamphorEarthBed",
        1.78,
        1.78,
        0.47,
        (tx_tr, 0.235, tz_tr),
        m_earth,
        verts=22,
    )
    # Fluted trunk tapering into the spreading crown. Bark UVs follow the grain.
    verts, faces, uv = [], [], []
    n = 22
    for j, (y, r, dx, dz) in enumerate(
        (
            (0.32, 1.04, 0, 0),
            (0.65, 0.93, 0.02, -0.02),
            (1.4, 0.76, -0.02, 0.04),
            (2.7, 0.68, 0.09, 0.02),
            (4.1, 0.52, 0.03, -0.13),
            (5.0, 0.33, -0.14, 0.02),
        )
    ):
        for k in range(n + 1):
            a = k * math.tau / n
            radius = r * (
                1 + 0.13 * math.sin(5 * a + y * 0.34) + 0.055 * math.cos(8 * a)
            )
            verts.append(
                (
                    tx_tr + dx + radius * math.cos(a),
                    y,
                    tz_tr + dz + radius * math.sin(a),
                )
            )
            uv.append((3 * k / n, y * 0.43))
            if j and k:
                q = (j - 1) * (n + 1) + k - 1
                faces.append((q, q + n + 1, q + n + 2, q + 1))
    add_mesh_godot(scene, root, "OldCamphorTrunk", verts, faces, uv, m_bark)
    # Weathered Stone & Cedar Covenant Table under Old Camphor Tree (center x = 0.0, z = +17.2, top y = 0.78m)
    add_box_g(
        scene,
        root,
        "CovenantTableTop",
        (1.86, 0.09, 1.12),
        (0.0, 0.735, 17.2),
        m_timber,
        bevel=0.015,
    )
    for sx in (-0.65, 0.65):
        add_box_g(
            scene,
            root,
            f"CovenantSupport_{sx:.2f}",
            (0.24, 0.70, 0.86),
            (sx, 0.35, 17.2),
            m_stone_block,
            bevel=0.02,
        )
    # Stone stools around plaza
    for st_i, (stx, stz) in enumerate(((-2.8, 18.8), (-2.4, 15.6), (2.2, 14.8))):
        add_cyl_g(
            scene,
            root,
            f"StoneStool_{st_i}",
            0.26,
            0.24,
            0.44,
            (stx, 0.22, stz),
            m_stone_block,
            verts=14,
        )

    # 6. Lush Moso Bamboo Groves (毛竹林坡: 58 tall culms flanking the upper slope, shed, creek & path!)
    bamboo_zones = []
    # Behind & west of farmhouse
    for _ in range(28):
        bx = rng.uniform(-16.5, -7.8)
        bz = rng.uniform(-22.0, -2.5)
        if abs(bx - (-8.2)) < 2.1 and abs(bz - (-9.2)) < 1.9:
            continue
        bamboo_zones.append((bx, bz))
    # North bamboo ridge behind farmhouse
    for _ in range(16):
        bx = rng.uniform(-8.0, 11.5)
        bz = rng.uniform(-24.5, -19.0)
        bamboo_zones.append((bx, bz))
    # East bamboo grove & along creek slope
    for _ in range(16):
        bx = rng.uniform(8.8, 16.0) if rng.random() < 0.6 else rng.uniform(-14.0, -4.5)
        bz = rng.uniform(-14.0, 9.5)
        if abs(bz - 4.2) < 1.8:
            continue
        bamboo_zones.append((bx, bz))

    for bi, (bx, bz) in enumerate(bamboo_zones):
        by = terrain_y(bx, bz)
        bh = rng.uniform(6.2, 9.4)
        lean_x = rng.uniform(-0.07, 0.07)
        lean_y = rng.uniform(-0.07, 0.07)
        add_cyl_g(
            scene,
            root,
            f"BambooCulm_{bi}",
            0.085,
            0.045,
            bh,
            (bx, by + bh * 0.48, bz),
            m_bamboo_culm,
            rot_b=(lean_x, lean_y, 0.0),
            verts=8,
        )
    bpy.context.view_layer.update()
    dress(
        scene, root, bpy.data.materials, terrain_y, add_mesh_godot, make_mat, add_box_g
    )

    bpy.ops.export_scene.gltf(
        filepath=str(OUT_PATH),
        export_format="GLB",
        export_apply=True,
        export_yup=True,
        export_image_format="AUTO",
    )
    print("Exported mini-world level:", OUT_PATH, "size:", OUT_PATH.stat().st_size)


if __name__ == "__main__":
    main()

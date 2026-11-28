"""Bake the sculpted north bamboo hillside & lanceolate Moso bamboo grove for Task 02
(reservoir_sample), matching the botanical & terrain quality of fund_charter/landscape.py.

Usage:
  blender --background --python tools/qingshan/reservoir_sample/build_bamboo_bank.py

Coordinate mapping (Blender export_yup=True -> Godot):
  Godot (xg, yg, zg)  <==>  Blender (xg, -zg, yg)
"""

from collections import defaultdict
import math
from pathlib import Path
import random
import sys

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[3]
OUT_GLB = ROOT / "game/tasks/reservoir_sample/assets/bamboo_grove.glb"


def g2b(xg: float, yg: float, zg: float) -> tuple[float, float, float]:
    return (xg, -zg, yg)


def smoothstep(edge0: float, edge1: float, x: float) -> float:
    t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def hill_height(x: float, z: float) -> float:
    """Organic undulating bamboo slope rising gently behind the flat shore terrace.
    Carves a natural valley along the north creek (x = 6.75) so the flowing stream
    runs cleanly between mossy embankments without box intersections.
    """
    # Flat shore terrace occupies z > -4.6; slope rises smoothly northward for z < -4.4
    rise_t = smoothstep(-4.4, -18.5, z)
    base_h = rise_t * 5.2 + max(0.0, (-18.5 - z) * 0.28)

    # Gentle west flank rise behind the tea pavilion (x < -9.2, z < -1.5)
    west_t = smoothstep(-8.8, -22.0, x) * smoothstep(1.2, -4.5, z)
    base_h += west_t * 2.4

    # Gentle east flank rise beyond creek (x > 11.5, z < -1.5)
    east_t = smoothstep(11.5, 26.0, x) * smoothstep(1.2, -4.5, z)
    base_h += east_t * 2.2

    # Natural organic terrain undulation
    undul = (
        0.34 * math.sin(x * 0.19 + 0.6) * math.cos(z * 0.22 - 0.3)
        + 0.18 * math.sin(x * 0.43 - z * 0.37)
    ) * smoothstep(-4.2, -7.2, z)

    h = base_h + undul

    # Carve natural creek valley centered at x = 6.75 (matching world_builder.gd upper_creek)
    creek_dx = abs(x - 6.75)
    if creek_dx < 4.4:
        valley_w = 1.0 - smoothstep(1.35, 4.4, creek_dx)
        # Match upper_creek slope (y ≈ 0.0 at z = -2.2 rising to ~1.8m at z = -14.5)
        creek_bed = max(-0.22, (-2.6 - z) * 0.162 - 0.18)
        h = h * (1.0 - valley_w) + creek_bed * valley_w

    # Keep the shore transition neatly tucked just below y = 0.0 at z >= -4.3 so there is no step
    shore_blend = smoothstep(-4.1, -5.8, z)
    return -0.14 * (1.0 - shore_blend) + h * shore_blend


class Batch:
    """One indexed mesh per material for culms, twigs, folded bamboo leaves, and sedges."""

    def __init__(self):
        self.parts = defaultdict(lambda: ([], []))

    def face(self, mat, points):
        verts, faces = self.parts[mat]
        start = len(verts)
        verts.extend(points)
        faces.append(tuple(range(start, len(verts))))

    def twig(self, mat, a, b, r0: float, r1: float, sides: int = 6):
        a, b = Vector(a), Vector(b)
        diff = b - a
        if diff.length < 1e-5:
            return
        axis = diff.normalized()
        u = axis.orthogonal().normalized()
        v = axis.cross(u)
        rings = []
        for center, radius in ((a, r0), (b, r1)):
            rings.append(
                [
                    center
                    + radius
                    * (
                        u * math.cos(i * math.tau / sides)
                        + v * math.sin(i * math.tau / sides)
                    )
                    for i in range(sides)
                ]
            )
        for i in range(sides):
            j = (i + 1) % sides
            self.face(mat, [rings[0][i], rings[0][j], rings[1][j], rings[1][i]])

    def leaf(self, mat, at, along, width: float):
        at, along = Vector(at), Vector(along)
        horiz = Vector((-along.z, 0.0, along.x))
        if horiz.length < 1e-5:
            horiz = Vector((1.0, 0.0, 0.0))
        side = horiz.normalized() * width
        mid = at + along * 0.44
        fold = mid + Vector((0.0, width * 0.34, 0.0))
        self.face(mat, [at, mid + side, at + along, fold])
        self.face(mat, [at, fold, at + along, mid - side])


def make_mat(name: str, hex_col: str, rough: float = 0.90):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    srgb = [int(hex_col[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = [v / 12.92 if v < 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in srgb]
    bsdf.inputs["Base Color"].default_value = (*lin, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = 0.0
    return mat


def add_mesh_godot(scene, parent, name: str, verts_g, faces, uvs, mat, smooth: bool = False):
    verts_b = [g2b(x, y, z) for (x, y, z) in verts_g]
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts_b, [], faces)
    me.update()
    for poly in me.polygons:
        poly.use_smooth = smooth
    if uvs:
        uv_layer = me.uv_layers.new(name="UVMap")
        for poly in me.polygons:
            for li in poly.loop_indices:
                vi = me.loops[li].vertex_index
                uv_layer.data[li].uv = uvs[vi]
    me.materials.append(mat)
    obj = bpy.data.objects.new(name, me)
    scene.collection.objects.link(obj)
    obj.parent = parent
    return obj


def build_hillside(scene, root, mat_hill):
    """Smooth subdivided hillside terrain behind the flat north shore terrace."""
    xs = [-34.0 + i * 1.45 for i in range(51)]  # -34 .. +38.5
    zs = [-23.5 + j * 0.96 for j in range(21)]  # -23.5 .. -4.3
    nx, nz = len(xs), len(zs)
    verts = []
    uvs = []
    for z in zs:
        for x in xs:
            y = hill_height(x, z)
            verts.append((x, y, z))
            uvs.append((x * 0.25, z * 0.25))
    faces = []
    for j in range(nz - 1):
        for i in range(nx - 1):
            a = j * nx + i
            b = a + 1
            c = a + nx + 1
            d = a + nx
            # Reverse quad winding because g2b(x, y, z) = (x, -z, y) flips handedness
            # so hillside normals point upward (+Y in Godot).
            faces.append((a, d, c, b))
    mat_hill.use_backface_culling = False
    add_mesh_godot(scene, root, "NorthBambooHillside", verts, faces, uvs, mat_hill, smooth=True)


def add_bamboo_culm(batch: Batch, rng: random.Random, x: float, z: float, mat_culm, mat_node, greens):
    """Segmented Moso bamboo culm with internode rings, fine twigs and folded lanceolate leaves."""
    base_y = hill_height(x, z) - 0.12 if z < -4.6 else -0.08
    h = rng.uniform(5.8, 9.4)
    lean_x = rng.uniform(-0.42, 0.42)
    lean_z = rng.uniform(-0.36, 0.36)

    segs = 11
    prev = Vector((x, base_y, z))
    r_base = rng.uniform(0.056, 0.072)
    r_tip = rng.uniform(0.018, 0.028)
    pts = [prev]
    for s in range(1, segs + 1):
        t = s / segs
        # Gentle arching curve near the top of the culm
        bend = t * t
        cur = Vector((x + lean_x * bend, base_y + h * t, z + lean_z * bend))
        r0 = r_base * (1.0 - (s - 1) / segs * 0.65)
        r1 = r_base * (1.0 - t * 0.65)
        batch.twig(mat_culm, prev, cur, r0, r1, sides=7)
        # Raised bamboo internode ring
        if 1 <= s <= segs - 1:
            nr = r1 * 1.13
            batch.twig(mat_node, cur - Vector((0, 0.012, 0)), cur + Vector((0, 0.016, 0)), nr, nr, sides=7)
        pts.append(cur)
        prev = cur

    # Branching leaf sprays on upper 55% of culm (matches fund_charter/landscape.py silhouette!)
    spray_count = rng.randint(7, 10)
    for _ in range(spray_count):
        t = rng.uniform(0.42, 0.96)
        idx = min(segs - 1, int(t * segs))
        frac = t * segs - idx
        start = pts[idx].lerp(pts[idx + 1], frac)
        ang = rng.random() * math.tau
        length = rng.uniform(0.74, 1.65)
        end = start + Vector((math.cos(ang) * length, rng.uniform(0.18, 0.62), math.sin(ang) * length))
        batch.twig(mat_culm, start, end, 0.017, 0.005, sides=4)
        for k in range(2, 7):
            mid = start.lerp(end, k / 7.0)
            for sign in (-1, 1):
                turn = ang + sign * rng.uniform(0.40, 1.28)
                for offset in (-0.22, 0.26):
                    phi = turn + offset
                    batch.leaf(
                        rng.choice(greens),
                        mid,
                        (
                            math.cos(phi) * rng.uniform(0.36, 0.48),
                            rng.uniform(-0.18, 0.05),
                            math.sin(phi) * rng.uniform(0.36, 0.48),
                        ),
                        rng.uniform(0.033, 0.055),
                    )


def build_all():
    OUT_GLB.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene

    root = bpy.data.objects.new("BambooGroveRoot", None)
    scene.collection.objects.link(root)

    mat_hill = make_mat("MatBambooHill", "606a52", 0.96)
    mat_culm = make_mat("MatBambooCulm", "5e6d4b", 0.84)
    mat_node = make_mat("MatBambooNode", "798462", 0.86)
    mat_bark = make_mat("MatHillBark", "5a5143", 0.92)
    greens = [
        make_mat(f"BambooLeaf_{i}", c, 0.90)
        for i, c in enumerate(
            ["435342", "5a6a4d", "6f7c54", "7f8b5b", "4c634b", "53633e"]
        )
    ]

    build_hillside(scene, root, mat_hill)

    rng = random.Random(20150412)
    batch = Batch()

    # Keep the tea pavilion, walking shore, and north creek channel completely clear.
    # Clusters frame the west pavilion flank, north bamboo backdrop, and east creek hill.
    zones = [
        ((-18.5, -6.8), (-15.5, -5.6), 19),   # Behind tea pavilion (north-west)
        ((-14.2, -7.6), (-5.2, -1.6), 10),    # West of tea pavilion (soft framing)
        ((-6.2, 4.1), (-16.2, -6.4), 17),     # North ridge between pavilion & creek
        ((9.3, 22.5), (-15.8, -4.4), 19),     # East creek bamboo hillside
        ((10.8, 17.5), (-4.4, -1.6), 6),      # East shore bamboo edge
    ]
    placed = []
    for (x0, x1), (z0, z1), count in zones:
        attempts = 0
        made = 0
        while made < count and attempts < count * 8:
            attempts += 1
            bx = rng.uniform(x0, x1)
            bz = rng.uniform(z0, z1)
            # Keep minimum spacing so culms look natural and well-distributed
            if any((bx - px) ** 2 + (bz - pz) ** 2 < 0.85 ** 2 for px, pz in placed):
                continue
            placed.append((bx, bz))
            add_bamboo_culm(batch, rng, bx, bz, mat_culm, mat_node, greens)
            made += 1

    # Soft wooded canopy crowns along the upper crest (z in [-23, -15.5]) blending into far ridges.
    for i in range(28):
        x = rng.uniform(-28.0, 30.0)
        z = rng.uniform(-22.5, -15.2)
        if abs(x - 6.75) < 2.2:
            continue
        h = rng.uniform(2.6, 5.2)
        base = Vector((x, hill_height(x, z) - 0.1, z))
        batch.twig(mat_bark, base, base + Vector((0.1, h * 0.82, 0.0)), 0.11, 0.045, sides=6)
        for n in range(4):
            theta = n * math.tau / 4 + rng.uniform(-0.5, 0.5)
            r = rng.uniform(0.75, 1.35)
            crown = base + Vector((math.cos(theta) * 0.85, h * (0.82 + 0.14 * rng.random()), math.sin(theta) * 0.85))
            sides = 8
            rim = [
                crown + Vector((math.cos(math.tau * k / sides) * r, rng.uniform(-0.22, 0.06), math.sin(math.tau * k / sides) * r))
                for k in range(sides)
            ]
            cap = crown + Vector((0.05, r * 0.72, -0.06))
            upper = [crown + (pt - crown) * 0.74 + Vector((0.06, 0.50 * r, 0.0)) for pt in rim]
            lower = [crown + (pt - crown) * 0.72 - Vector((0.0, 0.44 * r, 0.04)) for pt in rim]
            shade = greens[(i + n) % len(greens)]
            for k in range(sides):
                nxt = (k + 1) % sides
                batch.face(shade, [upper[k], cap, upper[nxt]])
                batch.face(shade, [rim[k], upper[k], upper[nxt], rim[nxt]])
                batch.face(shade, [lower[k], rim[k], rim[nxt], lower[nxt]])

    # Wild hillside sedge & fern tufts along the bank foot and creek ravine edges.
    for _ in range(360):
        x = rng.uniform(-16.0, 19.0)
        z = rng.uniform(-13.5, -3.8)
        if abs(x - 6.75) < 1.35:
            continue
        if -6.6 < x < -0.6 and z > -4.6:
            continue
        y = hill_height(x, z) + 0.02 if z < -4.5 else 0.01
        for _blade in range(5):
            ang = rng.random() * math.tau
            batch.leaf(
                rng.choice(greens),
                (x, y, z),
                (math.cos(ang) * 0.17, rng.uniform(0.18, 0.46), math.sin(ang) * 0.17),
                0.028,
            )

    for mat, (verts, faces) in batch.parts.items():
        mat.use_backface_culling = False
        add_mesh_godot(scene, root, "Detail_" + mat.name, verts, faces, None, mat, smooth=False)

    bpy.ops.export_scene.gltf(
        filepath=str(OUT_GLB),
        export_format="GLB",
        export_yup=True,
    )
    print(f"Exported {OUT_GLB} with {len(placed)} bamboo culms", flush=True)


if __name__ == "__main__":
    build_all()

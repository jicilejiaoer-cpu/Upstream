"""Shared Qingshan botanical & terrain mesh helpers for Blender 5.2 GLB baking.

Encapsulates the Godot <-> Blender handedness conversion (g2b), upward-facing
heightfield quad winding, segmented Moso bamboo culms with internode rings,
and folded lanceolate bamboo leaves matching fund_charter/landscape.py.
"""

from collections import defaultdict
import math
import random


def g2b(xg: float, yg: float, zg: float) -> tuple[float, float, float]:
    """Convert Godot (X right, Y up, Z south) to Blender (X right, Y north, Z up)."""
    return (xg, -zg, yg)


def smoothstep(edge0: float, edge1: float, x: float) -> float:
    t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def make_matte_material(name: str, hex_col: str, rough: float = 0.90, double_sided: bool = False):
    import bpy

    mat = bpy.data.materials.new(name)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    srgb = [int(hex_col[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = [v / 12.92 if v < 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in srgb]
    bsdf.inputs["Base Color"].default_value = (*lin, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = 0.0
    if double_sided:
        mat.use_backface_culling = False
    return mat


def add_mesh_godot(scene, parent, name: str, verts_g, faces, uvs, mat, smooth: bool = False):
    import bpy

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


def add_heightfield(scene, parent, name: str, xs: list[float], zs: list[float], height_fn, mat, uv_scale: float = 0.25):
    """Build a smooth ground/hillside heightfield with guaranteed upward (+Y) Godot normals."""
    nx, nz = len(xs), len(zs)
    verts = []
    uvs = []
    for z in zs:
        for x in xs:
            verts.append((x, float(height_fn(x, z)), z))
            uvs.append((x * uv_scale, z * uv_scale))
    faces = []
    for j in range(nz - 1):
        for i in range(nx - 1):
            a = j * nx + i
            b = a + 1
            c = a + nx + 1
            d = a + nx
            # Winding (a, d, c, b) compensates for g2b's Z-flip so normals face +Y up.
            faces.append((a, d, c, b))
    mat.use_backface_culling = False
    return add_mesh_godot(scene, parent, name, verts, faces, uvs, mat, smooth=True)


class FoliageBatch:
    """Packs segmented culms, internode rings, twigs, and folded leaves into one mesh per material."""

    def __init__(self):
        self.parts = defaultdict(lambda: ([], []))

    def face(self, mat, points):
        verts, faces = self.parts[mat]
        start = len(verts)
        verts.extend(points)
        faces.append(tuple(range(start, len(verts))))

    def twig(self, mat, a, b, r0: float, r1: float, sides: int = 6):
        from mathutils import Vector

        va, vb = Vector(a), Vector(b)
        diff = vb - va
        if diff.length < 1e-5:
            return
        axis = diff.normalized()
        u = axis.orthogonal().normalized()
        v = axis.cross(u)
        rings = [
            [
                center + radius * (u * math.cos(i * math.tau / sides) + v * math.sin(i * math.tau / sides))
                for i in range(sides)
            ]
            for center, radius in ((va, r0), (vb, r1))
        ]
        for i in range(sides):
            j = (i + 1) % sides
            self.face(mat, [rings[0][i], rings[0][j], rings[1][j], rings[1][i]])

    def leaf(self, mat, at, along, width: float):
        from mathutils import Vector

        va, valong = Vector(at), Vector(along)
        horiz = Vector((-valong.z, 0.0, valong.x))
        if horiz.length < 1e-5:
            horiz = Vector((1.0, 0.0, 0.0))
        side = horiz.normalized() * width
        mid = va + valong * 0.44
        fold = mid + Vector((0.0, width * 0.34, 0.0))
        self.face(mat, [va, mid + side, va + valong, fold])
        self.face(mat, [va, fold, va + valong, mid - side])

    def add_moso_bamboo(self, rng: random.Random, x: float, base_y: float, z: float, mat_culm, mat_node, leaf_mats):
        from mathutils import Vector

        h = rng.uniform(5.8, 9.2)
        lean_x = rng.uniform(-0.40, 0.40)
        lean_z = rng.uniform(-0.35, 0.35)
        segs = 10
        prev = Vector((x, base_y, z))
        r_base = rng.uniform(0.055, 0.070)
        pts = [prev]
        for s in range(1, segs + 1):
            t = s / segs
            cur = Vector((x + lean_x * t * t, base_y + h * t, z + lean_z * t * t))
            r0 = r_base * (1.0 - (s - 1) / segs * 0.65)
            r1 = r_base * (1.0 - t * 0.65)
            self.twig(mat_culm, prev, cur, r0, r1, sides=7)
            if 1 <= s <= segs - 1:
                nr = r1 * 1.13
                self.twig(mat_node, cur - Vector((0, 0.012, 0)), cur + Vector((0, 0.016, 0)), nr, nr, sides=7)
            pts.append(cur)
            prev = cur

        for _ in range(rng.randint(7, 10)):
            t = rng.uniform(0.42, 0.96)
            idx = min(segs - 1, int(t * segs))
            start = pts[idx].lerp(pts[idx + 1], t * segs - idx)
            ang = rng.random() * math.tau
            length = rng.uniform(0.72, 1.60)
            end = start + Vector((math.cos(ang) * length, rng.uniform(0.18, 0.60), math.sin(ang) * length))
            self.twig(mat_culm, start, end, 0.016, 0.005, sides=4)
            for k in range(2, 7):
                mid = start.lerp(end, k / 7.0)
                for sign in (-1, 1):
                    turn = ang + sign * rng.uniform(0.40, 1.25)
                    for offset in (-0.22, 0.26):
                        phi = turn + offset
                        self.leaf(
                            rng.choice(leaf_mats),
                            mid,
                            (math.cos(phi) * rng.uniform(0.36, 0.48), rng.uniform(-0.18, 0.05), math.sin(phi) * rng.uniform(0.36, 0.48)),
                            rng.uniform(0.032, 0.054),
                        )

    def commit(self, scene, parent, prefix: str = "Detail_"):
        for mat, (verts, faces) in self.parts.items():
            mat.use_backface_culling = False
            add_mesh_godot(scene, parent, prefix + mat.name, verts, faces, None, mat, smooth=False)

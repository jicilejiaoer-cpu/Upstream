"""Layered geometry for the Wang farm. Coordinates are in metres, Y up."""

from collections import defaultdict
import math
import random

from mathutils import Vector


class Batch:
    """One indexed mesh per material, including all the small leaves and twigs."""

    def __init__(self):
        self.parts = defaultdict(lambda: ([], []))

    def face(self, mat, points):
        verts, faces = self.parts[mat]
        start = len(verts)
        verts.extend(points)
        faces.append(tuple(range(start, len(verts))))

    def twig(self, mat, a, b, r0, r1, sides=5):
        a, b = Vector(a), Vector(b)
        axis = (b - a).normalized()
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

    def leaf(self, mat, at, along, width):
        at, along = Vector(at), Vector(along)
        side = Vector((-along.z, 0, along.x)).normalized() * width
        mid = at + along * 0.44
        fold = mid + Vector((0, width * 0.35, 0))
        self.face(mat, [at, mid + side, at + along, fold])
        self.face(mat, [at, fold, at + along, mid - side])


def dress(scene, root, materials, terrain_y, make_mesh, make_mat, box):
    rng = random.Random(196811)
    batch = Batch()
    green = [
        make_mat("Leaf_%s" % i, c)
        for i, c in enumerate(
            ["435342", "607051", "758157", "85905f", "4f664f", "54643e"]
        )
    ]
    clay = [
        make_mat("Kiln_%s" % i, c)
        for i, c in enumerate(["555956", "656660", "575a59", "6c6a60", "515651"])
    ]
    wicker = make_mat("SplitBamboo", "968054")
    culm = materials["MatBambooCulm"]
    bark = materials["MatBark"]
    timber = materials["MatTimber"]

    # Hollow tile mouths along the eaves and staggered overlap along each channel.
    for cx, y, cz, width, half_depth, rise in (
        (0, 4.93, -15.3, 11.6, 3.45, 1.58),
        (-5.8, 2.32, 13.6, 2.55, 0.575, 0.42),
    ):
        count = round(width / 0.20)
        for i in range(count):
            x = cx + (i + 0.5) * width / count - width * 0.5
            for side in [-1, 1]:
                steps = max(2, round(half_depth / 0.285))
                for k in range(steps):
                    t0, t1 = k / steps, (k + 1) / steps + 0.012
                    m = rng.choice(clay)
                    for j in range(5):
                        pts = []
                        for t, angle in [(t0, j), (t0, j + 1), (t1, j + 1), (t1, j)]:
                            a = math.pi * angle / 5
                            pts.append(
                                (
                                    x + 0.054 * math.cos(a),
                                    y
                                    + rise * (1 - t)
                                    - 0.09 * math.sin(math.pi * t)
                                    + 0.016
                                    + 0.052 * math.sin(a)
                                    + (0.012 if t == t1 else 0),
                                    cz + side * t * half_depth,
                                )
                            )
                        batch.face(m, pts if side == 1 else list(reversed(pts)))

    # Lattice joinery, braces, cabinet ironwork, worn farm sieves.
    for cx in (-3.8, 3.8):
        for yy in (2.83, 3.09, 3.78, 4.07):
            box(
                scene,
                root,
                "WindowRail",
                (2.60, 0.045, 0.085),
                (cx, yy, -12.49),
                timber,
            )
        for dx in (-1.09, -0.82, -0.55, -0.28, 0, 0.28, 0.55, 0.82, 1.09):
            for yy in (2.96, 3.93):
                for sign in (-1, 1):
                    batch.twig(
                        timber,
                        (cx + dx, yy - 0.12, -12.43),
                        (cx + dx + sign * 0.12, yy, -12.43),
                        0.012,
                        0.012,
                    )
                    batch.twig(
                        timber,
                        (cx + dx + sign * 0.12, yy, -12.43),
                        (cx + dx, yy + 0.12, -12.43),
                        0.012,
                        0.012,
                    )
    for x in [-5.15, -2.3, 2.3, 5.15]:
        for side in (-1, 1):
            batch.twig(
                timber,
                (x, 4.35, -12.55),
                (x + side * 0.58, 4.80, -12.55),
                0.055,
                0.05,
                6,
            )
    for x, y, z, r in [
        (-3.85, 2.48, -17.73, 0.48),
        (2.98, 2.94, -17.72, 0.55),
        (4.37, 3.12, -17.70, 0.37),
        (-4.6, 2.34, -12.36, 0.49),
    ]:
        for radius in [r, r * 0.93, r * 0.78, r * 0.6]:
            for j in range(40):
                a, b = j * math.tau / 40, (j + 1) * math.tau / 40
                batch.twig(
                    wicker,
                    (x + math.cos(a) * radius, y + math.sin(a) * radius, z),
                    (x + math.cos(b) * radius, y + math.sin(b) * radius, z),
                    0.012,
                    0.012,
                    4,
                )
        for j in range(-11, 12):
            dx = r * j / 12
            dy = math.sqrt(r * r - dx * dx)
            for swap in [False, True]:
                a, b = ((dx, -dy), (dx, dy)) if not swap else ((-dy, dx), (dy, dx))
                batch.twig(
                    wicker,
                    (x + a[0], y + a[1], z + 0.005 * swap),
                    (x + b[0], y + b[1], z + 0.005 * swap),
                    0.006,
                    0.006,
                    4,
                )

    # A working house has electricity and everyday objects still in use.
    porcelain = make_mat("UtilityPorcelain", "c5c5b8")
    wire = make_mat("RubberSheath", "393c38")
    straw = make_mat("BroomStraw", "9b8663")
    enamel = make_mat("EnamelMug", "bec1ae")
    cobalt = make_mat("EnamelRim", "394e60")
    for x in (-4.9, 4.95):
        batch.twig(porcelain, (x, 4.34, -12.37), (x, 4.45, -12.34), 0.042, 0.044, 10)
    prev = (-4.9, 4.41, -12.33)
    for k in range(1, 21):
        t = k / 20
        cur = (-4.9 + 9.85 * t, 4.41 - 0.18 * math.sin(math.pi * t), -12.33)
        batch.twig(wire, prev, cur, 0.009, 0.009)
        prev = cur
    # A hand-bound yard broom leans against the outer jamb.
    batch.twig(culm, (-2.85, 1.83, -12.27), (-2.60, 3.19, -12.47), 0.022, 0.017, 8)
    for _ in range(92):
        x = -2.85 + rng.uniform(-0.16, 0.16)
        batch.twig(
            straw,
            (x, 1.69 + rng.uniform(0, 0.045), -12.24 + rng.uniform(-0.05, 0.05)),
            (-2.84 + rng.uniform(-0.028, 0.028), 2.09, -12.29),
            0.009,
            0.006,
            4,
        )
    for i in range(3):
        batch.twig(
            wire,
            (-2.84, 2.025 + i * 0.018, -12.29),
            (-2.84, 2.036 + i * 0.018, -12.29),
            0.046,
            0.046,
            9,
        )
    # The rim and handle remain readable against the east windowsill.
    cup = Vector((3.72, 2.78, -12.45))
    batch.twig(enamel, cup, cup + Vector((0, 0.12, 0)), 0.048, 0.056, 16)
    batch.twig(
        cobalt,
        cup + Vector((0, 0.114, 0)),
        cup + Vector((0, 0.123, 0)),
        0.056,
        0.056,
        18,
    )
    prev = cup + Vector((0.05, 0.099, 0))
    for i in range(1, 12):
        a = math.pi * i / 11
        cur = cup + Vector((0.05 + 0.035 * math.sin(a), 0.066 + 0.033 * math.cos(a), 0))
        batch.twig(enamel, prev, cur, 0.007, 0.007)
        prev = cur

    # Bamboo culms have nodes, branching sprays and clusters of folded lanceolate leaves.
    for obj in list(root.children):
        if not obj.name.startswith("BambooCulm_"):
            continue
        x, z, h = obj.location.x, -obj.location.y, obj.dimensions.z
        base = obj.location.z - h * 0.48
        for j in range(2, 14):
            y = base + h * j / 15
            batch.twig(
                culm,
                (x, y, z),
                (x, y + 0.029, z),
                0.079 - j * 0.002,
                0.08 - j * 0.002,
                7,
            )
        for j in range(13):
            a = rng.random() * math.tau
            y = base + h * rng.uniform(0.47, 0.97)
            length = rng.uniform(0.65, 1.75)
            start = Vector((x, y, z))
            end = start + Vector(
                (math.cos(a) * length, rng.uniform(0.23, 0.72), math.sin(a) * length)
            )
            batch.twig(culm, start, end, 0.024, 0.006)
            for k in range(2, 9):
                for sign in (-1, 1):
                    turn = a + sign * rng.uniform(0.42, 1.32)
                    mid = start.lerp(end, k / 9)
                    for offset in (-0.25, 0.30):
                        phi = turn + offset
                        batch.leaf(
                            rng.choice(green),
                            mid,
                            (
                                math.cos(phi) * 0.39,
                                rng.uniform(-0.18, 0.06),
                                math.sin(phi) * 0.39,
                            ),
                            rng.uniform(0.027, 0.049),
                        )

    # Branching camphor; the silhouette is built from sprays with sky showing through.
    for k in range(8):
        a = k * math.tau / 8 + rng.uniform(-0.14, 0.14)

        def root_at(distance, y):
            return Vector(
                (4.2 + math.cos(a) * distance, y, 19.2 + math.sin(a) * distance)
            )

        batch.twig(bark, root_at(0.45, 1.27), root_at(0.92, 0.68), 0.34, 0.21, 9)
        batch.twig(bark, root_at(0.92, 0.68), root_at(1.38, 0.51), 0.21, 0.11, 9)
        batch.twig(bark, root_at(1.38, 0.51), root_at(1.78, 0.46), 0.11, 0.018, 8)
    for limb in range(16):
        a = limb * math.tau / 16 + rng.uniform(-0.19, 0.19)
        start = Vector((4.2, 3.0 + rng.random() * 1.9, 19.2))
        reach = rng.uniform(2.9, 5.3)
        tip = start + Vector(
            (math.cos(a) * reach, rng.uniform(1.8, 3.4), math.sin(a) * reach)
        )
        elbow = start.lerp(tip, 0.45) + Vector((0.15, 0.54, 0.12))
        batch.twig(bark, start, elbow, 0.27, 0.16, 8)
        batch.twig(bark, elbow, tip, 0.16, 0.06, 7)
        for j in range(8):
            at = elbow.lerp(tip, j / 8)
            phi = a + rng.uniform(-1.65, 1.65)
            end = at + Vector(
                (math.cos(phi) * 1.4, rng.uniform(0.30, 1.05), math.sin(phi) * 1.4)
            )
            batch.twig(bark, at, end, 0.064, 0.012)
            for _ in range(46):
                t = rng.random()
                p = at.lerp(end, t) + Vector(
                    (rng.gauss(0, 0.35), rng.gauss(0, 0.22), rng.gauss(0, 0.34))
                )
                th = rng.random() * math.tau
                batch.leaf(
                    rng.choice(green),
                    p,
                    (
                        math.cos(th) * 0.39,
                        rng.uniform(-0.17, 0.12),
                        math.sin(th) * 0.39,
                    ),
                    rng.uniform(0.066, 0.105),
                )

    # Patchy sedges in the unpaved margins beside the creek and the hillside.
    for _ in range(780):
        x = rng.uniform(-16, 16)
        z = rng.uniform(-24, 22)
        if abs(x) < 3 or (abs(x) < 10 and z < -0.8) or (abs(x) < 11 and z > 10):
            continue
        y = terrain_y(x, z) + 0.018
        for _ in range(6):
            ang = rng.random() * math.tau
            batch.leaf(
                rng.choice(green),
                (x, y, z),
                (math.cos(ang) * 0.16, rng.uniform(0.17, 0.5), math.sin(ang) * 0.16),
                0.026,
            )

    # Uneven stands on the near ridges give the valley a wooded middle distance.
    for i in range(175):
        x = rng.uniform(-33, 33)
        z = rng.uniform(-30, 36)
        if abs(x) < 13 and -23 < z < 26:
            continue
        if z > 26 and abs(x) < 20 and rng.random() < 0.55:
            continue
        h = rng.uniform(2.1, 5.4)
        base = Vector((x, terrain_y(x, z), z))
        batch.twig(bark, base, base + Vector((0.12, h * 0.84, 0)), 0.105, 0.04)
        for n in range(5):
            theta = n * math.tau / 5 + rng.uniform(-0.55, 0.55)
            r = rng.uniform(0.56, 1.20)
            crown = base + Vector(
                (
                    math.cos(theta) * 0.78,
                    h * (0.83 + 0.15 * rng.random()),
                    math.sin(theta) * 0.78,
                )
            )
            sides = 9
            rim = []
            for k in range(sides):
                ang = math.tau * k / sides
                rim.append(
                    crown
                    + Vector(
                        (math.cos(ang) * r, rng.uniform(-0.25, 0.06), math.sin(ang) * r)
                    )
                )
            cap = crown + Vector((0.06, r * 0.77, -0.09))
            upper = [
                crown + (point - crown) * 0.74 + Vector((0.08, 0.54 * r, 0))
                for point in rim
            ]
            lower = [
                crown + (point - crown) * 0.71 - Vector((0, 0.48 * r, 0.05))
                for point in rim
            ]
            shade = green[(i + n) % len(green)]
            for k in range(sides):
                nxt = (k + 1) % sides
                batch.face(shade, [upper[k], cap, upper[nxt]])
                batch.face(shade, [rim[k], upper[k], upper[nxt], rim[nxt]])
                batch.face(shade, [lower[k], rim[k], rim[nxt], lower[nxt]])
    # Packed surfaces keep the dense vegetation affordable in the web renderer.
    for mat, (verts, faces) in batch.parts.items():
        mat.use_backface_culling = False
        obj = make_mesh(
            scene, root, "Detail_" + mat.name, verts, faces, None, mat, smooth=False
        )
        if mat == bark or mat == timber:
            uv = obj.data.uv_layers.new()
            for face in obj.data.polygons:
                for li in face.loop_indices:
                    co = obj.data.vertices[obj.data.loops[li].vertex_index].co
                    uv.data[li].uv = (co.x + co.y, co.z)

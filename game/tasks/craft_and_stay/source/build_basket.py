"""Build an open three-direction bamboo weave with three separately threaded copper lengths.

Run in Blender's background Python. Dimensions are in metres, with the bottom on Z=0.
"""

from math import cos, pi, sin, sqrt, tau
from pathlib import Path

import bpy
from mathutils import Vector

OUT = Path(__file__).resolve().parents[1] / "assets" / "basket.glb"
HEIGHT = 0.30
COLUMNS = 15
PITCH = 0.067
UP = Vector((0, 0, 1))
bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, hex_color, rough, metal=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    rgb = [int(hex_color[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    linear = tuple(
        v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in rgb
    )
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*linear, 1)
    shader.inputs["Roughness"].default_value = rough
    shader.inputs["Metallic"].default_value = metal
    return mat


bamboo = [
    material("Outer green bamboo", "879250", 0.61),
    material("Split bamboo gold", "C3A35F", 0.57),
    material("Young cane", "B2B470", 0.66),
]
edge = material("Smoked binding cane", "685736", 0.69)
copper = material("Polished red copper", "DF865B", 0.29, 0.74)


class Loom:
    """Combine ribbons of one material in one export mesh."""

    def __init__(self, name, mat):
        self.name, self.mat = name, mat
        self.verts, self.faces = [], []

    def strand(self, points, normals, width, thickness, tube=False):
        start = len(self.verts)
        corners = 8 if tube else 4
        for i, (pt, axis) in enumerate(zip(points, normals)):
            tangent = (
                points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]
            ).normalized()
            side = axis.cross(tangent).normalized()
            normal = tangent.cross(side).normalized()
            if tube:
                self.verts.extend(
                    pt
                    + side * (cos(k * tau / corners) * width)
                    + normal * (sin(k * tau / corners) * width)
                    for k in range(corners)
                )
            else:
                self.verts.extend(
                    pt + side * (sx * width / 2) + normal * (sz * thickness / 2)
                    for sx, sz in [(-1, 1), (1, 1), (1, -1), (-1, -1)]
                )
            if i == 0:
                continue
            for j in range(corners):
                k = (j + 1) % corners
                a, b = start + (i - 1) * corners, start + i * corners
                face = (a + j, b + j, b + k, a + k)
                self.faces.append(tuple(reversed(face)) if tube else face)

    def save(self):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.verts, [], self.faces)
        mesh.update()
        for polygon in mesh.polygons:
            polygon.use_smooth = True
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        mesh.materials.append(self.mat)


def radius(z):
    # A foot ring, flared belly and slightly drawn-in lip.
    t = min(1, max(0, z / HEIGHT))
    return 0.212 + 0.143 * t + 0.042 * sin(t * pi)


def sample_path(loom, center, count, width, thickness=0.002, tube=False):
    points = [Vector(center(i / count)) for i in range(count + 1)]
    normals = [Vector((p.x, p.y, 0)).normalized() for p in points]
    loom.strand(points, normals, width, thickness, tube)


def surface(angle, z, lift):
    r = radius(z) + lift
    return r * cos(angle), r * sin(angle), z


def ring(loom, z, lift, width):
    sample_path(loom, lambda t: surface(t * tau, z, lift), 112, width, tube=True)


weaves = [Loom("BambooStrips%d" % (i + 1), mat) for i, mat in enumerate(bamboo)]
rim = Loom("BoundRimAndFoot", edge)
for col in range(COLUMNS):
    for direction in (-1, 1):

        def slash(t):
            z = 0.012 + t * (HEIGHT - 0.020)
            cell = (z - 0.012) / PITCH
            ang = tau * (col + direction * cell * 0.5) / COLUMNS
            lift = 0.0025 * direction * cos(pi * cell) + 0.0015 * sin(tau * cell)
            return surface(ang, z, lift)

        sample_path(weaves[(col + direction) % 3], slash, 46, 0.012)

# Offset the horizontal course between diagonal junctions to leave six-sided openings.
for row in range(4):
    z = 0.012 + (row + 0.5) * PITCH
    sample_path(
        weaves[row % 3],
        lambda t: surface(t * tau, z, 0.003 * cos(t * COLUMNS * tau)),
        160,
        0.011,
    )

for direction in (-1, 1):
    for lane in range(-8, 9):
        v = lane * 0.023
        length = sqrt(0.210**2 - v**2)
        points = []
        for j in range(49):
            u = -length + 2 * length * j / 48
            z = 0.014 + 0.002 * direction * cos(pi * (u / 0.023 + lane))
            points.append(Vector((u, v, z) if direction == 1 else (v, u, z)))
        weaves[(lane + direction) % 3].strand(points, [UP] * len(points), 0.018, 0.0024)

for z in (0.009, 0.021, 0.285, 0.298):
    ring(rim, z, 0.001, 0.006)
ring(weaves[1], 0.294, 0.009, 0.0045)

# An ash-green split-cane arch rises from woven sockets on opposing sides.
handle = Loom("BentCaneHandle", bamboo[1])
for offset in (-0.005, 0.005):
    pts = [
        Vector((0.352 * cos(pi * j / 84), offset, 0.242 + 0.406 * sin(pi * j / 84)))
        for j in range(85)
    ]
    handle.strand(pts, [Vector((0, 1, 0))] * len(pts), 0.012, 0.010)

for side in (-1, 1):
    for turn in range(5):
        top = 0.270 + turn * 0.011
        pts = [
            Vector(
                (
                    side * 0.352 + 0.011 * cos(j * tau / 24),
                    0.017 * sin(j * tau / 24),
                    top,
                )
            )
            for j in range(25)
        ]
        rim.strand(pts, [UP] * len(pts), 0.0027, 0, True)

for loom in [*weaves, rim, handle]:
    loom.save()

# These three working ends follow the lip, dipping inside and out of the upper openings.
for section in range(3):
    wire = Loom("Copper%02d" % (section + 1), copper)

    def thread(t):
        turn = (section + t) / 3
        a = pi + turn * pi
        z = 0.269 + 0.022 * cos(a * COLUMNS)
        return surface(a, z, 0.005 + 0.011 * sin(a * COLUMNS))

    sample_path(wire, thread, 96, 0.0046, tube=True)
    sample_path(
        wire,
        lambda t: surface(pi + (section + t) * pi / 3, 0.285, 0.009),
        40,
        0.0035,
        tube=True,
    )
    wire.save()

OUT.parent.mkdir(exist_ok=True)
bpy.ops.export_scene.gltf(
    filepath=str(OUT), export_format="GLB", export_animations=False
)

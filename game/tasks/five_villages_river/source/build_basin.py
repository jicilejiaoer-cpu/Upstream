"""Carve the Huanghu relief in 35 m contour steps. Run with Blender --background --python."""

from pathlib import Path
from heapq import heappush, heappop
import json
import math
import sys

import bpy

ROOT = Path(__file__).resolve().parents[4]
SOURCE = Path(__file__).resolve().parent
DEST = SOURCE.parent / "assets"
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/qingshan/common"))
from botany import g2b, make_matte_material

bpy.ops.wm.read_factory_settings(use_empty=True)
dem = json.loads((SOURCE / "huanghu_dem.json").read_text())["rows"]
height, width = len(dem), len(dem[0])
MAP_W, MAP_D = 3.70, 1.86
WEST, NORTH = -MAP_W / 2, -1.17
BED, RISE, INTERVAL = 0.874, 0.015, 35
PALETTE = ["bda47a", "bda57c", "c7b18b", "c7b28e", "cabb98", "d9c49a"]
grain = [
    make_matte_material("CutMaple%02d" % i, color, double_sided=True)
    for i, color in enumerate(PALETTE)
]
edge = make_matte_material("BurnishedContourEdge", "8e7957", double_sided=True)
wood = make_matte_material("OiledElmFrame", "855e3e", double_sided=True)
walnut = make_matte_material("WalnutJoinery", "533b2e", double_sided=True)
brass = make_matte_material("HammeredBrass", "ad8751", double_sided=True)
slate = make_matte_material("PatinatedBronze", "426c68", double_sided=True)
trough = make_matte_material("WatercourseBed", "3b5652", double_sided=True)
paper = make_matte_material("IvoryStock", "e3d5b5", double_sided=True)
# Use the same timber from the village environment on the table's rails and slab.
wood.use_nodes = True
tree = wood.node_tree
bsdf = tree.nodes.get("Principled BSDF")
image = tree.nodes.new("ShaderNodeTexImage")
image.image = bpy.data.images.load(
    str(ROOT / "game/assets/textures/qingshan/timber.webp")
)
tree.links.new(image.outputs["Color"], bsdf.inputs["Base Color"])


def box(name, pos, dims, mat, bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=g2b(*pos))
    o = bpy.context.object
    o.name = name
    o.dimensions = (dims[0], dims[2], dims[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.data.materials.append(mat)
    if mat == wood:
        uv = o.data.uv_layers.active.data
        for face in o.data.polygons:
            for k in face.loop_indices:
                x, y, z = o.data.vertices[o.data.loops[k].vertex_index].co
                if abs(face.normal.z) > 0.5:
                    uv[k].uv = (y / 0.85, x / 2.1)
                elif abs(face.normal.y) > 0.5:
                    uv[k].uv = (z / 0.85, x / 2.1)
                else:
                    uv[k].uv = (z / 0.85, y / 2.1)
    if bevel:
        mod = o.modifiers.new("Rounded cut", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return o


def mesh(name, points, faces, mats, indices=None):
    data = bpy.data.meshes.new(name)
    data.from_pydata([g2b(*p) for p in points], [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    for mat in mats:
        data.materials.append(mat)
    if indices is not None:
        for polygon, index in zip(data.polygons, indices):
            polygon.material_index = index
    return obj


def xz(i, j):
    return (WEST + MAP_W * i / (width - 1), NORTH + MAP_D * j / (height - 1))


def cut_level(polygon, threshold, above):
    result = []
    for a, b in zip(polygon, polygon[1:] + polygon[:1]):
        a_in = a[2] >= threshold if above else a[2] < threshold
        b_in = b[2] >= threshold if above else b[2] < threshold
        if a_in:
            result.append(a)
        if a_in != b_in:
            t = (threshold - a[2]) / (b[2] - a[2])
            result.append(
                (a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1]), threshold)
            )
    return result


def terrain():
    verts = []
    faces = []
    indexes = []
    lookup = {}

    def face(points, material):
        indices = []
        for point in points:
            key = tuple(round(v, 6) for v in point)
            if key not in lookup:
                lookup[key] = len(verts)
                verts.append(key)
            indices.append(lookup[key])
        indices = list(dict.fromkeys(indices))
        if len(indices) > 2:
            faces.append(indices)
            indexes.append(material)

    for j in range(height - 1):
        for i in range(width - 1):
            for coords in [
                [(i, j), (i + 1, j + 1), (i + 1, j)],
                [(i, j), (i, j + 1), (i + 1, j + 1)],
            ]:
                tri = [(*xz(a, b), dem[b][a]) for a, b in coords]
                lo, hi = (
                    min(p[2] for p in tri) // INTERVAL,
                    max(p[2] for p in tri) // INTERVAL,
                )
                for level in range(lo, hi + 1):
                    contour = cut_level(tri, level * INTERVAL, True)
                    top = cut_level(contour, (level + 1) * INTERVAL, False)
                    y = BED + level * RISE
                    face(
                        [(x, y, z) for x, z, h in top], min(len(grain) - 1, level // 4)
                    )
                    if level > lo:
                        line = list(
                            dict.fromkeys(
                                (x, z) for x, z, h in contour if h == level * INTERVAL
                            )
                        )
                        if len(line) == 2:
                            a, b = line
                            face(
                                [
                                    (a[0], y, a[1]),
                                    (b[0], y, b[1]),
                                    (b[0], y - RISE, b[1]),
                                    (a[0], y - RISE, a[1]),
                                ],
                                len(grain),
                            )
    # Exposed endgrain around the outer edge of the cut.
    bounds = [(i, 0) for i in range(width)] + [(width - 1, j) for j in range(1, height)]
    bounds += [(i, height - 1) for i in range(width - 2, -1, -1)] + [
        (0, j) for j in range(height - 2, 0, -1)
    ]
    for a, b in zip(bounds, bounds[1:] + bounds[:1]):
        ah, bh = dem[a[1]][a[0]], dem[b[1]][b[0]]
        ax, az = xz(*a)
        bx, bz = xz(*b)
        breaks = [0, 1]
        if ah != bh:
            breaks += [
                (h - ah) / (bh - ah)
                for h in range(
                    ((min(ah, bh) // INTERVAL) + 1) * INTERVAL, max(ah, bh), INTERVAL
                )
            ]
        breaks.sort()
        for u, v in zip(breaks, breaks[1:]):
            top = BED + RISE * math.floor((ah + (bh - ah) * (u + v) * 0.5) / INTERVAL)
            x1, z1 = ax + (bx - ax) * u, az + (bz - az) * u
            x2, z2 = ax + (bx - ax) * v, az + (bz - az) * v
            face(
                [
                    (x1, BED - 0.021, z1),
                    (x2, BED - 0.021, z2),
                    (x2, top, z2),
                    (x1, top, z1),
                ],
                len(grain),
            )
    mesh("SurveyedContourRelief", verts, faces, grain + [edge], indexes)


def cell(uv):
    return (round(uv[0] * (width - 1)), round(uv[1] * (height - 1)))


def route(start, end):
    # Cut the representative inlays along the low parts of the sampled watershed.
    start, end = cell(start), cell(end)
    sx, sy = start
    ex, ey = end
    length = max(1, math.hypot(ex - sx, ey - sy))
    todo = [(0, start)]
    cost = {start: 0}
    prev = {}
    while todo:
        dist, p = heappop(todo)
        if p == end:
            break
        if dist != cost[p]:
            continue
        i, j = p
        for dx, dy in [
            (0, 1),
            (0, -1),
            (1, 0),
            (-1, 0),
            (1, 1),
            (1, -1),
            (-1, 1),
            (-1, -1),
        ]:
            a, b = i + dx, j + dy
            if not (0 <= a < width and 0 <= b < height):
                continue
            h = dem[b][a]
            up = max(0, h - dem[j][i])
            off = abs((a - sx) * (ey - sy) - (b - sy) * (ex - sx)) / length
            weight = math.hypot(dx, dy) * (1 + h * 0.014 + up * 0.13 + off * 0.16)
            nd = dist + weight
            if nd < cost.get((a, b), math.inf):
                cost[a, b] = nd
                prev[a, b] = p
                heappush(todo, (nd, (a, b)))
    path = [end]
    while path[-1] != start:
        path.append(prev[path[-1]])
    return list(reversed(path))


def ribbon(name, path, wide, offset, mat):
    pts = []
    faces = []
    centers = []
    for i, j in path:
        x, z = xz(i, j)
        centers.append((x, BED + (dem[j][i] // INTERVAL) * RISE + offset, z))
    # Round the corners between DEM samples as a brass inlay maker would.
    rounded = [centers[0]]
    for a, b in zip(centers, centers[1:]):
        for t in (0.25, 0.75):
            rounded.append(tuple(u + (v - u) * t for u, v in zip(a, b)))
    rounded.append(centers[-1])
    for k, (x, y, z) in enumerate(rounded):
        a, b = rounded[max(0, k - 1)], rounded[min(len(rounded) - 1, k + 1)]
        dx, dz = b[0] - a[0], b[2] - a[2]
        mag = math.hypot(dx, dz)
        rr = (wide * 0.5 * dz / mag, -wide * 0.5 * dx / mag)
        pts.extend([(x + rr[0], y, z + rr[1]), (x - rr[0], y, z - rr[1])])
        if k:
            faces.append((2 * k - 2, 2 * k - 1, 2 * k + 1, 2 * k))
    mesh(name, pts, faces, [mat])


terrain()
box("SurveyTable", (0, 0.773, 0), (4.62, 0.16, 2.71), wood, 0.035)
box("FrontApron", (0, 0.58, 1.17), (4.22, 0.23, 0.105), walnut, 0.018)
box("BackApron", (0, 0.58, -1.17), (4.22, 0.23, 0.105), walnut, 0.018)
for x in (-1.98, 1.98):
    box("EndApron", (x, 0.58, 0), (0.12, 0.23, 2.36), walnut, 0.015)
    for z in (-1.10, 1.10):
        box("MortisedLeg", (x, 0.35, z), (0.185, 0.70, 0.185), wood, 0.023)
        box("BrassFoot", (x, 0.055, z), (0.194, 0.082, 0.194), brass, 0.009)
for z in (-1.21, 0.73):
    box("BrassFrame", (0, 0.86, z), (3.80, 0.022, 0.025), brass, 0.004)
for x in (-1.89, 1.89):
    box("BrassFrame", (x, 0.86, -0.24), (0.025, 0.022, 1.96), brass, 0.004)
for x, z in [(-2.02, -0.58), (-1.32, 1.17), (2.02, -0.58), (1.32, 1.17)]:
    box("RelicTray", (x, 0.853, z), (0.58, 0.042, 0.32), brass, 0.012)
    box("TrayLining", (x, 0.877, z), (0.54, 0.006, 0.285), paper, 0.009)
box("LegendStock", (0, 0.855, 1.03), (1.58, 0.035, 0.405), slate, 0.022)
box("FrontCartouche", (0, 0.63, 1.24), (1.84, 0.166, 0.022), brass, 0.012)
join = (0.490, 0.778)
mouth = (0.556, 0.992)
routes = {
    "Wangweishan": [(0.36, 0.29), (0.36, 0.47), join],
    "Hushan": [(0.185, 0.55), (0.27, 0.61), join],
    "Cibi": [(0.72, 0.64), (0.64, 0.71), join],
    "Qingbo": [(0.38, 0.88), (0.46, 0.83), join],
    "Qingshan": [(0.65, 0.44), (0.63, 0.55), join, mouth],
}
for name, stops in routes.items():
    path = []
    for s, e in zip(stops, stops[1:]):
        part = route(s, e)
        path.extend(part if not path else part[1:])
    ribbon("Channel" + name, path, 0.043, 0.010, trough)
    ribbon("Light" + name, path, 0.021, 0.0145, slate)
    i, j = path[0]
    x, z = xz(i, j)
    y = BED + (dem[j][i] // INTERVAL) * RISE + 0.018
    box("VillagePin" + name, (x, y + 0.026, z), (0.071, 0.052, 0.071), brass, 0.009)
    o = bpy.data.objects.new("Tag" + name, None)
    bpy.context.collection.objects.link(o)
    o.location = g2b(x, y + 0.097, z)

bpy.ops.export_scene.gltf(
    filepath=str(DEST / "huanghu_relief.glb"),
    export_format="GLB",
    export_cameras=False,
    export_lights=False,
    export_animations=False,
)

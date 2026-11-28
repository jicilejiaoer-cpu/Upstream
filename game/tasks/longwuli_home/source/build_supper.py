"""Build the four family-dinner servings, each with its own tabletop origin."""

from math import cos, pi, sin, sqrt, tau
from pathlib import Path
from random import Random

import bpy
from mathutils import Matrix, Vector

OUT = Path(__file__).resolve().parents[1] / "assets"
rng = Random(1981)


def color(name, hex_rgb, rough=0.57, metal=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    srgb = [int(hex_rgb[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    rgb = [(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4) for v in srgb]
    shader.inputs["Base Color"].default_value = (*rgb, 1)
    shader.inputs["Roughness"].default_value = rough
    shader.inputs["Metallic"].default_value = metal
    return mat


def mesh(name, vs, fs, mat, smooth=False):
    geom = bpy.data.meshes.new(name)
    geom.from_pydata(vs, [], fs)
    geom.update()
    obj = bpy.data.objects.new(name, geom)
    bpy.context.collection.objects.link(obj)
    geom.materials.append(mat)
    for polygon in geom.polygons:
        polygon.use_smooth = smooth
    return obj


def lathe(name, profile, pos, mat, n=48):
    vs = [
        (x * cos(tau * k / n) + pos[0], x * sin(tau * k / n) + pos[1], z + pos[2])
        for x, z in profile
        for k in range(n)
    ]
    fs = []
    for i in range(len(profile) - 1):
        for k in range(n):
            a, b = i * n + k, i * n + (k + 1) % n
            fs.append((a, b, b + n, a + n))
    return mesh(name, vs, fs, mat, True)


def stroke(name, points, radius, mat):
    geom = bpy.data.curves.new(name, "CURVE")
    geom.dimensions = "3D"
    geom.bevel_depth, geom.bevel_resolution = radius, 1
    path = geom.splines.new("POLY")
    path.points.add(len(points) - 1)
    for target, xyz in zip(path.points, points):
        target.co = (*xyz, 1)
    obj = bpy.data.objects.new(name, geom)
    bpy.context.collection.objects.link(obj)
    geom.materials.append(mat)
    return obj


def pebble(name, pos, radii, mat):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=1, location=pos)
    obj = bpy.context.object
    obj.name = name
    obj.scale = radii
    obj.data.materials.append(mat)
    return obj


def tile(name, pos, size, mat, bevel, angle=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.z = angle
    obj.data.materials.append(mat)
    if bevel:
        mod = obj.modifiers.new("Soft corners", "BEVEL")
        mod.width, mod.segments = bevel, 3
        obj.modifiers.new("Faces", "WEIGHTED_NORMAL")
    return obj


def fresh():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def save(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = bpy.context.selected_objects[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    obj = bpy.context.object
    obj.name = name.title().replace("_", "")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / (name + ".glb")),
        export_format="GLB",
        export_animations=False,
    )


def dish(r, depth, glaze):
    lathe(
        "Stoneware",
        [
            (0.006, 0.004),
            (0.074, 0.003),
            (0.082, 0.007),
            (r * 0.75, 0.017),
            (r, depth - 0.004),
            (r, depth),
            (r - 0.004, depth + 0.002),
            (r * 0.83, depth - 0.007),
            (r * 0.57, 0.020),
            (0.001, 0.018),
        ],
        (0, 0, 0),
        glaze,
    )
    ring = color("Celadon edge", "506E60", 0.28)
    lathe(
        "Painted rim",
        [(r, depth - 0.004), (r + 0.0004, depth - 0.001), (r - 0.001, depth + 0.0003)],
        (0, 0, 0),
        ring,
    )


def bamboo():
    fresh()
    dish(0.185, 0.056, color("Celadon", "98AE9B", 0.24))
    shoot = color("Bamboo shoot", "E6C78D")
    tips = color("Tender bamboo", "F6DDA3")
    lean = color("Cured pork", "9C5542", 0.48)
    fat = color("Fat cap", "EBC7A6", 0.39)
    skin = color("Smoked rind", "A37A47")
    green = color("Scallion", "68824B")
    for i in range(13):
        a = i * tau / 13
        r = 0.052 if i % 3 == 0 else 0.100
        p = Vector((r * cos(a), r * sin(a), 0.049 + (0.016 if i % 3 == 0 else 0)))
        rot = a + rng.uniform(-0.85, 0.85)
        # A paring of winter shoot forms a triangular fan with three tender ridges.
        verts = [
            (-0.045, -0.019, 0),
            (0.045, -0.023, 0),
            (0.037, 0.030, 0),
            (-0.045, -0.019, 0.011),
            (0.045, -0.023, 0.015),
            (0.037, 0.030, 0.021),
        ]
        v = [
            (
                p.x + x * cos(rot) - y * sin(rot),
                p.y + x * sin(rot) + y * cos(rot),
                p.z + z,
            )
            for x, y, z in verts
        ]
        mesh(
            "Bamboo wedges",
            v,
            [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)],
            shoot,
        )
        for y in [-0.011, -0.001, 0.010]:
            pts = []
            for x in [0.012, 0.032]:
                pts.append(
                    (
                        p.x + x * cos(rot) - y * sin(rot),
                        p.y + x * sin(rot) + y * cos(rot),
                        p.z + 0.017 + 0.08 * y,
                    )
                )
            stroke("Shoot fibre", pts, 0.0009, tips)
    for i in range(8):
        a = (i + 0.5) * tau / 8
        r = 0.100 if i % 2 else 0.074
        x, y = r * cos(a), r * sin(a)
        z = 0.059 + (i % 2) * 0.008
        outline = [
            (-0.029, -0.013),
            (-0.019, -0.019),
            (0.021, -0.016),
            (0.030, -0.007),
            (0.019, 0.017),
            (-0.015, 0.014),
        ]
        vs = []
        for band, height in enumerate([-0.008, 0.003, 0.008, 0.014, 0.016]):
            for j, (u, v) in enumerate(outline):
                ripple = 0.0027 * sin(j * 1.8 + i + band * 0.32)
                vs.append(
                    (
                        x + u * cos(a) - v * sin(a),
                        y + u * sin(a) + v * cos(a),
                        z + height + ripple,
                    )
                )
        m = len(outline)
        fs = []
        for band in range(4):
            for j in range(m):
                lo = band * m
                fs.append((lo + j, lo + (j + 1) % m, lo + (j + 1) % m + m, lo + j + m))
        fs += [tuple(range(4 * m, 5 * m)), tuple(reversed(range(m)))]
        cut = mesh("Streaky smoked pork", vs, fs, lean)
        cut.data.materials.append(fat)
        cut.data.materials.append(skin)
        for polygon in cut.data.polygons:
            if polygon.index < 4 * m:
                polygon.material_index = [0, 1, 0, 2][polygon.index // m]
        for j in range(2):
            axis = a + j * 0.67
            stroke(
                "Fat in the lean",
                [
                    (
                        x + k * 0.019 * cos(axis),
                        y + k * 0.019 * sin(axis),
                        z + 0.017 + 0.001 * sin(k),
                    )
                    for k in [-1, -0.33, 0.33, 1]
                ],
                0.0013,
                fat,
            )
    for i in range(17):
        a, r = rng.uniform(0, tau), rng.uniform(0.04, 0.135)
        s = pebble(
            "Cut scallion",
            (r * cos(a), r * sin(a), 0.075),
            (0.015, 0.0033, 0.002),
            green,
        )
        s.rotation_euler.z = a
    save("dish_bamboo")


def cakes():
    fresh()
    dish(0.163, 0.032, color("Pale blue porcelain", "D7DFCB", 0.27))
    rice = color("Steamed rice cake", "F2E1B8")
    filling = color("Honey osmanthus layer", "C99A53", 0.39)
    petals = [color("Osmanthus gold", "D9932E"), color("Osmanthus amber", "B87024")]
    for i, (x, y, z) in enumerate(
        [
            (-0.054, -0.055, 0.039),
            (0.043, -0.056, 0.039),
            (-0.055, 0.045, 0.039),
            (0.044, 0.046, 0.039),
            (0, 0.002, 0.095),
        ]
    ):
        ang = 0.08 * (i - 2)
        for dz, ht, mat in [
            (0, 0.026, rice),
            (0.017, 0.009, filling),
            (0.030, 0.019, rice),
        ]:
            tile("Cake", (x, y, z + dz), (0.087, 0.084, ht), mat, 0.004, ang)
        for j in range(10):
            px, py = x + rng.uniform(-0.029, 0.029), y + rng.uniform(-0.029, 0.029)
            p = pebble(
                "Osmanthus petal",
                (px, py, z + 0.041),
                (0.0043, 0.002, 0.0014),
                petals[j % 2],
            )
            p.rotation_euler.z = rng.uniform(0, pi)
    save("dish_cakes")


def bread():
    fresh()
    board = color("Oiled bread board", "906D49")
    tile("Wooden board", (0, 0, 0.013), (0.40, 0.275, 0.023), board, 0.012)
    crust = color("Oven browned crust", "8A4F26")
    crumb = color("Sourdough crumb", "DDBB87")
    flour = color("Floured score", "C99C66")
    pore = color("Open crumb", "9B754C")

    def slice_loaf(xmin, xmax, y, width, height, expose):
        outline = [(-width, 0.026)]
        for j in range(25):
            a = pi - pi * j / 24
            outline.append((width * cos(a), 0.037 + height * sin(a)))
        outline.append((width, 0.026))
        n = len(outline)
        vs = [(x, y + dy, z) for x in (xmin, xmax) for dy, z in outline]
        fs = [(j, (j + 1) % n, n + (j + 1) % n, n + j) for j in range(n)]
        fs.extend([tuple(range(n)), tuple(reversed(range(n, 2 * n)))])
        ob = mesh("Bread", vs, fs, crust)
        ob.data.materials.append(crumb)
        if expose:
            ob.data.polygons[-1].material_index = 1
        for _ in range(26):
            dy = rng.uniform(-width * 0.83, width * 0.83)
            z = rng.uniform(
                0.038, 0.035 + height * sqrt(max(0.01, 1 - (dy / width) ** 2)) * 0.88
            )
            s = rng.uniform(0.0016, 0.005)
            pebble(
                "Air bubble", (xmax + 0.00015, y + dy, z), (0.0010, s, s * 0.62), pore
            )

    slice_loaf(-0.150, 0.003, 0.018, 0.09, 0.107, True)
    for x in (-0.128, -0.095, -0.062, -0.028):
        pts = []
        for j in range(13):
            y = -0.050 + 0.10 * j / 12
            z = 0.038 + 0.107 * sqrt(1 - (y / 0.09) ** 2)
            pts.append((x + y * 0.18, y + 0.018, z))
        stroke("Baker's score", pts, 0.0022, flour)
    for i in range(3):
        x = 0.025 + i * 0.043
        before = set(bpy.data.objects)
        slice_loaf(x, x + 0.019, -0.005 - i * 0.014, 0.087, 0.098, True)
        if i == 2:
            pivot = Vector((x + 0.0095, -0.033, 0.079))
            lay = (
                Matrix.Translation((0.147, -0.047, 0.048))
                @ Matrix.Rotation(-1.33, 4, "Y")
                @ Matrix.Translation(-pivot)
            )
            bpy.context.view_layer.update()
            for piece in set(bpy.data.objects) - before:
                piece.matrix_world = lay @ piece.matrix_world
    save("dish_bread")


def tea():
    fresh()
    tray = color("Bamboo tea tray", "9E8158")
    tile("Tray", (0, 0, 0.010), (0.40, 0.274, 0.018), tray, 0.010)
    glaze = color("Ash glazed pot", "8AA398", 0.23)
    dark = color("Glaze rim", "4E665D", 0.22)
    tea_leaf = color("Cold spring tea", "99652F", 0.16)
    gold = color("Gold lacquer repair", "B99142", 0.33, 0.55)
    px, py = -0.088, 0.018
    jug = lathe(
        "Cold brew jug",
        [
            (0.001, 0.022),
            (0.057, 0.022),
            (0.066, 0.036),
            (0.066, 0.132),
            (0.051, 0.169),
            (0.033, 0.177),
            (0.034, 0.202),
            (0.030, 0.203),
            (0.028, 0.180),
            (0.001, 0.178),
        ],
        (px, py, 0),
        glaze,
    )
    for vertex in jug.data.vertices:
        p = vertex.co
        if p.z > 0.178:
            outward = (
                max(
                    0.0,
                    (p.x - px)
                    / max(0.00001, ((p.x - px) ** 2 + (p.y - py) ** 2) ** 0.5),
                )
                ** 8
            )
            p.x += 0.016 * outward * min(1.0, (p.z - 0.178) / 0.024)
            p.z += 0.008 * outward * min(1.0, (p.z - 0.178) / 0.024)
    rim = []
    for j in range(61):
        a = j * tau / 60
        lip = max(0, cos(a)) ** 8
        rim.append(
            (
                px + (0.033 + 0.016 * lip) * cos(a),
                py + 0.033 * sin(a),
                0.203 + 0.008 * lip,
            )
        )
    stroke("Pouring lip", rim, 0.0022, dark)
    handle = [
        (px - 0.052 - 0.040 * sin(pi * j / 32), py, 0.15 - 0.095 * j / 32)
        for j in range(33)
    ]
    stroke("Pot handle", handle, 0.008, glaze)
    lathe("Jug tea", [(0.029, 0.185), (0.001, 0.185)], (px, py, 0), tea_leaf)
    for i, (x, y) in enumerate([(0.055, -0.058), (0.118, 0.044)]):
        lathe(
            "Tea bowl",
            [
                (0.001, 0.021),
                (0.022, 0.022),
                (0.028, 0.029),
                (0.041, 0.060),
                (0.044, 0.068),
                (0.042, 0.071),
                (0.038, 0.066),
                (0.031, 0.046),
                (0.001, 0.036),
            ],
            (x, y, 0),
            glaze,
        )
        lathe(
            "Cold tea",
            [(0.038, 0.061), (0.036, 0.059), (0.001, 0.059)],
            (x, y, 0),
            tea_leaf,
        )
        if i == 0:
            stroke(
                "Gold seam",
                [
                    (x - 0.019, y - 0.037, 0.067),
                    (x - 0.014, y - 0.036, 0.059),
                    (x - 0.018, y - 0.029, 0.050),
                    (x - 0.013, y - 0.027, 0.043),
                ],
                0.0011,
                gold,
            )
    save("dish_tea")


OUT.mkdir(exist_ok=True)
bamboo()
cakes()
bread()
tea()

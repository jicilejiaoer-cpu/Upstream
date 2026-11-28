"""Build a 2025 community field-trip shuttle with an openable side door, entry stairs and accessible seats."""

from pathlib import Path
from math import sin, cos, pi, tau
import bpy
from mathutils import Vector
import sys

ROOT = Path(__file__).resolve().parents[4]
OUT = Path(__file__).resolve().parents[1] / "assets"
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/qingshan/common"))
from botany import g2b, add_mesh_godot, make_matte_material

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
c = {
    "Ivory": "d9d3b8",
    "Celadon": "738b75",
    "Bottle": "37564b",
    "Rubber": "292f2f",
    "Rim": "9ea49d",
    "Recess": "4c5857",
    "Seat": "627c72",
    "Cork": "a78b69",
    "Chrome": "9da399",
    "Lamp": "eddcb0",
    "Red": "9f5143",
    "Glass": "516f72",
    "Rail": "c69d59",
    "Paper": "d9c7a2",
}
m = {k: make_matte_material(k, v, double_sided=True) for k, v in c.items()}


def root(name):
    o = bpy.data.objects.new(name, None)
    scene.collection.objects.link(o)
    return o


body = root("BusBody")
door = root("SlidingDoor")


def box(p, x, y, z, w, h, d, key):
    bpy.ops.mesh.primitive_cube_add(size=1, location=g2b(x, y, z))
    o = bpy.context.object
    o.dimensions = (w, d, h)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.parent = p
    o.data.materials.append(m[key])
    return o


def rod(p, a, b, r, key, k=None, sides=12):
    a, b = Vector(g2b(*a)), Vector(g2b(*b))
    bpy.ops.mesh.primitive_cone_add(
        vertices=sides,
        radius1=r,
        radius2=r if k is None else k,
        depth=(b - a).length,
        location=(a + b) / 2,
    )
    o = bpy.context.object
    o.rotation_euler = (b - a).to_track_quat("Z", "Y").to_euler()
    o.parent = p
    o.data.materials.append(m[key])
    return o


def quad(p, v, key):
    return add_mesh_godot(
        scene, p, "Pane", v, [(0, 1, 2, 3)], [(0, 0), (1, 0), (1, 1), (0, 1)], m[key]
    )


def panel(p, x, y, z, w, h, d, key, bevel=0.02):
    o = box(p, x, y, z, w, h, d, key)
    mod = o.modifiers.new("Soft corner", "BEVEL")
    mod.width = bevel
    mod.segments = 3
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return o


# Chassis, a continuous aisle and a recessed stair bay in front of the passenger compartment.
box(body, 0, 0.46, 0, 4.78, 0.16, 1.53, "Recess")
box(body, -0.70, 0.613, 0, 3.84, 0.082, 1.93, "Cork")
box(body, 1.70, 0.613, -0.294, 1.24, 0.082, 1.36, "Cork")
for i, (y, z, d) in enumerate(
    [(0.193, 1.015, 0.34), (0.363, 0.779, 0.30), (0.521, 0.554, 0.30)]
):
    box(body, 1.57, y, z, 0.91, 0.091, d, "Recess")
    box(body, 1.57, y + 0.049, z + d * 0.48, 0.89, 0.014, 0.034, "Rail")
for s in [-1, 1]:
    intervals = [(-2.48, 2.49)] if s < 0 else [(-2.48, 1.10), (2.04, 2.49)]
    for a, b in intervals:
        panel(body, (a + b) / 2, 0.82, s * 0.981, b - a, 0.785, 0.105, "Ivory", 0.040)
        panel(body, (a + b) / 2, 0.512, s * 1.042, b - a, 0.22, 0.035, "Celadon", 0.035)
        box(body, (a + b) / 2, 1.158, s * 1.044, b - a, 0.06, 0.033, "Bottle")
    for a, b in [(-2.47, -1.82), (-1.79, -0.79), (-0.76, 0.22), (0.25, 1.10)] + (
        [(1.10, 2.10)] if s < 0 else []
    ):
        v = [
            (a, 1.235, s * 1.01),
            (b, 1.235, s * 1.01),
            (b - 0.025, 2.028, s * 0.958),
            (a + 0.026, 2.028, s * 0.958),
        ]
        quad(body, v, "Glass")
        for j in range(4):
            rod(body, v[j], v[(j + 1) % 4], 0.028, "Recess", sides=8)
        x = (a + b) * 0.5
        rod(body, (x, 1.79, s * 0.994), (x, 2.03, s * 0.958), 0.017, "Recess", sides=8)
        rod(body, (a, 1.79, s * 0.986), (b, 1.79, s * 0.986), 0.017, "Recess", sides=8)
    for x in [-2.47, -1.81, -0.78, 0.24, 1.10, 2.035]:
        rod(body, (x, 1.16, s * 0.991), (x, 2.07, s * 0.953), 0.041, "Ivory", sides=10)
# The sloped wraparound windshield, paired mirrors and gently rounded front/rear bodywork.
for s in [-1, 1]:
    v = [
        (2.05, 1.209, s * 0.992),
        (2.61, 1.22, s * 0.80),
        (2.34, 2.00, s * 0.75),
        (2.07, 2.024, s * 0.949),
    ]
    quad(body, v, "Glass")
    for j in range(4):
        rod(body, v[j], v[(j + 1) % 4], 0.031, "Recess", sides=8)
for x, sign in [(2.53, 1), (-2.53, -1)]:
    panel(body, x, 0.78, 0, 0.238, 0.776, 1.98, "Ivory", 0.075)
    panel(body, x + sign * 0.095, 0.498, 0, 0.14, 0.182, 2.01, "Celadon", 0.048)
    for s in [-1, 1]:
        panel(
            body,
            x + sign * 0.136,
            0.838,
            s * 0.697,
            0.04,
            0.145,
            0.34,
            "Lamp" if sign > 0 else "Red",
            0.035,
        )
    panel(body, x + sign * 0.145, 0.632, 0, 0.027, 0.145, 0.417, "Bottle", 0.018)
v = [
    (2.629, 1.17, -0.792),
    (2.629, 1.17, 0.792),
    (2.345, 2.01, 0.756),
    (2.345, 2.01, -0.756),
]
quad(body, v, "Glass")
for i in range(4):
    rod(body, v[i], v[(i + 1) % 4], 0.036, "Recess", sides=10)
for s in [-1, 1]:
    rod(
        body, (2.624, 1.25, s * 0.16), (2.584, 1.40, s * 0.64), 0.012, "Recess", sides=7
    )
    rod(body, (2.20, 1.97, s * 0.96), (2.47, 1.88, s * 1.16), 0.018, "Recess")
    panel(body, 2.49, 1.80, s * 1.16, 0.068, 0.216, 0.173, "Recess", 0.022)
panel(body, -2.49, 1.64, 0, 0.073, 0.78, 1.89, "Ivory", 0.045)
panel(body, -2.532, 1.63, 0, 0.022, 0.609, 1.57, "Glass", 0.055)
panel(body, -0.076, 2.106, 0, 4.92, 0.167, 2.04, "Ivory", 0.077)
panel(body, -0.23, 2.228, 0, 1.43, 0.129, 0.98, "Celadon", 0.064)
for x in [-0.7 + i * 0.141 for i in range(8)]:
    box(body, x, 2.30, 0, 0.066, 0.014, 0.63, "Recess")
for s in [-1, 1]:
    for x in [-1.62, 2.30]:
        rod(
            body,
            (x, 0.374, s * 0.849),
            (x, 0.374, s * 1.067),
            0.366,
            "Rubber",
            sides=28,
        )
        rod(body, (x, 0.374, s * 1.071), (x, 0.374, s * 1.084), 0.226, "Rim", sides=24)
        rod(
            body,
            (x, 0.374, s * 1.087),
            (x, 0.374, s * 1.101),
            0.102,
            "Recess",
            sides=16,
        )
        for i in range(6):
            a = tau * i / 6
            xx = x + 0.151 * cos(a)
            yy = 0.374 + 0.151 * sin(a)
            rod(body, (xx, yy, s * 1.087), (xx, yy, s * 1.094), 0.018, "Rim", sides=6)
# Seven passenger seats and a driver facing forward (+X), arranged around a navigable centre aisle.
for x, z in [
    (-2.08, -0.55),
    (-2.08, 0.51),
    (-1.30, -0.55),
    (-1.30, 0.51),
    (-0.52, -0.55),
    (-0.52, 0.51),
    (0.29, -0.53),
    (0.29, 0.52),
    (1.71, -0.53),
]:
    box(body, x, 0.849, z, 0.25, 0.39, 0.23, "Recess")
    panel(body, x, 0.974, z, 0.48, 0.116, 0.435, "Seat", 0.050)
    seat = panel(body, x - 0.208, 1.255, z, 0.103, 0.538, 0.442, "Seat", 0.044)
    seat.rotation_euler.y = -0.09
    panel(body, x - 0.237, 1.564, z, 0.106, 0.160, 0.328, "Celadon", 0.036)
    rod(body, (x - 0.21, 1.64, z - 0.13), (x - 0.21, 1.64, z + 0.13), 0.015, "Rail")
box(body, 2.15, 1.035, -0.57, 0.40, 0.22, 0.63, "Recess")
rod(body, (2.14, 1.067, -0.56), (2.008, 1.158, -0.56), 0.032, "Recess")
for i in range(16):
    a = i * tau / 16
    b = (i + 1) * tau / 16
    rod(
        body,
        (2.006, 1.16 + 0.157 * cos(a), -0.56 + 0.157 * sin(a)),
        (2.006, 1.16 + 0.157 * cos(b), -0.56 + 0.157 * sin(b)),
        0.014,
        "Recess",
        sides=6,
    )
for s in [-1, 1]:
    rod(body, (-2.27, 1.90, s * 0.58), (1.66, 1.90, s * 0.58), 0.021, "Rail")
for z in [0.47, 0.94]:
    rod(body, (1.111, 0.62, z), (1.111, 2.025, z), 0.025, "Rail")
# Sliding leaf is a separate mesh hierarchy; opening it reveals all three stair treads.
panel(door, 1.565, 0.850, 1.035, 0.903, 0.828, 0.073, "Ivory", 0.018)
box(door, 1.565, 0.52, 1.075, 0.896, 0.21, 0.027, "Celadon")
quad(
    door,
    [
        (1.124, 1.245, 1.063),
        (2.006, 1.245, 1.063),
        (2.006, 2.034, 1.006),
        (1.124, 2.034, 1.006),
    ],
    "Glass",
)
for x in [1.117, 2.012]:
    rod(door, (x, 0.46, 1.073), (x, 2.04, 1.010), 0.026, "Bottle", sides=8)
rod(door, (1.124, 1.233, 1.074), (2.0, 1.233, 1.074), 0.025, "Bottle", sides=8)
box(door, 1.19, 1.073, 1.083, 0.032, 0.143, 0.031, "Recess")
for parent in [body, door]:
    for mat in m.values():
        items = [
            o
            for o in parent.children
            if o.type == "MESH" and o.data.materials[0] == mat
        ]
        if not items:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in items:
            o.select_set(True)
        bpy.context.view_layer.objects.active = items[0]
        if len(items) > 1:
            bpy.ops.object.join()
        items[0].name = parent.name + "_" + mat.name
bpy.ops.export_scene.gltf(
    filepath=str(OUT / "field_shuttle.glb"),
    export_format="GLB",
    export_animations=False,
    export_lights=False,
    export_cameras=False,
)

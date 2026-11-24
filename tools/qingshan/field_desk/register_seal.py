"""Build the travel register's hand seal. Run with blender -b -P register_seal.py."""
import math
from pathlib import Path
import struct
import tempfile
import zlib

import bpy
import numpy as np
from mathutils import Vector

OUT = Path(__file__).resolve().parents[3] / "game/assets/field_desk/register/village_seal.glb"
TAU = math.tau
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
root = bpy.data.objects.new("VillageSeal", None)
scene.collection.objects.link(root)


def png(path, rgb):
    def chunk(tag, data):
        return struct.pack('>I', len(data)) + tag + data + struct.pack('>I', zlib.crc32(tag + data))
    height, width = rgb.shape[:2]
    rows = b''.join(b'\0' + row.tobytes() for row in rgb.clip(0, 255).astype('uint8'))
    path.write_bytes(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>2I5B', width, height, 8, 2, 0, 0, 0)) +
                     chunk(b'IDAT', zlib.compress(rows, 9)) + chunk(b'IEND', b''))


def grain_maps(folder):
    rng = np.random.default_rng(1938)
    y, x = np.indices((256, 256), dtype=float) / 256
    drift = .9*np.sin(TAU*(y*.66 + x)) + .65*np.sin(TAU*(y*1.6 + 2*x))
    fibre = np.sin(TAU*11*x + drift) + .39*np.sin(TAU*33*x + drift*2.8)
    vessels = np.clip((np.cos(TAU*53*x + 3.8*drift) - .80) * 5, 0, 1)
    coarse = 3.4*np.sin(TAU*3*x + .4*drift)
    abrasion = np.zeros_like(x)
    for _ in range(38):
        cy, cx = rng.random(2)
        length, width = rng.uniform(.012,.065), rng.uniform(.0018,.004)
        patina = np.exp(-((y-cy)/length)**2 - ((x-cx+.03*(y-cy))/width)**2)
        abrasion += rng.uniform(-20,32) * patina
    handling = 4.3*np.sin(10*y + 3*np.sin(TAU*x)) + 2*np.sin(42*y + 1.6*np.sin(14*x))
    rubbed = np.exp(-((y-.18)/.18)**2) * (.58 + .42*np.cos(TAU*(x-.3)))
    wood = (np.array([81, 48, 32]) + (coarse + 6.3*fibre - 7.3*vessels + abrasion + handling + rng.normal(0, 2.3, x.shape))[:,:,None]
            + rubbed[:,:,None] * np.array([31, 24, 15]))
    png(folder/'timber.png', wood)
    # End grain is cut across the growth rings, slightly off centre to the axis.
    r = np.hypot((x-.31)*1.16, (y-.64)*.97)
    wave = np.sin(110*r + .75*np.sin(TAU*(x+y)*3))
    top = np.array([112, 75, 49]) + (wave*5.2 - 8*np.maximum(wave, 0)**6 + rng.normal(0, 2.1, x.shape))[:,:,None]
    png(folder/'end_grain.png', top)
    islands = np.sin(23*x + .8*np.cos(y*37)) + np.sin(y*48-.5*np.sin(x*81)) + .7*np.sin(109*(x+y))
    powder = np.clip((islands-.65)*.54 + rng.normal(0, .21, x.shape), 0, 1)
    pigment = np.array([108, 42, 31]) + powder[:,:,None]*np.array([60, 37, 21])
    pigment += rng.normal(0, 3.5, x.shape)[:,:,None]
    png(folder/'cinnabar.png', pigment)


def material(name, colour, roughness, texture=None, metal=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get('Principled BSDF')
    srgb = [int(colour[i:i+2], 16)/255 for i in (0, 2, 4)]
    linear = [v/12.92 if v < .04045 else ((v+.055)/1.055)**2.4 for v in srgb]
    shader.inputs['Base Color'].default_value = (*linear, 1)
    shader.inputs['Roughness'].default_value = roughness
    shader.inputs['Metallic'].default_value = metal
    if texture:
        tex = mat.node_tree.nodes.new('ShaderNodeTexImage')
        tex.image = bpy.data.images.load(str(texture), check_existing=True)
        tex.image.pack()
        mat.node_tree.links.new(tex.outputs['Color'], shader.inputs['Base Color'])
    return mat


def mesh(name, verts, faces, materials):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.parent = root
    for mat in materials:
        data.materials.append(mat)
    return obj


def block(name, size, centre, mat, bevel):
    bpy.ops.mesh.primitive_cube_add(size=1, location=centre)
    obj = bpy.context.object
    obj.name = name
    obj.parent = root
    for vert in obj.data.vertices:
        for axis in range(3):
            vert.co[axis] *= size[axis]
    uv = obj.data.uv_layers.active
    for face in obj.data.polygons:
        for loop in face.loop_indices:
            p = obj.data.vertices[obj.data.loops[loop].vertex_index].co
            if abs(face.normal.z) > .5:
                uv.data[loop].uv = (p.y / size[1] + .5, p.x / size[0] + .5)
            else:
                along = p.x / size[0] if abs(face.normal.y) > .5 else p.y / size[1]
                uv.data[loop].uv = (p.z * 1.45 + .42, along + .5)
    obj.data.materials.append(mat)
    if bevel:
        chamfer = obj.modifiers.new('Edges softened by use', 'BEVEL')
        chamfer.width = bevel
        chamfer.segments = 3
        obj.modifiers.new('Flat faces', 'WEIGHTED_NORMAL')
    return obj


def handle(wood, finish, end):
    # A broad heel, finger hollow, and rounded, comfortably narrow palm cap.
    profile = [(0.185,.166),(.194,.188),(.203,.202),(.216,.204),(.228,.199),(.236,.182),(.244,.177),
               (.250,.186),(.262,.186),(.271,.173),(.281,.163),(.305,.145),(.344,.126),(.398,.116),
               (.452,.117),(.507,.126),(.564,.144),(.619,.159),(.672,.169),(.715,.170),(.754,.163),
               (.785,.151),(.808,.133),(.821,.114),(.828,.090),(.832,.061),(.835,.028)]
    count = 64
    verts, faces, uvs, slots = [], [], [], []
    for j,(z,r) in enumerate(profile):
        for i in range(count):
            a = TAU*i/count
            radius = r*(1+.009*math.sin(3*a+z*2.0)+.006*math.sin(7*a-z*5))
            verts.append((radius*math.cos(a)+.011*(z-.4), radius*.94*math.sin(a), z))
        if not j:
            continue
        for i in range(count):
            k = (i+1)%count
            face = [(j-1)*count+i,(j-1)*count+k,j*count+k,j*count+i]
            faces.append(face)
            if z >= .808:
                uvs.append([(verts[v][0]/.36+.5,verts[v][1]/.36+.5) for v in face])
                slots.append(2)
            else:
                v0 = (profile[j-1][0]-.18)/.655
                v1 = (z-.18)/.655
                uvs.append([(i/count,v0),((i+1)/count,v0),((i+1)/count,v1),(i/count,v1)])
                slots.append(1 if .619<z<.81 or .235<z<.27 else 0)
    last = list(range(len(verts)-count,len(verts)))
    faces += [last,list(reversed(range(count)))]
    uvs += [[(verts[k][0]/.36+.5,verts[k][1]/.36+.5) for k in face] for face in faces[-2:]]
    slots += [2, 0]
    obj = mesh('Hand-turned pearwood grip', verts, faces, [wood, finish, end])
    uv = obj.data.uv_layers.new()
    for face, coords, slot in zip(obj.data.polygons, uvs, slots):
        face.material_index = slot
        face.use_smooth = True
        for idx,p in zip(face.loop_indices,coords):
            uv.data[idx].uv = p
    return obj


def line(name, points, width, mat, smooth=False):
    curve = bpy.data.curves.new(name, 'CURVE')
    curve.dimensions = '3D'
    curve.bevel_depth = width
    curve.bevel_resolution = 2 if smooth else 1
    curve.resolution_u = 8
    if smooth:
        path = curve.splines.new('BEZIER')
        path.bezier_points.add(len(points)-1)
        for p,co in zip(path.bezier_points,points):
            p.co = co
            p.handle_left_type = p.handle_right_type = 'AUTO'
    else:
        path = curve.splines.new('POLY')
        path.points.add(len(points)-1)
        for p,co in zip(path.points,points):
            p.co = (*co,1)
    obj = bpy.data.objects.new(name,curve)
    scene.collection.objects.link(obj)
    obj.parent = root
    curve.materials.append(mat)
    return obj


def weather_edge(obj, centre, length, depth, pale):
    # A narrow triangular knock through the outer lip exposes the dull wood below.
    x, y, z = centre
    points = [(x-length*.55,y-.030),(x+length*.10,y+depth),(x+length*.50,y-.030)]
    verts = [(a,b,z+h) for (a,b),h in zip(points,(.034,0,.018))]
    verts += [(a,b,z+.075) for a,b in points]
    cutter = mesh('Edge knock tool',verts,[(0,1,2),(5,4,3),(0,3,4,1),(1,4,5,2),(2,5,3,0)],[pale])
    bevel = obj.modifiers.new('Worn rim knock','BOOLEAN')
    bevel.operation = 'DIFFERENCE'
    bevel.material_mode = 'TRANSFER'
    bevel.object = cutter
    bpy.context.view_layer.objects.active = obj
    # Bevel the timber first to leave the nick relatively sharp.
    for modifier in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    bpy.data.objects.remove(cutter,do_unlink=True)


def twist(centres, core, yarn):
    # Two loose, individually shaded plies are legible around the dark cord core.
    centres = [Vector(p) for p in centres]
    trace = []
    for i in range(len(centres)-1):
        a,b = centres[max(0,i-1)],centres[i]
        c,d = centres[i+1],centres[min(len(centres)-1,i+2)]
        steps = max(4,round((c-b).length/.0048))
        for step in range(steps):
            u = step / steps
            trace.append(.5*((2*b)+(-a+c)*u+(2*a-5*b+4*c-d)*u*u+(-a+3*b-3*c+d)*u*u*u))
    trace.append(centres[-1])
    line('Old flax lanyard',trace,.0073,core)
    strands = [[],[]]
    normal = Vector((0,0,1))
    distance = 0.
    for i,p in enumerate(trace):
        tangent = (trace[min(i+1,len(trace)-1)]-trace[max(i-1,0)]).normalized()
        normal = (normal-normal.dot(tangent)*tangent).normalized()
        cross = tangent.cross(normal)
        if i:
            distance += (p-trace[i-1]).length
        phase = TAU*distance/.048
        offset = .0058*(normal*math.cos(phase)+cross*math.sin(phase))
        strands[0].append(p+offset)
        strands[1].append(p-offset)
    for i, strand in enumerate(strands):
        line('Twisted flax ply',strand,.0046,yarn[i])


def seal_face(ink):
    # Raised, mirror-cut seal strokes spell 青山 when pressed onto paper. Each
    # face is proud of the dry ground; the lateral edges retain a little colour.
    strokes = [(-.003,-.255,.550,.024),(-.004,.255,.548,.024),(-.270,0,.024,.524),(.269,0,.023,.526),
               (-.146,.172,.173,.023),(-.146,.117,.153,.022),(-.146,.062,.185,.025),(-.147,.139,.023,.191),
               (-.213,-.098,.024,.241),(-.073,-.104,.024,.232),(-.144,.009,.164,.025),(-.144,-.070,.140,.024),
               (-.144,-.140,.140,.024),(-.094,-.209,.063,.023),(.136,.005,.025,.372),(.056,-.047,.023,.241),
               (.215,-.044,.023,.248),(.135,-.166,.185,.026)]
    for i,(x,y,w,h) in enumerate(strokes):
        block('Cinnabar relief %02d' % i, (w,h,.022), (x,y,.011), ink,.0025)


with tempfile.TemporaryDirectory() as temp:
    folder = Path(temp)
    grain_maps(folder)
    wood = material('Pearwood, darkened grain', '683f2a', .64, folder/'timber.png')
    finish = material('Thumb-burnished shoulder', '895e43', .37, folder/'timber.png')
    end = material('Polished end grain', '80553a', .42, folder/'end_grain.png')
    ink = material('Dry cinnabar paste', '933e32', .91, folder/'cinnabar.png')
    crust = material('Oxidised pigment at the heel', '603029', .84)
    cord = material('Faded flax cord', '554c3d', .98)
    yarn = [material('Flax, rubbed and darkened', '766956', .99), material('Flax raised nap', '8d7d62', .97)]
    pale = material('Scuffed wood at chip', '74513a', .82)
    floss = material('Light strands of flax', 'a49779', .96)
    dark = material('Dark carving recess', '38281d', .92)
    base = block('Old pearwood seal block',(.676,.611,.158),(0,0,.114),wood,.024)
    weather_edge(base,(-.205,-.3055,.134),.093,.016,pale)
    weather_edge(base,(.248,-.3055,.142),.051,.011,pale)
    block('Ground for the characters',(.645,.582,.031),(0,0,.0365),crust,.009)
    block('Caked pigment lip',(.654,.590,.020),(0,0,.042),ink,.009)
    shelf = block('Chamfered upper shoulder',(.644,.579,.039),(0,0,.184),finish,.017)
    weather_edge(shelf,(-.205,-.2895,.179),.079,.012,pale)
    grip = handle(wood,finish,end)
    # Drill the cross hole under the polished crown and thread a loose keeper through it.
    bpy.ops.mesh.primitive_cylinder_add(vertices=20,radius=.022,depth=.46,location=(0,-.009,.705),rotation=(0,math.pi/2,0))
    bore = bpy.context.object
    cut = grip.modifiers.new('Keeper cord through-hole','BOOLEAN')
    cut.operation='DIFFERENCE'; cut.object=bore
    bpy.context.view_layer.objects.active=grip
    bpy.ops.object.modifier_apply(modifier=cut.name)
    bpy.data.objects.remove(bore, do_unlink=True)
    cord_points = [(-.168,-.009,.705),(.172,-.009,.705),(.188,-.059,.667),(.167,-.104,.566),(.148,-.153,.462),
                   (.112,-.178,.379),(.034,-.183,.343),(-.065,-.160,.365),(-.140,-.103,.468),(-.189,-.043,.605),(-.168,-.009,.705)]
    twist(cord_points[1:],cord,yarn)
    line('Frayed knot tail',[(.167,-.102,.571),(.176,-.117,.553),(.201,-.126,.555),(.219,-.132,.534)],.007,cord,True)
    for offset in (0,.005,-.005):
        line('Loose flax fibres',[(.21,-.13,.545),(.225+offset,-.131+offset,.523),(.22+offset*2,-.132+offset,.503+offset)],.0019,floss,True)
    # Small split and rubbed nicks in the shoulder, visible from the reading angle.
    line('Hairline in the cap',[(.028,.137,.795),(.046,.122,.808),(.055,.105,.817),(.063,.087,.821)],.002,dark)
    for x in (-.241,.216):
        line('Knife nick',[(x,-.293,.185),(x+.017,-.289,.194),(x+.032,-.276,.201)],.0027,end)
    seal_face(ink)
    OUT.parent.mkdir(parents=True,exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT),export_format='GLB',export_apply=True,export_yup=True,export_image_format='AUTO')

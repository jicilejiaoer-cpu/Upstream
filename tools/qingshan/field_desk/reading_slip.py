"""Model the loose progress slip and a tarnished wire clip for the notebook desk."""
import math
from pathlib import Path

import bpy
from mathutils import Vector

OUTPUT = Path(__file__).resolve().parents[3] / "game/assets/field_desk/register/reading_slip.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, roughness, metallic=0):
    value = bpy.data.materials.new(name)
    value.use_nodes = True
    node = value.node_tree.nodes["Principled BSDF"]
    node.inputs["Base Color"].default_value = (*color,1)
    node.inputs["Roughness"].default_value = roughness
    node.inputs["Metallic"].default_value = metallic
    return value


def shell():
    nx,ny=42,60
    verts,faces,uv=[],[],[]
    for j in range(ny+1):
        for i in range(nx+1):
            u,v=i/nx,j/ny
            x,y=(u-.5)*3,(v-.5)*4.4
            deckle=.007*math.sin(i*13+j*7)+.004*math.cos(i*23-j*12)
            if i in (0,nx): x+=deckle
            if j in (0,ny): y+=deckle
            ridge=.014*math.exp(-((v-.46)/.031)**2)
            curl=.07*max(0,1-((u-.98)/.24)**2-((v-.08)/.17)**2)**2
            z=.009+.006*math.sin(u*4.1+v*7.7)+ridge+curl
            verts.append((x,y,z))
            uv.append((u,v))
            if i and j:
                n=len(verts)-1
                faces.append((n-nx-2,n-nx-1,n,n-1))
    mesh=bpy.data.meshes.new("Survey slip")
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    layer=mesh.uv_layers.new()
    for polygon in mesh.polygons:
        polygon.use_smooth=True
        for k in polygon.loop_indices:
            layer.data[k].uv=uv[mesh.loops[k].vertex_index]
    paper=bpy.data.objects.new("ReadingSlip",mesh)
    bpy.context.scene.collection.objects.link(paper)
    mesh.materials.append(material("Field stock",(.67,.58,.40),.98))
    thickness=paper.modifiers.new("Paper edge","SOLIDIFY")
    thickness.thickness=.012
    return paper


def clip():
    # A single bent brass wire crosses the torn upper edge and folds around it.
    center=(-1.09,2.15)
    path=[(-.081,-.34),(-.081,.095)]
    for i in range(19):
        a=math.pi-math.pi*i/18
        path.append((.081*math.cos(a),.095+.081*math.sin(a)))
    path.append((.081,-.28))
    for i in range(19):
        a=-math.pi*i/18
        path.append((.062*math.cos(a)+.019,-.28+.062*math.sin(a)))
    path.extend([(-.043,.036),(-.038,.065),(-.008,.070),(.008,.041),(.007,-.165)])
    curve=bpy.data.curves.new("Clip wire","CURVE")
    curve.dimensions='3D'
    curve.bevel_depth=.012
    curve.bevel_resolution=2
    spline=curve.splines.new('POLY')
    spline.points.add(len(path)-1)
    for i,(x,y) in enumerate(path):
        spline.points[i].co=(*Vector((center[0]+x+.12*y,center[1]+y,.033+.006*math.sin(i/9))),1)
    obj=bpy.data.objects.new("Darkened paperclip",curve)
    bpy.context.scene.collection.objects.link(obj)
    curve.materials.append(material("Oxidised brass",(.15,.12,.07),.61,.56))


shell()
clip()
bpy.ops.export_scene.gltf(filepath=str(OUTPUT),export_format='GLB',export_apply=True)

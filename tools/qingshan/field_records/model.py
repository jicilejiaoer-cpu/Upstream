"""Build and render the six field record variants. Run print_surfaces.py, then blender -b -P model.py.
Optional subset: blender -b -P model.py -- fund water. All assets share one orthographic lens.
"""
import bpy
import math
from mathutils import Vector
from pathlib import Path
import random
import sys

ROOT = Path(__file__).resolve().parents[3]
WORK = ROOT / 'build/field_records'
DEST = ROOT / 'game/assets/field_records'
DEST.mkdir(parents=True,exist_ok=True)
TAU = math.tau
PI = math.pi


def rgba(s):
    s = s.lstrip('#')
    channel = [int(s[i:i+2],16)/255 for i in (0,2,4)]
    return (*[v/12.92 if v < .04045 else ((v+.055)/1.055)**2.4 for v in channel],1)


def mat(name, color, rough=.7, tex=None, metal=0, trans=0, glow=0):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    shader=m.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value=rgba(color)
    shader.inputs['Roughness'].default_value=rough
    shader.inputs['Metallic'].default_value=metal
    shader.inputs['Transmission Weight'].default_value=trans
    shader.inputs['IOR'].default_value=1.43
    if glow:
        shader.inputs['Emission Color'].default_value=rgba(color)
        shader.inputs['Emission Strength'].default_value=glow
    if tex:
        image=bpy.data.images.load(str(WORK/f'{tex}.png'),check_existing=True)
        image.pack()
        node=m.node_tree.nodes.new('ShaderNodeTexImage')
        node.image=image
        m.node_tree.links.new(node.outputs['Color'],shader.inputs['Base Color'])
    return m


def geometry(name, verts, faces, material, uv=None, smooth=False):
    data=bpy.data.meshes.new(name)
    data.from_pydata(verts,[],faces)
    data.update()
    obj=bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(material)
    if uv:
        layer=data.uv_layers.new()
        for face,coords in zip(data.polygons,uv):
            for index,coord in zip(face.loop_indices,coords):
                layer.data[index].uv=coord
    for face in data.polygons:
        face.use_smooth=smooth
    return obj


def bevel(obj, width, steps=2):
    if width:
        mod=obj.modifiers.new('Worn edge','BEVEL')
        mod.width=width
        mod.segments=steps
        obj.modifiers.new('Broad face normals','WEIGHTED_NORMAL')
    return obj


def block(name, pos, size, material, edge=.015):
    bpy.ops.mesh.primitive_cube_add(size=1,location=pos)
    obj=bpy.context.object
    obj.name=name
    for vert in obj.data.vertices:
        vert.co.x*=size[0];vert.co.y*=size[1];vert.co.z*=size[2]
    obj.data.materials.append(material)
    return bevel(obj,edge)


def ring_body(name,profile,pos,material,n=64):
    """Revolve a directed radial section; repeated radius-zero rings close the ends."""
    verts=[];faces=[];uv=[]
    for j,(r,z) in enumerate(profile):
        for i in range(n):
            a=TAU*i/n
            verts.append((r*math.cos(a),r*math.sin(a),z))
        if j:
            for i in range(n):
                k=(i+1)%n
                faces.append(((j-1)*n+i,(j-1)*n+k,j*n+k,j*n+i))
                v0=(j-1)/(len(profile)-1);v1=j/(len(profile)-1)
                uv.append([(i/n,v0),((i+1)/n,v0),((i+1)/n,v1),(i/n,v1)])
    obj=geometry(name,verts,faces,material,uv,True)
    obj.location=pos
    return obj


def cord(name, points, thickness, material, smooth=False):
    data=bpy.data.curves.new(name,'CURVE')
    data.dimensions='3D'
    data.resolution_u=5
    data.bevel_depth=thickness
    data.bevel_resolution=1
    if smooth:
        spline=data.splines.new('BEZIER')
        spline.bezier_points.add(len(points)-1)
        for knot,co in zip(spline.bezier_points,points):
            knot.co=co
            knot.handle_left_type=knot.handle_right_type='AUTO'
    else:
        spline=data.splines.new('POLY')
        spline.points.add(len(points)-1)
        for knot,co in zip(spline.points,points):knot.co=(*co,1)
    obj=bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(material)
    return obj


def shaft(name,a,b,r,material,vertices=12):
    vec=Vector(b)-Vector(a)
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices,radius=r,depth=vec.length,location=(Vector(a)+Vector(b))*.5)
    obj=bpy.context.object
    obj.name=name
    obj.rotation_euler=vec.to_track_quat('Z','Y').to_euler()
    obj.data.materials.append(material)
    return bevel(obj,min(r*.17,.009),1)


def book(settled):
    cover=mat('Patched indigo binding','394b49',.91,'cloth')
    page_edges=[mat('Cut edge %d'%i,c) for i,c in enumerate(['ad926a','b99f77','cbb58d','c2a77c'])]
    marking=mat('Ledger ribbon, faded brick-red','7d4334')
    thread=mat('Binding twine','a68d65')
    pen_glaze=mat('Pooling in the celadon incisions','44695e',.32)
    glaze=mat('Longquan-coloured stoneware glaze','83aaa0',.26)
    foot=mat('Unglazed biscuit foot','8b7c64',.87)
    printing={s:mat('Ruled account '+s,'ffffff',.88,'page_'+s+('' if settled else '_pending')) for s in ('left','right')}
    for x in (-.69,.69):
        board=block('Cloth-covered board',(x,0,.068),(1.39,1.93,.103),cover,.043)
    block('Rounded cloth spine',(0,0,.061),(.17,1.96,.122),cover,.046)
    # Each leaf rises beside the sewn gutter and settles towards its fore-edge.
    divisions=22
    def level(t):
        return .223+.092*math.sin(t*PI)-.108*math.exp(-t*12)-.047*t
    for side,sgn in [('left',-1),('right',1)]:
        for layer in range(5):
            top=[]; faces=[]; uv=[]
            width=1.307+layer*.0014
            half=.909+layer*.0025
            for i in range(divisions+1):
                t=i/divisions
                x=sgn*(.013+width*t)
                relief=level(t)-.114
                z=.105+(layer+1)*.022+relief*(.35+.13*layer)
                for y in [-half,half]:
                    top.append((x,y+.016*math.sin(3.1*t+layer*.11),z+.009*(y/half)*math.sin(PI*t)))
                if i:
                    n=2*i
                    quad=(n-2,n,n+1,n-1) if sgn>0 else (n-2,n-1,n+1,n)
                    faces.append(quad)
                    uv.append([(top[k][0]/width if sgn>0 else 1+top[k][0]/width,(top[k][1]+half)/(2*half)) for k in quad])
            surface=geometry('Printed account leaf' if layer==4 else 'Folded signatures',top,faces,printing[side] if layer==4 else page_edges[layer],uv)
            solid=surface.modifiers.new('Leaf block thickness','SOLIDIFY')
            solid.thickness=.022
            if layer==4:
                surface.data.materials.append(page_edges[3]);solid.material_offset=1
    cord('Sewn gutter',[(0,-.907,.126),(0,0,.124),(0,.918,.127)],.012,thread)
    ribbon=geometry('Bookmark protruding from the gutter',[(-.085,-.82,.087),(.028,-.82,.086),(.029,-1.27,.025),(-.02,-1.228,.026),(-.09,-1.26,.025)],[(0,1,2,3,4)],marking)
    solid=ribbon.modifiers.new('Woven ribbon','SOLIDIFY');solid.thickness=.012
    if not settled:
        return
    for idx,(x,y,r) in enumerate([(.68,-.48,.224),(1.017,-.12,.20)]):
        z=.105+5*.022+(level(x/1.312)-.114)*.87
        ring_body('Biscuit ring of tally',[(0,0),(.68*r,0),(.72*r,.025),(0,.026)],(x,y,z),foot,48)
        shape=[(0,.014),(.80*r,.014),(.95*r,.034),(r,.064),(.96*r,.091),(.83*r,.108),(.54*r,.114),(0,.111)]
        ring_body('Glazed porcelain counting piece',shape,(x,y,z),glaze)
        for rr in [.61*r,.77*r]:
            pts=[(x+rr*math.cos(i*TAU/40),y+rr*math.sin(i*TAU/40),z+(.112 if rr<.7*r else .11)) for i in range(41)]
            cord('Incised circle in glaze',pts,.006,pen_glaze)
        for n in range(idx+1):
            yy=y+.028*(n-(idx*.5))
            cord('Tally nick',[(x-.043,yy,z+.114),(x+.042,yy+.003,z+.114)],.008,pen_glaze)


def arch_front(x,y,z,r,foot_z,top,width,depth,material,brick):
    arc=[(x+r*math.cos(PI-i*PI/16),z+r*math.sin(PI-i*PI/16)) for i in range(17)]
    verts=[];faces=[]
    for i,(xx,zz) in enumerate(arc):
        verts += [(xx,y,zz),(xx,y,top),(xx,y+depth,zz),(xx,y+depth,top)]
        if i:
            n=i*4
            faces += [(n-4,n,n+1,n-3),(n-1,n+3,n+2,n-2),(n-2,n+2,n,n-4),(n-3,n+1,n+3,n-1)]
    geometry('Vault above the fire door',verts,faces,material)
    for sign in (-1,1):
        inner=x+sign*r;outer=sign*width/2
        block('Plastered door jamb',((inner+outer)/2,y+depth/2,(foot_z+top)/2),(abs(outer-inner),depth,top-foot_z),material,.013)
    for i in range(10):
        a=i*PI/10+.012;b=(i+1)*PI/10-.012
        pts=[(x+rr*math.cos(t),yy,z+rr*math.sin(t)) for yy in [y-.042,y+.014] for rr,t in [(r,a),(r+.14,a),(r+.14,b),(r,b)]]
        mesh=geometry('Weathered voussoir',pts,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],brick[i%len(brick)])
        bevel(mesh,.008)
    for s in (-1,1):
        for ii in range(2):
            block('Jamb brick',(x+s*(r+.070),y-.017,foot_z+(z-foot_z)*(ii+.5)/2),(.139,.084,(z-foot_z)/2-.008),brick[(ii+1)%len(brick)],.009)


def narrow_shell_tile(name,xc,y0,y1,z0,z1,r,material):
    verts=[];faces=[];uv=[]
    for i in range(13):
        a=PI*i/12
        for y,z in ((y0,z0),(y1,z1)):
            verts.append((xc+r*math.cos(a),y,z+.7*r*math.sin(a)))
        if i:
            n=i*2
            faces.append((n-2,n,n+1,n-1));uv.append([((i-1)/12,0),(i/12,0),(i/12,1),((i-1)/12,1)])
    ob=geometry(name,verts,faces,material,uv)
    mod=ob.modifiers.new('Earthenware tile edge','SOLIDIFY');mod.thickness=.024


def flame(name,x,y,z,w,h,material,lean):
    n=9
    verts=[];faces=[]
    for j,(rr,hh) in enumerate([(0,0),(1,.13),(.78,.41),(.46,.70),(0,1)]):
        for i in range(n):
            a=i*TAU/n
            verts.append((x+lean*hh**1.35+w*rr*math.cos(a),y+w*.64*rr*math.sin(a),z+h*hh))
        if j:
            for i in range(n):
                k=(i+1)%n;faces.append(((j-1)*n+i,(j-1)*n+k,j*n+k,j*n+i))
    geometry(name,verts,faces,material,smooth=True)

def hearth(lit):
    shade='' if lit else '_cold'
    earth=mat('Aged lime over rammed earth','a28765',.96,'clay'+shade)
    hearthstone=mat('Smoke-blackened granite cooktop','645e51',.84,'stone'+shade)
    timber=mat('Fumed chestnut rafters','544535',.83,'cinder')
    bricks=['744e3b','9c7258','876449','695444'] if lit else ['655f55','82796c','716b60','514e47']
    clay=[mat('Hand-fired clay '+str(i),c) for i,c in enumerate(bricks)]
    mortar=mat('Dark flue mortar','655e4f')
    ash=mat('Charcoal ash','807d70')
    black=mat('Soot above the door','34332d',.96)
    basin=mat('Seasoned iron wok','3c403a',.47,metal=.42)
    tile=mat('Old grey pantile','444c48',.85,'tile'+shade)
    tip=mat('Char on the split ends','413c33',.88,'cinder')
    fire_orange=mat('Red embers','d04c1a',.72,glow=1.8)
    fire_yellow=mat('Flame cores','ffa83c',.68,glow=2.9)
    block('Foundation',(0,.04,.065),(2.10,1.62,.13),hearthstone,.04)
    block('Clay curb',(0,.17,.16),(2.07,1.41,.19),earth,.035)
    block('Floor of firebox',(-.15,-.50,.187),(1.05,.66,.095),ash,.025)
    block('Ash-stained interior',(-.15,-.07,.49),(.98,.13,.68),black,.025)
    block('Back body of the stove',(0,.37,.56),(2.06,.93,.82),earth,.04)
    arch_front(-.23,-.795,.497,.355,.165,1.00,2.03,.34,earth,clay)
    block('Left thickness of firebox',(-.859,-.36,.57),(.30,.35,.86),earth,.015)
    block('Right thickness of firebox',(.65,-.38,.55),(.72,.40,.83),earth,.024)
    block('Flagstone stove lip',(0,.025,1.025),(2.13,1.68,.11),hearthstone,.042)
    # A large iron wok is sunk into its soot ring. Two side ears distinguish it from a lid.
    sx,sy=-.28,-.21
    ring_body('Fired clay stove ring',[(0,0),(.52,0),(.52,.024),(.477,.056),(.411,.054),(.40,.018),(0,.016)],(sx,sy,1.067),black)
    ring_body('Concave iron wok',[(.01,0),(.26,.024),(.369,.075),(.407,.123),(.415,.138),(.399,.144),
                                  (.36,.105),(.30,.058),(.21,.032),(.04,.013),(.01,.013)],(sx,sy,1.095),basin)
    for s in (-1,1):
        cord('Forged wok ear',[(sx+s*.388,sy-.095,1.210),(sx+s*.481,sy-.074,1.247),
                               (sx+s*.493,sy+.065,1.252),(sx+s*.385,sy+.092,1.221)],.021,basin,True)
    # The rear and left return stand, with the front and right wall cut away.
    block('Rear kitchen wall',(0,.741,1.10),(2.08,.14,1.98),earth,.035)
    block('Partial left return',(-.966,.29,1.14),(.16,.85,1.78),earth,.027)
    for row in range(3):
        for col in range(2+(row==1)):
            xx=.77-row*.08-col*.21
            block('Exposed brick under plaster',(xx,-.803,.32+row*.112),(.198,.027,.084),clay[(row+col)%4],.008)
    for col in range(4):
        block('Rafter tail',(-.91+col*.60,.34,1.788),(.10,.99,.11),timber,.015).rotation_euler.x=.17
    block('Eaves beam',(0,-.076,1.79),(2.15,.118,.13),timber,.015)
    # Overlapping runs of grey clay tiles reveal the terracotta end section at the eave.
    for i in range(9):
        for j in range(3):
            ya=-.26+j*.336;yb=ya+.365
            zz=1.835+.245*(ya+.26)+.014*j
            narrow_shell_tile('Curved kitchen roof tile',-.97+i*.244,ya,yb,zz,zz+.091,.139,tile)
    # Brick chimney pier passes through the narrow rear roof, with dark open flue.
    cx,cy=.61,.48
    block('Flue stack mortar',(cx,cy,1.92),(.452,.404,1.63),mortar,.020)
    for row in range(7):
        z=1.35+row*.202
        if row%2:
            block('Flue brick',(cx,cy-.188,z),(.453,.066,.176),clay[(row+1)%4],.011)
            for offs in [-.108,.108]:
                block('Return brick',(cx+.214,cy+offs,z),(.062,.195,.176),clay[(row+2)%4],.010)
        else:
            for offs in [-.114,.114]:
                block('Staggered flue brick',(cx+offs,cy-.191,z),(.210,.059,.176),clay[(row+1)%4],.009)
            block('Return brick',(cx+.214,cy,z),(.062,.398,.176),clay[(row+2)%4],.011)
    cap_z=2.727
    for off in [-1,1]:
        block('Open flue cap',(cx,cy+off*.201,cap_z),(.555,.102,.132),clay[3],.015)
        block('Open flue side',(cx+off*.226,cy,cap_z),(.103,.310,.132),clay[3],.014)
    block('Deep dark opening',(cx,cy,cap_z-.054),(.37,.30,.015),black,.001)
    for i,(x,dx) in enumerate([(-.42,.119),(-.21,-.047),(-.04,-.116)]):
        shaft('Partially burnt billet',(x,-.815,.232),(x+dx,-.283,.269),.074,tip,10)
        if lit:
            cord('Incandescent split',[(x-.034,-.816,.263),(x+.002,-.724,.302),
                                       (x+dx*.59,-.508,.317)],.015,fire_orange)
    if lit:
        for x,y,w,h,lean in [(-.43,-.515,.104,.28,.11),(-.25,-.48,.13,.41,.035),(-.07,-.49,.095,.26,-.04)]:
            flame('Ember tongue',x,y,.294,w,h,fire_orange,lean)
            flame('Yellow heart',x,y-.041,.293,w*.55,h*.68,fire_yellow,lean*.55)


def water(clear):
    glass=mat('Blown specimen glass','e1efe4',.18,trans=.45)
    glass.node_tree.nodes.get('Principled BSDF').inputs['Alpha'].default_value=.19
    rim=mat('Dense glass heel and collar','a7c1b1',.23,trans=.28)
    rim.node_tree.nodes.get('Principled BSDF').inputs['Alpha'].default_value=.65
    glass.node_tree.nodes.get('Principled BSDF').inputs['IOR'].default_value=1.46
    liquid=mat('Settled spring water' if clear else 'Winter suspended silt',
               'a1cfbf' if clear else 'ad9668',.13 if clear else .27,trans=.36 if clear else .12)
    liquid.node_tree.nodes.get('Principled BSDF').inputs['Alpha'].default_value=.57 if clear else .78
    liquid.node_tree.nodes.get('Principled BSDF').inputs['IOR'].default_value=1.333
    deposit=mat('Fine creek-bed sediment','758773' if clear else '705339',.92)
    particles=mat('Dark sand in sediment','7d8068' if clear else '716948',.87)
    wood=mat('Old cork stopper','8a663e',.92,'cork')
    cordage=mat('Flax thread discoloured by water','756346',.96)
    kraft=mat('Back of the tied label','b49c72')
    ink=mat('Sample label in ink','ffffff',.91,'sample_ticket')
    measure=mat('Thin etched volume marks','587363',.63)
    # A thick heel, broad rounded shoulders and a short glass collar are typical
    # of a stoppered specimen bottle. The revolved outer and inner walls join at the lip.
    profile=[(.001,.016),(.414,.016),(.456,.030),(.482,.060),(.492,.118),(.492,.30),
             (.491,1.06),(.486,1.20),(.472,1.277),(.436,1.348),(.362,1.415),(.263,1.474),
             (.211,1.511),(.202,1.55),(.201,1.68),(.231,1.691),(.244,1.715),(.244,1.770),
             (.228,1.790),(.181,1.792),(.159,1.778),(.159,1.548),(.173,1.497),(.239,1.449),
             (.345,1.389),(.415,1.331),(.449,1.261),(.460,1.19),(.460,.17),(.433,.118),
             (.347,.102),(.17,.107),(.001,.116)]
    ring_body('Hand-blown specimen bottle',profile,(0,0,0),glass,80)
    ring_body('Thick glass at the foot',[(.478,.055),(.489,.076),(.493,.100),(.492,.125),(.487,.138)],(0,0,0),rim,80)
    ring_body('Rolled rim at the mouth',[(.232,1.698),(.245,1.718),(.245,1.767),(.232,1.787)],(0,0,0),rim,80)
    zlevel=1.04 if clear else .978
    silt_top=.175 if clear else .332
    ring_body('Liquid and pronounced meniscus',[(.001,silt_top-.008),(.449,silt_top-.008),
              (.453,silt_top+.013),(.453,zlevel-.014),(.450,zlevel+.008),(.425,zlevel),(.38,zlevel-.007),(.001,zlevel-.007)],
              (0,0,0),liquid,80)
    # The sediment settles unevenly along the curved heel. Fine specks are visible
    # just above the denser lower stratum in the murky sample.
    n=64;verts=[];faces=[]
    for j,(r,z) in enumerate([(.002,.112),(.37,.116),(.43,.137),(.448,.17),
                              (.452,silt_top+.003),(.001,silt_top)]):
        for i in range(n):
            a=TAU*i/n
            drift=(.007 if clear else .022)*(math.sin(3*a)+.4*math.sin(7*a+.5)) if j==4 else 0
            verts.append((r*math.cos(a),r*math.sin(a),z+drift))
        if j:
            for i in range(n):
                k=(i+1)%n;faces.append(((j-1)*n+i,(j-1)*n+k,j*n+k,j*n+i))
    geometry('Settled silt bed',verts,faces,deposit,smooth=True)
    # Ink size and a separate paper tag leave most of the water column visible.
    ring_body('Cut cork',[(.001,1.68),(.163,1.68),(.183,1.77),(.207,1.938),(.201,1.971),(.001,1.971)],(0,0,0),wood,64)
    for i in range(2):
        pts=[]
        for k in range(61):
            a=TAU*k/60
            pts.append((.212*math.cos(a),.212*math.sin(a),1.596+i*.036+.009*math.cos(a-.9)))
        cord('Twice-bound flax',pts,.017,cordage)
    # The paper hangs off the right shoulder. Its front faces our camera, with a bent corner.
    dx=Vector((.872,.490,0))
    front=Vector((.490,-.872,0))
    centre=Vector((.531,-.334,1.127))
    def tagpoint(u,v,raise_to_front=0):
        return centre+dx*(u*.585)+Vector((0,0,v*.431+.026*u))+front*(raise_to_front+.026*u*u)
    planepts=[(-.5,-.5),(.5,-.5),(.5,.32),(.36,.5),(-.32,.5),(-.5,.35)]
    verts=[tagpoint(u,v) for u,v in planepts]
    ticket=geometry('Paper specimen label',verts,[tuple(range(6))],ink,[[(u+.5,v+.5) for u,v in planepts]])
    ticket.data.materials.append(kraft)
    mod=ticket.modifiers.new('Paper and worn edge','SOLIDIFY');mod.thickness=.014;mod.material_offset=1
    hole=tagpoint(-.31,.36,.009)
    knot=[(.14,-.16,1.596),(.246,-.24,1.55),(.307,-.294,1.425),tuple(hole)]
    cord('Cord through the ticket',knot,.012,cordage,True)
    cord('Frayed drawstring tail',[(.17,-.16,1.60),(.25,-.15,1.65),(.28,-.18,1.58)],.010,cordage,True)
    for i in range(6):
        z=.46+i*.111
        a0=-PI*.69
        pts=[(.494*math.cos(a0+t*.035),.494*math.sin(a0+t*.035),z) for t in range(6 if i%2==0 else 3)]
        cord('Etched witness line',pts,.0065,measure)
    seam=mat('Worn mould seam','718878',.41,trans=.28)
    seam.node_tree.nodes.get('Principled BSDF').inputs['Alpha'].default_value=.66
    for a in (.505,.505+PI):
        wall=[(.489,.145),(.493,.26),(.492,1.058),(.488,1.19),(.473,1.277),(.436,1.348),(.362,1.415),(.263,1.474)]
        cord('Old mould parting line',[(r*math.cos(a),r*math.sin(a),h) for r,h in wall],.0065,seam,True)
    # A single mesh of very small mineral specks keeps the model light.
    verts=[];faces=[]
    for i in range(23 if clear else 82):
        a=random.uniform(0,TAU);r=.436*math.sqrt(random.random())
        z=random.uniform(.16,.21 if clear else .55);e=random.uniform(.006,.015)
        x,y=r*math.cos(a),r*math.sin(a)
        n0=len(verts)
        verts.extend([(x-e,y,z),(x+e,y,z),(x,y+e,z),(x,y,z+e)])
        faces.extend([(n0,n0+1,n0+2),(n0+1,n0,n0+3),(n0+2,n0+1,n0+3),(n0,n0+2,n0+3)])
    geometry('Motes of suspended mineral',verts,faces,particles)


def render_item(item):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    random.seed(73)
    if item.startswith('fund'):book(item=='fund')
    elif item.startswith('hearth'):hearth(item=='hearth')
    else:water(item=='water_clear')
    parts=list(scene.objects)
    for obj in parts:obj.select_set(True)
    # An alpha-blended refracting liquid nested in a refracting bottle cannot
    # sort correctly in Godot's Compatibility renderer. The specimen view uses
    # one translucent outer glass and a coloured body with a genuine meniscus.
    # Restore Cycles' transmission for the photographed plate immediately after.
    realtime_sockets=[]
    if item.startswith('water'):
        for material in bpy.data.materials:
            if not material.use_nodes:
                continue
            bsdf=material.node_tree.nodes.get('Principled BSDF')
            if not bsdf or bsdf.inputs['Transmission Weight'].default_value<=0:
                continue
            material.use_backface_culling=True
            channels={'Transmission Weight':0.0}
            if 'water' in material.name or 'silt' in material.name:
                is_clear=item=='water_clear'
                channels.update({'Alpha':.57 if is_clear else .85,
                                 'Base Color':rgba('8fafa4' if is_clear else 'a08a65'),
                                 'Roughness':.35,'Specular IOR Level':.21})
            for channel,value in channels.items():
                socket=bsdf.inputs[channel]
                previous=socket.default_value
                realtime_sockets.append((socket,tuple(previous) if channel=='Base Color' else previous))
                socket.default_value=value
    bpy.ops.export_scene.gltf(filepath=str(DEST/f'{item}.glb'),export_format='GLB',export_apply=True,
                              export_image_format='AUTO',use_selection=True)
    for socket,value in realtime_sockets:
        socket.default_value=value
    # Look down from the same spot in every plate. Frame actual projected vertices,
    # including handles and flues, rather than relying on different model scales.
    cam=bpy.data.cameras.new('Archive orthographic lens')
    cam.type='ORTHO'
    cam.clip_start=.01
    cam.clip_end=50
    camera=bpy.data.objects.new('Fixed record camera',cam)
    scene.collection.objects.link(camera)
    scene.camera=camera
    direction=Vector((4.3,-7.8,6.4)).normalized()
    q=(-direction).to_track_quat('-Z','Y')
    camera.rotation_euler=q.to_euler()
    right=q@Vector((1,0,0));up=q@Vector((0,1,0))
    verts=[]
    deps=bpy.context.evaluated_depsgraph_get()
    for ob in parts:
        ev=ob.evaluated_get(deps)
        mesh=ev.to_mesh()
        verts.extend(ev.matrix_world@v.co for v in mesh.vertices)
        ev.to_mesh_clear()
    xv=[v.dot(right) for v in verts];yv=[v.dot(up) for v in verts]
    centre=right*((max(xv)+min(xv))*.5)+up*((max(yv)+min(yv))*.5)
    extent=max(max(xv)-min(xv),max(yv)-min(yv))
    camera.location=centre+direction*9
    cam.ortho_scale=extent/.875
    def softbox(name,loc,energy,size,color):
        data=bpy.data.lights.new(name,'AREA');data.energy=energy;data.shape='RECTANGLE';data.size=size;data.size_y=size*(1.9 if item.startswith('water') else .9);data.color=color
        light=bpy.data.objects.new(name,data);scene.collection.objects.link(light);light.location=loc
        light.rotation_euler=(Vector((0,0,.72))-Vector(loc)).to_track_quat('-Z','Y').to_euler()
    softbox('Window on the left',(-3.8,-4.7,6.0),490,4.1,(1,.91,.78))
    softbox('Soft sky bounce',(3.7,-1.4,3.0),145,3.2,(.78,.88,1))
    softbox('Rim of daylight',(.9,4.1,4.9),490,3.1,(1,.95,.88))
    if item=='hearth':
        sunlight=bpy.data.lights.new('Light from banked embers','POINT')
        sunlight.color=(1,.32,.08);sunlight.energy=11;sunlight.shadow_soft_size=.18
        ember=bpy.data.objects.new('Ember glow inside the vault',sunlight)
        scene.collection.objects.link(ember);ember.location=(-.23,-.57,.44)
    scene.world=bpy.data.worlds.new('Off-camera warm grey room')
    scene.world.use_nodes=True
    scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.58,.61,.59,1)
    scene.world.node_tree.nodes['Background'].inputs[1].default_value=.42
    scene.render.engine='CYCLES';scene.cycles.samples=40;scene.cycles.use_denoising=True
    scene.cycles.transparent_max_bounces=10
    try:
        cp=bpy.context.preferences.addons['cycles'].preferences
        cp.compute_device_type='METAL';cp.get_devices()
        for device in cp.devices:device.use=device.type=='METAL'
        if any(d.use for d in cp.devices):scene.cycles.device='GPU'
    except (RuntimeError,TypeError):pass
    scene.render.film_transparent=True
    scene.view_settings.view_transform='AgX'
    scene.view_settings.look='AgX - Medium High Contrast'
    scene.render.image_settings.file_format='PNG'
    scene.render.image_settings.color_mode='RGBA'
    scene.render.image_settings.color_depth='8'
    scene.render.resolution_x=640;scene.render.resolution_y=640;scene.render.resolution_percentage=100
    scene.render.filepath=str(DEST/f'{item}.png')
    bpy.ops.render.render(write_still=True)
    print('RECORD PLATE',item,len(parts),extent,tuple(centre))


items=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else ['fund','fund_pending','hearth','hearth_unrecorded','water','water_clear']
for item in items:
    render_item(item)

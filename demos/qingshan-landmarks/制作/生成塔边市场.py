"""塔边市场 · 体量试作。Blender --background --python build.py -- <输出目录>"""
import bpy
import math
import random
import sys
from pathlib import Path
from mathutils import Vector
import numpy as np

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
out = Path(args[0]) if args else Path(bpy.path.abspath("//"))
out.mkdir(parents=True, exist_ok=True)
rng = random.Random(47)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
for collection in list(bpy.data.collections):
    bpy.data.collections.remove(collection)

# Approximate local metres, based on photographs and the existing game footprint.
X_RADIUS, Y_RADIUS = 16.65, 10.15
COURT_X, COURT_Y, COURT_RADIUS = 3.0, -0.6, 4.05
TAU = math.tau
cos, sin, exp, pi = math.cos, math.sin, math.exp, math.pi

def collection(name):
    group = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(group)
    return group

def material(name, color, metallic=0.0):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1)
    m.use_nodes = True
    p = m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value = (*color, 1)
    p.inputs['Roughness'].default_value = 0.91 if metallic == 0 else 0.58
    p.inputs['Metallic'].default_value = metallic
    return m

def fiber_texture(mat):
    """A seamless original color tile. Long short-stroke fibres overlap in courses."""
    rs = np.random.default_rng(811)
    size = 512
    y,x = np.mgrid[0:size,0:size]
    grain = rs.normal(0,4.1,(size,size))
    for step, length, strength in [(2,40,13),(4,72,8),(11,100,5)]:
        random_field = rs.normal(0,1,(size//step+1, size//length+2))
        offset = .55*np.sin(TAU*x/size*2) + .9*np.sin(TAU*x/size+y/size*TAU)
        v = (y/step+offset) % (size//step)
        u = x/size*(size//length)
        j, i = v.astype(int),u.astype(int)
        f,g = v-j,u-i
        rows = random_field.shape[0]-1
        cols = size//length
        grain += strength*((1-f)*((1-g)*random_field[j,i]+g*random_field[j,(i+1)%cols])+f*((1-g)*random_field[(j+1)%rows,i]+g*random_field[(j+1)%rows,(i+1)%cols]))
    grain += 5*np.sin(TAU*(x/size*4 + .16*np.sin(TAU*y/size*3)))
    base = np.stack([122+grain*1.03,103+grain*.97,78+grain*.85],axis=2)
    pixels=np.ones((size,size,4),np.float32)
    pixels[:,:,:3]=np.clip(base/255,0,1)
    im=bpy.data.images.new("竹梢铺面 · 原创循环纹理",width=size,height=size)
    im.pixels.foreach_set(pixels.ravel())
    im.pack()
    node=mat.node_tree.nodes.new("ShaderNodeTexImage")
    node.image=im
    mat.node_tree.links.new(node.outputs['Color'], mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])

roof_mat=material("竹梢｜风化麦褐",(.35,.235,.12))
fiber_texture(roof_mat)
soffit=material("顶棚｜暖棕竹席",(.225,.12,.052))
def woven_infill(mat):
    width=256
    y,x=np.mgrid[0:width,0:width]
    rs=np.random.default_rng(944)
    braid=(np.cos(TAU*(x/8+.10*np.sin(TAU*y/16)))+np.cos(TAU*y/8))*.5
    values=braid*10 + rs.normal(0,3.6,(width,width))
    tone=np.stack([103+values,73+values*.87,46+values*.70],axis=2)
    rgba=np.ones((width,width,4),np.float32)
    rgba[:,:,:3]=np.clip(tone/255,0,1)
    im=bpy.data.images.new("原竹细编 · 原创循环纹理",width=width,height=width)
    im.pixels.foreach_set(rgba.ravel()); im.pack()
    node=mat.node_tree.nodes.new("ShaderNodeTexImage");node.image=im
    mat.node_tree.links.new(node.outputs["Color"],mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])

woven_infill(soffit)
reeds=material("檐梢｜深浅草束",(.32,.22,.11))
reeds_light=material("檐梢｜晒白的梢尖",(.44,.33,.18))
bamboo=material("原竹｜蜜色檩条",(.373,.208,.087))
steel=material("钢柱｜苔绿烤漆",(.088,.172,.067),.24)
trim=material("钢箍｜青灰",(.115,.15,.13),.48)
lime=material("片墙｜石灰白",(.82,.79,.70))
coping=material("压顶｜浅砂岩",(.62,.60,.51))
paving=material("台地｜浅灰磨石",(.50,.485,.44))
edge=material("台基｜暖灰混凝土",(.337,.327,.282))
grass=material("草坪｜鼠尾草绿",(.24,.305,.128))
gravel=material("天井｜洗石子",(.269,.258,.218))
wood=material("坐面｜栗木",(.40,.243,.125))
dark=material("门窗｜深木",(.125,.081,.047))
groups={k:collection(k) for k in ['01 · 悬链竹梢顶','02 · 竹檩与绿钢柱','03 · 白弧墙与入口','04 · 台地与天井','05 · 邻里坐席与服务间']}

class Mesh:
    def __init__(self):
        self.vertices=[]; self.faces=[]; self.ids=[]
    def point(self,p):
        self.vertices.append(tuple(p)); return len(self.vertices)-1
    def face(self,indices,mat=0):
        self.faces.append(tuple(indices)); self.ids.append(mat)
    def obj(self,name,group,mats,smooth=False,uv=False):
        mesh=bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices,[],self.faces)
        mesh.materials.clear()
        for m in mats: mesh.materials.append(m)
        mesh.update()
        obj=bpy.data.objects.new(name,mesh); groups[group].objects.link(obj)
        for face,idx in zip(mesh.polygons,self.ids):
            face.material_index=idx; face.use_smooth=smooth
        if uv:
            layer=mesh.uv_layers.new(name="竹梢方向")
            for loop in mesh.loops:
                x,y,z=mesh.vertices[loop.vertex_index].co
                layer.data[loop.index].uv=((x+.17*y+.21*sin(x*.37+y*.19))/4.1,(y-.018*x*x+.16*sin(x*.43))/3.1)
        return obj
    def strip(self,a,b,mat=0,reverse=False,closed=False):
        for i in range(len(a) if closed else len(a)-1):
            j=(i+1)%len(a)
            face=(a[i],a[j],b[j],b[i])
            self.face(face[::-1] if reverse else face,mat)
    def tube(self,points,radius,sides=6,mat=0):
        if len(points)<2: return
        pts=[Vector(p) for p in points]; last=None
        for i,p in enumerate(pts):
            direction=(pts[min(i+1,len(pts)-1)]-pts[max(0,i-1)]).normalized()
            ref=Vector((0,0,1)) if abs(direction.z)<.92 else Vector((0,1,0))
            u=direction.cross(ref).normalized(); v=direction.cross(u)
            ring=[self.point(p+radius*(u*cos(TAU*k/sides)+v*sin(TAU*k/sides))) for k in range(sides)]
            if last is None: self.face(ring[::-1],mat)
            else: self.strip(last,ring,mat)
            last=ring
        self.face(last,mat)

roof,structure,walls,ground,interior=groups.keys()
def shape(x,y):
    # A shallow asymmetrical street eave and a softer rounded front-right corner.
    return (abs((x+.055*y)/X_RADIUS)**6 + abs((y-.48*sin(.24*x))/Y_RADIUS)**6)

def roof_height(x,y):
    ey=abs(y/Y_RADIUS)**1.32
    ridge=exp(-((x+4.4+.25*y)/4.1)**2)
    wing=exp(-((x-14.0+.07*y)/3.1)**2)
    z=3.38 + ridge*(1.9+1.25*ey) + wing*(.48+1.18*ey) + .42*ey + .19*sin(y*.32+x*.07)
    dist=math.hypot(x-COURT_X,y-COURT_Y)
    collar=exp(-max(0,dist-COURT_RADIUS)/2.0)
    return z*(1-.62*collar)+(2.52+.25*sin(math.atan2(y-COURT_Y,x-COURT_X)-.3))*.62*collar

def polar(t,f):
    dx,dy=cos(t),sin(t)
    lo,hi=0,40
    for _ in range(22):
        r=(lo+hi)/2
        if shape(COURT_X+r*dx,COURT_Y+r*dy)<1:lo=r
        else:hi=r
    r=COURT_RADIUS+(lo-COURT_RADIUS)*f
    x,y=COURT_X+r*dx,COURT_Y+r*dy
    return x,y,roof_height(x,y)

def canopy():
    part=Mesh(); rings=[]
    radial, circum=12,128
    for fraction in np.linspace(0,1,radial+1):
        rings.append([part.point(polar(TAU*i/circum,fraction)) for i in range(circum)])
    for a,b in zip(rings,rings[1:]): part.strip(a,b,reverse=True,closed=True)
    base=[]
    for ring in rings:
        base.append([part.point((x,y,z-.19)) for x,y,z in (part.vertices[i] for i in ring)])
    for a,b in zip(base,base[1:]): part.strip(a,b,1,closed=True)
    part.strip(rings[0],base[0],1,reverse=True,closed=True)
    part.strip(rings[-1],base[-1],1,closed=True,reverse=False)
    # Set both rim face orientations outward; the shader also renders the cut ends.
    for p in range((len(rings)-1)*circum*2,len(part.faces)):
        part.faces[p]=part.faces[p][::-1]
    part.obj("起伏竹棚 · 偏心圆天井",roof,[roof_mat,soffit],True,True)
    fringe=Mesh()
    for f,count,sign in [(1,1550,1),(0,610,-1)]:
        for i in range(count):
            t=(i+rng.random()*.8)*TAU/count
            x,y,z=polar(t,f); dx,dy=cos(t)*sign,sin(t)*sign
            w=rng.uniform(.027,.065); long=rng.uniform(.09,.23)
            reach=rng.uniform(.015,.12)
            coords=[(x+dy*w-dx*.035,y-dx*w-dy*.035,z-.015),(x-dy*w-dx*.035,y+dx*w-dy*.035,z-.025),(x+dx*reach,y+dy*reach,z-.15-long)]
            vs=[fringe.point(v) for v in coords]
            fringe.face(vs,rng.randrange(2))
    fringe.obj("外檐与天井垂梢",roof,[reeds,reeds_light])

def valid(x,y):
    return shape(x,y)<.977 and math.hypot(x-COURT_X,y-COURT_Y)>COURT_RADIUS+.08

def simplify(points, tolerance=.035):
    if len(points)<3:
        return points
    a,b=Vector(points[0]),Vector(points[-1])
    chord=b-a
    errors=[(Vector(p)-a).cross(chord).length / max(chord.length,1e-8) for p in points[1:-1]]
    largest=max(errors)
    if largest<=tolerance:
        return [points[0],points[-1]]
    split=errors.index(largest)+1
    return simplify(points[:split+1],tolerance)[:-1]+simplify(points[split:],tolerance)

def framing():
    beams, core, posts = Mesh(),Mesh(),Mesh()
    # Cross-laid laths follow the roof on both sides of the open courtyard.
    for axis,step,length,half in [(0,.62,34.0,10),(1,.78,20.0,16)]:
        for fixed in np.arange(-half,half+.01,step):
            run=[]
            for moving in np.arange(-length/2,length/2+.32,.39):
                x,y=(moving,fixed) if axis==0 else (fixed,moving)
                if valid(x,y): run.append((x,y,roof_height(x,y)-(.22 if axis==0 else .28)))
                elif run:
                    beams.tube(simplify(run,.026),.040 if axis==0 else .058,5);run=[]
            beams.tube(simplify(run,.026),.040 if axis==0 else .058,5)
    for x in [-12,-5.7,1.6,9.6,14.1]:
        run=[]
        for y in np.arange(-9.7,10,.34):
            if valid(x,y): run.append((x,y,roof_height(x,y)-.37))
            elif run: core.tube(simplify(run,.023),.089,8);run=[]
        core.tube(simplify(run,.023),.089,8)
    loop=[polar(i*TAU/96,0) for i in range(97)]
    core.tube([(x,y,z-.23) for x,y,z in loop],.085,8)
    for x,y in [(-13,-7.35),(-5.9,-7.8),(2,-8.2),(10.2,-7.75),(14.15,-3.9),(-13,1.6),(-5.7,1.4),(9.6,1.6),(-12.3,7.7),(-5.8,7.9),(1.6,7.5),(10.2,7.3)]:
        posts.tube([(x,y,.08),(x,y,roof_height(x,y)-.28)],.092,10)
        posts.tube([(x,y,.09),(x,y,.20)],.145,10,1)
        for delta in (-.76,.76):
            posts.tube([(x,y,roof_height(x,y)-1.45),(x+delta,y,roof_height(x+delta,y)-.31)],.045,6)
    beams.obj("顶棚下交织竹檩",structure,[bamboo],True)
    core.obj("屋面主肋与天井圈梁",structure,[steel],True)
    posts.obj("绿钢柱与斜撑",structure,[steel,trim],True)

def ribbon(mesh,points,width,z0,z1,side=0,cap=0):
    rings=[]
    for i,(x,y) in enumerate(points):
        a=Vector(points[max(0,i-1)]); b=Vector(points[min(i+1,len(points)-1)])
        d=(b-a).normalized(); dx,dy=-d.y*width/2,d.x*width/2
        rings.append([mesh.point(v) for v in [(x+dx,y+dy,z0),(x-dx,y-dy,z0),(x-dx,y-dy,z1),(x+dx,y+dy,z1)]])
    mesh.face(rings[0],side)
    for a,b in zip(rings,rings[1:]):
        for j,matid in enumerate([side,side,cap,side]):
            k=(j+1)%4;mesh.face([a[j],b[j],b[k],a[k]],matid)
    mesh.face(rings[-1][::-1],side)

def arc(cx,cy,rx,ry,start,end,n=30):
    return [(cx+rx*cos(math.radians(t)),cy+ry*sin(math.radians(t))) for t in np.linspace(start,end,n)]

def curve(points):
    # Open Catmull-Rom path with repeated endpoints.
    pts=[Vector(p) for p in points]
    ext=[pts[0],*pts,pts[-1]];result=[]
    for i in range(len(pts)-1):
        a,b,c,d=ext[i:i+4]
        for t in np.linspace(0,1,9,endpoint=False):
            result.append(tuple(.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3)))
    return result+[tuple(pts[-1])]

def disc(mesh,outline,z0,z1,side,top):
    bottom=[mesh.point((x,y,z0)) for x,y in outline]; upper=[mesh.point((x,y,z1)) for x,y in outline]
    mesh.face(bottom[::-1],side);mesh.strip(bottom,upper,side,closed=True);mesh.face(upper,top)

def site():
    m=Mesh()
    outline=curve([(-15.7,-10.35),(-8,-10.95),(2,-10.95),(11,-10.7),(15.65,-9.15),(16.1,-4.0),(15.9,5.6),(13.6,9.3),(4.5,10.22),(-9.7,10.15),(-15.0,8.15),(-16.35,4.2),(-16.5,-4.8),(-15.7,-10.35)])[:-1]
    disc(m,outline,-.24,.055,1,0)
    disc(m,arc(COURT_X,COURT_Y,3.94,3.94,0,360,89)[:-1],.055,.066,1,2)
    disc(m,arc(COURT_X,COURT_Y,3.33,3.33,0,360,81)[:-1],.066,.081,2,3)
    m.obj("石质台地与天井草坪",ground,[paving,edge,gravel,grass])
    wall=Mesh()
    for path,h in [([(-15.0,-8.6),(-12,-10.15),(-4.4,-10.39),(1.9,-10.55),(5.1,-10.38)],1.12),
                   ([(8.9,-10.1),(13.1,-9.63),(15.05,-8.15),(15.53,-5.5),(15.1,-2.25)],.95),
                   ([(15,1.65),(15.5,5.15),(13.6,8.03),(10.3,8.9)],1.07),
                   ([(-15.6,-4.8),(-15.95,-1.8),(-15.25,2.5)],.88)]:
        line=curve(path);ribbon(wall,line,.30,.048,h);ribbon(wall,line,.355,h,h+.065,1,1)
    wall.obj("临街半高弧墙 · 留出入口",walls,[lime,coping])
    # Sloped apron allows a continuous transition to the small raised base.
    ramp=Mesh()
    pts=[(5.08,-10.35,.08),(8.96,-10.10,.08),(9.30,-12.0,-.20),(5.52,-12.28,-.20)]
    ids=[ramp.point(v) for v in pts];ramp.face(ids[::-1])
    ramp.obj("入口缓坡",walls,[paving])
    seats=Mesh()
    for start,end in [(33,118),(135,194),(225,269)]:
        line=arc(COURT_X,COURT_Y,4.61,4.61,start,end)
        ribbon(seats,line,.34,.07,.40,0,0);ribbon(seats,line,.57,.40,.49,1,1)
    for path in [[(-13,-9.2),(-8.1,-9.62),(-3.3,-9.68)],[(-14.0,3.2),(-13.8,5.75),(-12.7,6.65)]]:
        line=curve(path);ribbon(seats,line,.28,.08,.42);ribbon(seats,line,.55,.42,.5,1,1)
    seats.obj("沿墙长凳与天井弧座",interior,[coping,wood])
    service=Mesh()
    path=curve([(-13.1,6.6),(-12.3,4.7),(-10.5,3.62),(-8.9,3.4),(-8,4.4),(-8.15,6.7),(-7.4,7.5),(-4.8,7.6)])
    ribbon(service,path,.23,.055,2.33)
    ribbon(service,curve([(-4.8,7.6),(-2.0,7.65),(.75,7.7)]),.21,.055,2.33)
    ribbon(service,[(-12.5,5.45),(-13.2,6.7)],.28,.055,1.0,1,1)
    service.obj("后场白墙与服务空间",interior,[lime,wood])

canopy()
framing()
site()
scene=bpy.context.scene
scene.name="塔边市场 · 可编辑简模"
scene.unit_settings.system='METRIC'
scene['尺寸依据']="建筑体量按项目实景和现有游戏点位估算。屋面约 33 × 20 米，天井直径约 8.1 米。"
scene['sources']="久舍营造工作室《塔边市场》；融设计图书馆《塔边菜市场》；项目场景图 R09_02 / R09_06 / R09_07。"
scene['method']="屋面、支承、片墙、台地和座席分组，可分别调整。"
scene.view_settings.view_transform='AgX'
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        space=area.spaces.active; space.region_3d.view_distance=42
        space.region_3d.view_location=(0,0,2.1)
        space.region_3d.view_rotation=Vector((-0.66,.92,-.69)).to_track_quat('-Z','Y')
        space.shading.color_type='MATERIAL';space.shading.show_cavity=True
        space.overlay.show_overlays=False
bpy.context.preferences.filepaths.save_version=0
source=bpy.data.texts.get("生成简模.py")
if source is None:
    source=bpy.data.texts.load(__file__)
    source.name="生成简模.py"
source.use_fake_user=True
bpy.ops.wm.save_as_mainfile(filepath=str(out/"塔边市场.blend"))
bpy.ops.export_scene.gltf(filepath=str(out/"塔边市场.glb"),export_format='GLB',export_yup=True,export_extras=False,export_cameras=False,export_lights=False)

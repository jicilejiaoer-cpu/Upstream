"""在 Blender 后台生成青山地标，在 -- 之后传入交付目录，可再传单个地标 ID。"""
import bpy
import math
import sys
import random
import tempfile
import numpy as np
from pathlib import Path
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = Path(args[0]).resolve() if args else Path(bpy.path.abspath("//")).parent
SOURCE = Path(__file__).resolve().parent
TEX = SOURCE.parents[2] / "game/assets/textures/qingshan"
image_cache=tempfile.TemporaryDirectory(prefix="qingshan-landmarks-")
SITES = {
    "library":"融设计图书馆", "nature":"青山自然学校", "youth":"龙坞里青年社",
    "lake":"龙坞水库", "wetland":"田间小微湿地", "school":"青山学堂",
    "visitor":"青山访客中心", "hall":"新文化礼堂",
}
MATERIALS = {
    "lime":("e6dfcc","plaster",2.5), "white":("e9e8df","plaster",2.8),
    "earth":("dcc496","earth",3.4), "tile":("626261","roof",1.7),
    "slate":("666963",None,1), "brick":("c2a385","brick",1.9),
    "graybrick":("918b77","stoneBlock",2.4), "stone":("a19b8d","concrete",2.6),
    "pave":("b2ada1","paving",3.1), "wood":("936b49","timber",1.7),
    "bamboo":("c3a576","timber",1.8), "frame":("423e34",None,1),
    "metal":("6e7269",None,1), "glass":("54706c",None,1), "darkglass":("364743",None,1),
    "warmglass":("9b8b66",None,1), "soil":("786346","earth",3.0),
    "lawn":("819263",None,1), "moss":("9ca566",None,1), "leaf":("526d49",None,1),
    "sage":("89995e",None,1), "reed":("b3a66e",None,1), "rice":("8e9e56",None,1),
    "tip":("c3aa60",None,1), "water":("688f85",None,1), "ripple":("92b4a6",None,1),
    "ink":("2e514b",None,1), "amber":("dcbd65",None,1), "paper":("ede9d4",None,1),
    "clay":("aa7257","plaster",2.0), "roofmetal":("95958b","concrete",2.0),
}
def srgb(x):
    return x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4

def rgb(code):
    return tuple(srgb(int(code[i:i+2],16)/255) for i in (0,2,4))

def mat(key):
    m=bpy.data.materials.get(key)
    if m: return m
    code,texture,scale=MATERIALS[key]
    m=bpy.data.materials.new(key)
    col=(*rgb(code),1);m.diffuse_color=col;m.use_nodes=True
    bs=m.node_tree.nodes.get("Principled BSDF")
    bs.inputs['Base Color'].default_value=col
    bs.inputs['Roughness'].default_value=.85 if "glass" not in key and key!="water" else .28
    if key in ("metal","glass","darkglass","water"): bs.inputs['Metallic'].default_value=.16
    if texture:
        texpath=Path(image_cache.name)/(texture+".png")
        if not texpath.exists():
            tile=bpy.data.images.load(str(TEX/(texture+".webp")))
            scene=bpy.context.scene
            scene.render.image_settings.file_format='PNG'
            transform=scene.view_settings.view_transform
            scene.view_settings.view_transform='Standard'
            tile.save_render(str(texpath),scene=scene)
            scene.view_settings.view_transform=transform
            bpy.data.images.remove(tile)
        img=bpy.data.images.load(str(texpath),check_existing=True)
        if not img.packed_file:img.pack()
        node=m.node_tree.nodes.new("ShaderNodeTexImage");node.image=img
        mix=m.node_tree.nodes.new("ShaderNodeMixRGB");mix.blend_type='MULTIPLY';mix.inputs[0].default_value=1
        # The photographic tile carries its own hue. Only reduce its brightness gently.
        mix.inputs[2].default_value=(*([.92]*3),1) if key not in ('graybrick','roofmetal') else (.70,.70,.68,1)
        m.node_tree.links.new(node.outputs['Color'],mix.inputs[1]);m.node_tree.links.new(mix.outputs[0],bs.inputs['Base Color'])
    if key in ("glass","darkglass","lawn","moss","water"):
        dim=192
        y,x=np.mgrid[0:dim,0:dim]/dim
        rs=np.random.default_rng(120)
        if "glass" in key:
            ridge=.38+.12*np.sin(x*math.tau*2)+.052*np.sin(x*math.tau*7+.6)+.023*np.sin(x*math.tau*19)
            f=np.clip((y-ridge)/.085,0,1)
            light=(.68 if key=="glass" else .54)+.32*y+.30*f
            light+=.085*np.exp(-((x-.30-.27*y)/.084)**2)
        else:
            light=.99+.054*np.sin(math.tau*(x*2+.15*np.sin(y*math.tau)))*np.cos(y*math.tau*3)
            light+=rs.normal(0,.046,(dim,dim))
        vec=np.array([int(code[i:i+2],16)/255 for i in (0,2,4)])
        data=np.ones((dim,dim,4),np.float32)
        data[:,:,:3]=np.clip(light[:,:,None]*vec,0,1)
        img=bpy.data.images.new(key+" · 原创色纹",width=dim,height=dim)
        img.pixels.foreach_set(data.ravel());img.pack()
        tx=m.node_tree.nodes.new("ShaderNodeTexImage");tx.image=img
        m.node_tree.links.new(tx.outputs["Color"],bs.inputs["Base Color"])
    return m

class Part:
    """A named editable mesh with separate surfaces and metre-scaled planar UVs."""
    def __init__(self,name):
        self.name=name;self.v=[];self.f=[];self.ids=[];self.materials=[]
    def verts(self,pts):
        first=len(self.v);self.v.extend(tuple(p) for p in pts)
        return list(range(first,len(self.v)))
    def face(self,ids,k):
        if k not in self.materials:self.materials.append(k)
        self.f.append(ids);self.ids.append(self.materials.index(k))
    def poly(self,pts,k):self.face(self.verts(pts),k)
    def box(self,x,y,z,w,d,h,k):
        b=self.verts([(x+sx*w/2,y+sy*d/2,z+sz*h/2) for sz in (-1,1) for sx,sy in [(-1,-1),(1,-1),(1,1),(-1,1)]])
        for ids in [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]:self.face([b[i] for i in ids],k)
    def beam(self,a,b,r,k,n=6,r2=None):
        a,b=Vector(a),Vector(b);dir=(b-a).normalized()
        u=dir.cross(Vector((0,0,1)) if abs(dir.z)<.92 else Vector((0,1,0))).normalized()
        v=dir.cross(u); rings=[]
        for center,radius in [(a,r),(b,r if r2 is None else r2)]:
            rings.append(self.verts([center+radius*(u*math.cos(i*math.tau/n)+v*math.sin(i*math.tau/n)) for i in range(n)]))
        lo,hi=rings;self.face(lo[::-1],k);self.face(hi,k)
        for i in range(n):
            j=(i+1)%n;self.face([lo[i],lo[j],hi[j],hi[i]],k)
    def solid(self,outline,z0,z1,k,top=None):
        lo=self.verts([(x,y,z0) for x,y in outline]);hi=self.verts([(x,y,z1) for x,y in outline])
        self.face(lo[::-1],k);self.face(hi,top or k)
        for i in range(len(lo)):
            j=(i+1)%len(lo);self.face([lo[i],lo[j],hi[j],hi[i]],k)
    def finish(self):
        if not self.f:return
        mesh=bpy.data.meshes.new(self.name);mesh.from_pydata(self.v,[],self.f);mesh.update()
        ob=bpy.data.objects.new(self.name,mesh);bpy.context.scene.collection.objects.link(ob)
        for k in self.materials:mesh.materials.append(mat(k))
        uv=mesh.uv_layers.new(name="米制贴图")
        for p,idx in zip(mesh.polygons,self.ids):
            p.material_index=idx
            texscale=MATERIALS[self.materials[idx]][2]
            n=p.normal
            reflective="glass" in self.materials[idx]
            coords=[]
            for li in p.loop_indices:
                x,y,z=mesh.vertices[mesh.loops[li].vertex_index].co
                if abs(n.z)>.62:
                    u,v=x,y
                elif abs(n.x)>abs(n.y):u,v=y,z
                else:u,v=x,z
                coords.append((li,u,v))
            if reflective:
                us=[a[1] for a in coords];vs=[a[2] for a in coords]
                for li,u,v in coords:
                    uv.data[li].uv=((u-min(us))/max(.01,max(us)-min(us)),(v-min(vs))/max(.01,max(vs)-min(vs)))
            else:
                for li,u,v in coords:uv.data[li].uv=(u/texscale,v/texscale)
        return ob

def group(name):
    p=Part(name);parts.append(p);return p

def rect(x,y,w,d):
    return [(x-w/2,y-d/2),(x+w/2,y-d/2),(x+w/2,y+d/2),(x-w/2,y+d/2)]

def gable(p,x,y,w,d,base,eave,rise,wall="lime",roof="tile",over=.4):
    p.box(x,y,(eave+base)/2,w,d,eave-base,wall)
    p.poly([(x-w/2,y-d/2,eave),(x+w/2,y-d/2,eave),(x,y-d/2,eave+rise)],wall)
    p.poly([(x+w/2,y+d/2,eave),(x-w/2,y+d/2,eave),(x,y+d/2,eave+rise)],wall)
    # Closed roof skins give a dark, thick eave at walking height.
    for s in (-1,1):
        xedge=x+s*(w/2+over);ze=eave-over*rise/(w/2)
        vs=[(x,y-d/2-over,eave+rise),(xedge,y-d/2-over,ze),(xedge,y+d/2+over,ze),(x,y+d/2+over,eave+rise)]
        if s<0:vs.reverse()
        top=p.verts(vs);bt=p.verts([(a,b,c-.16) for a,b,c in vs])
        p.face(top,roof);p.face(bt[::-1],"wood")
        for i in range(4):
            j=(i+1)%4;p.face([bt[i],bt[j],top[j],top[i]],"slate")
    p.beam((x,y-d/2-over,eave+rise+.015),(x,y+d/2+over,eave+rise+.015),.10,"slate",8)

def window(p,x,y,z,w,h,side=(0,-1),cols=2,rows=1,glazing="glass",wood="frame",sill=True):
    # Normal points out of the facade; the frame casts a shadow over the inset glass.
    nx,ny=side;tx,ty=-ny,nx
    def slab(off,along,zz,ww,th,hh,key):
        xx=x+nx*off+tx*along;yy=y+ny*off+ty*along
        p.box(xx,yy,zz,ww if nx==0 else th,th if nx==0 else ww,hh,key)
    slab(.025,0,z,w+.16,.10,h+.16,"frame");slab(.087,0,z,w,.035,h,glazing)
    for i in range(cols+1):
        slab(.115,(i/cols-.5)*w,z,.065,.095,h+.10,wood)
    for i in range(rows+1):
        slab(.115,0,z+(i/rows-.5)*h,w+.1,.10,.065,wood)
    if sill:slab(.12,0,z-h/2-.09,w+.24,.28,.12,'stone')

def steps(p,x,y,w,count,run=.38,rise=.13):
    for i in range(count):
        h=(i+1)*rise;p.box(x,y+i*run,h/2,w,run+.012,h,'stone')
def course(p,x,y,w,d,top,k='stone'):
    p.box(x,y,top-.12,w,d,.24,k)

def cap(p,x,y,w,d,z,k="slate"):
    p.box(x,y,z,w+.45,d+.45,.16,k)

def tree(p,x,y,h,seed):
    rand=random.Random(seed)
    p.beam((x,y,0),(x+.15,y,h*.74),h*.025,"wood",7,h*.013)
    for j in range(7):
        ang=j*2.4;rc=h*(.17 if j<5 else .06)
        cx=x+rc*math.cos(ang);cy=y+rc*math.sin(ang);cz=h*(.69+rand.random()*.22)
        p.beam((x,y,h*.40),(cx,cy,cz),h*.012,'wood',5,h*.004)
        a=h*rand.uniform(.15,.24); rings=[]
        for dz,r in [(-.87,.29),(-.37,.94),(.20,1),(.77,.48)]:
            rings.append(p.verts([(cx+a*r*math.cos(i*math.tau/7+.18*j),cy+a*r*math.sin(i*math.tau/7+.18*j),cz+a*dz) for i in range(7)]))
        p.face(rings[0][::-1],'leaf');p.face(rings[-1],'sage')
        for k,(aa,bb) in enumerate(zip(rings,rings[1:])):
            for i in range(7):
                n=(i+1)%7;p.face([aa[i],aa[n],bb[n],bb[i]],'leaf' if k==0 or (i+j)%5 else 'sage')

def tufts(p,x,y,h,rand,grain=False):
    for i in range(5):
        a=rand.random()*math.tau;dx,dy=math.cos(a),math.sin(a);r=h*rand.uniform(.2,.55);ht=h*rand.uniform(.6,1.1);w=h*.060
        xx=x+rand.uniform(-.14,.14);yy=y+rand.uniform(-.14,.14)
        pts=[(xx-w*dy,yy+w*dx,.015),(xx+w*dy,yy-w*dx,.015),(xx+dx*r*.4+w*dy,yy+dy*r*.4-w*dx,ht*.65),(xx+dx*r*.4-w*dy,yy+dy*r*.4+w*dx,ht*.65),(xx+dx*r,yy+dy*r,ht)]
        vv=p.verts(pts);c='rice' if grain else ('sage' if i%2 else 'leaf')
        p.face([vv[0],vv[1],vv[2],vv[3]],c);p.face([vv[3],vv[2],vv[4]],'tip' if grain else c)

def long_gable(p,x,y,length,depth,base,eave,rise,wall='lime',roof='tile',over=.36):
    start=len(p.v);gable(p,0,0,depth,length,base,eave,rise,wall,roof,over)
    for i in range(start,len(p.v)):
        u,v,z=p.v[i];p.v[i]=(x+v,y-u,z)

def rail(p,a,b,base,height=1,kind='metal',space=.70):
    x1,y1=a;x2,y2=b
    count=max(1,math.ceil(math.dist(a,b)/space))
    for i in range(count+1):
        f=i/count;x=x1+(x2-x1)*f;y=y1+(y2-y1)*f
        p.beam((x,y,base),(x,y,base+height),.036,kind,6)
    for z in [base+.14,base+height]:
        p.beam((x1,y1,z),(x2,y2,z),.051,kind,7)

def library():
    # Use the project's modeled facade and timber structure; omit indoor display stock at village scale.
    bpy.ops.import_scene.gltf(filepath=str(SOURCE/'底模/Rong_Library_LOD1.glb'))
    keep=('Envelope','FloorStage','Structure','Roof')
    collections={}
    for ob in list(bpy.context.scene.objects):
        entry_displays=ob.name.startswith(('Rong_Display_Z0_','Rong_Display_Z1_','Rong_Furniture_Z0_'))
        if ob.type!='MESH' or not (entry_displays or any('_'+k+'_' in ob.name for k in keep)):
            bpy.data.objects.remove(ob,do_unlink=True); continue
        key=ob.name.split('_')[1]
        if key not in collections:
            c=bpy.data.collections.new({'Roof':'灰瓦与采光带','Envelope':'水刷石门头与侧墙','FloorStage':'地坪与舞台','Structure':'木排架','Display':'前厅材料展架','Furniture':'前厅读桌'}[key])
            bpy.context.scene.collection.children.link(c);collections[key]=c
        for c in list(ob.users_collection):c.objects.unlink(ob)
        collections[key].objects.link(ob);ob.location.z+=.36
    # The original fully transparent panes washed out under the game's daylight.
    # Use closed reflective panes for external windows; keep the centre doorway open.
    for ob in bpy.context.scene.objects:
        if ob.type=='MESH' and '_glass_' in ob.name:
            for i in range(len(ob.data.materials)):ob.data.materials[i]=mat('darkglass')
    foyer=group("门厅｜内侧背板与福字木门")
    foyer.box(.52,-19.49,1.72,.79,.14,2.76,'wood')
    foyer.poly([(.50,-19.58,1.66),(.76,-19.58,1.95),(.50,-19.58,2.23),(.24,-19.58,1.95)],'clay')
    for xx in [-2.9,2.9]:
        foyer.box(xx,-16.25,1.78,2.5,.20,2.62,'wood')
        for j in range(3):
            foyer.box(xx,-16.59,.70+j*.73,2.6,.67,.10,'wood')
    apron=group("入口｜石阶前庭与花盆")
    course(apron,0,-21.8,17.6,3.1,.10,'pave')
    for x in [-7.8,-4.8,4.8,7.8]:
        apron.beam((x,-22.4,.10),(x,-22.4,.57),.235,'stone',12,.29)
        apron.beam((x,-22.4,.55),(x,-22.4,.59),.24,"soil",12)
        for k in range(6):
            a=k*math.tau/6;apron.beam((x,-22.4,.58),(x+.14*math.cos(a),-22.4+.14*math.sin(a),.86),.023,'leaf',4,.012)

def nature():
    yard=group("草院｜草坪与两条石板路");course(yard,0,0,34.2,18.4,.12,'lawn')
    for i in range(14):
        y=-8.6+i*.95;x=-1.4+i*.13
        yard.box(x,y,.14,1.05,.69,.10,'pave')
        if i<10:yard.box(x+i*1.04,y+.3,.145,.82,.57,.11,'pave')
    shell=group("旧校舍｜双层黄墙与长瓦房")
    long_gable(shell,-3.9,5.0,23,6.9,.14,6.21,2.22,'earth')
    gable(shell,12.3,1.15,6.2,12.2,.14,3.17,1.24,'earth')
    openings=group("长排窗｜门廊与瓦雨檐")
    for x in [-12.65,-9.2,-5.75,-2.30,1.15,4.6]:
        window(openings,x,1.54,4.64,2.84,1.38,cols=3,wood='wood')
    for x in [-12,-6.2,-.65,4.5]:
        window(openings,x,1.54,1.55,1.65,2.64,cols=2,glazing='darkglass',wood='wood',sill=False)
    for y in [-3.2,.4,4.1]:
        window(openings,9.18,y,1.57,1.82,1.29,(-1,0),cols=3,wood='wood')
    window(openings,12.3,-4.96,1.32,1.45,2.24,cols=2,glazing='darkglass',wood='wood')
    for x in [-12.7,-7.7,-2.7,2.35,6.2]:openings.beam((x,.26,.14),(x,.26,3.02),.095,'wood',8)
    openings.poly([(-15.8,-.04,2.85),(7.9,-.04,2.85),(7.9,1.60,3.48),(-15.8,1.60,3.48)],'tile')
    openings.box(-3.95,-.04,2.8,23.7,.18,.15,'wood')
    garden=group("院中树与课程长桌")
    for x,y,h in [(-14.2,-5.35,4.1),(7.4,-5.1,3.1),(9.,7.9,3.3)]:tree(garden,x,y,h,round(h*12))
    garden.box(-7.8,-3.1,.95,3.1,.93,.14,'wood')
    for x in [-9.0,-6.6]:
        for y in [-3.43,-2.77]:garden.beam((x,y,.11),(x,y,.90),.07,'wood',6)

def youth():
    yard=group("梯院｜前庭与错层平台")
    course(yard,0,0,32,22,.12,'pave')
    for x,y,w,d,z in [(-8.6,-3.1,12.2,9.8,3.22),(-10.0,2.1,8.8,6.2,5.42),(1.7,-6.4,7.8,4.2,1.30)]:
        yard.box(x,y,z/2,w,d,z,'stone');cap(yard,x,y,w,d,z+.06,'pave')
        rail(yard,(x-w/2+.15,y-d/2+.12),(x+w/2-.15,y-d/2+.12),z+.15,.76)
    main=group("青年社｜原厂房改造的三层主楼")
    main.box(1.4,6.3,5.76,28.6,7.2,6.72,'white');cap(main,1.4,6.3,28.6,7.2,9.18)
    for x in [-12,-7.7,-3.4,.9,5.2,9.5,14.2]:
        main.box(x,3.42,1.28,.37,.50,2.50,'stone')
    main.box(1.4,8.45,1.42,28.4,2.62,2.8,'white')
    for x in [-10,-5.6,-1.2,3.2,7.6,12.0]:
        for z in [4.28,7.28]:window(main,x,2.69,z,2.22,1.52,cols=2,glazing='darkglass')
        window(main,x,7.10,1.42,3.55,2.52,cols=2,sill=False)
    for y in [4.5,7.7]:
        for z in [4.28,7.28]:window(main,15.7,y,z,1.7,1.5,(1,0))
    low=group("原厂房侧翼｜矮屋与开口")
    long_gable(low,-8.6,-2.45,7.9,4.1,3.30,5.05,.84,"stone","slate",.18)
    for x in [-10.45,-7.05]:window(low,x,-4.52,4.1,2.31,1.03,cols=3)
    for x in [-7.6,-4.35]:
        window(low,x,-8.02,1.54,2.55,1.25,cols=2,glazing="darkglass")
    stair=group("庭院｜台阶、廊架与花池")
    for i in range(15):
        x=-2.5+i*.31;stair.box(x,-4.75,(i+1)*.10,.32,1.46,(i+1)*.20,'pave')
    for x in [6.5,10.7,14.8]:
        stair.box(x,-1.42,1.57,.23,.25,3.10,'stone')
    stair.box(10.7,-.05,3.15,8.75,3.55,.22,'stone')
    for x,y in [(7.1,-5.8),(-11.2,-6.6)]:
        stair.box(x,y,.42,2.0,1.32,.60,'stone')
    tree(stair,7.1,-5.8,3.6,33)

def school():
    yard=group("旧厂院｜铺地与长廊");course(yard,0,0,57,32,.10,'pave')
    shell=group("坡屋顶校舍｜入口与教室")
    bays=[(-15,5,10,17,4.35,2.1),(-1.5,6.8,12.7,13.5,5.0,2.3),(13.5,4.7,11.4,18.4,5.7,2.60)]
    for x,y,w,d,h,rise in bays:
        gable(shell,x,y,w,d,.08,h,rise)
        window(shell,x,y-d/2,h*.42,w*.45,h*.62,cols=3,glazing='darkglass',sill=False)
        for j in range(4):
            window(shell,x+w/2,y-d*.35+j*d*.22,h*.57,1.70,1.84,(1,0),2)
    canopy=group("入口木伞｜三组放射木肋")
    for x,y,z,r,angle in [(-17.3,-10.0,5.45,3.85,.2),(-11.8,-7.1,5.04,3.54,.48),(-6.7,-10.4,5.75,3.90,-.1)]:
        canopy.beam((x,y,.09),(x,y,z+.09),.16,'wood',12,.12)
        for j in range(56):
            a=j*math.tau/56+angle;b=a+.27
            stem=(x+.22*math.cos(a),y+.22*math.sin(a),2.12+(j%3)*.08)
            mid=(x+1.15*math.cos(b),y+1.15*math.sin(b),z-1.06)
            end=(x+r*math.cos(b+.13),y+r*math.sin(b+.13),z+.16*math.cos(a*2))
            canopy.beam(stem,mid,.066,'wood',5,.075)
            canopy.beam(mid,end,.073,'bamboo',5,.094)
            next_a=b+.13+math.tau/56*.56
            canopy.poly([mid,end,(x+r*math.cos(next_a),y+r*math.sin(next_a),z+.15*math.cos((a+.11)*2))],'bamboo')
    gallery=group("院内｜通廊木格栅")
    for i in range(9):
        x=-15.5+i*4.1;gallery.beam((x,-4.2,.10),(x,-4.2,3.2),.105,'metal',8)
    gallery.box(.85,-3.1,3.19,34.0,2.64,.19,'wood')
    for i in range(80):gallery.box(-15.75+i*.42,-3.05,3.33,.14,2.74,.13,'bamboo')
    tree(yard,24.8,8.6,5.5,126)

def visitor():
    pad=group("路边前场｜石台与长椅");course(pad,0,-.5,29,19,.18,'pave')
    for x in [-9.0,9.0]:
        pad.box(x,-7.95,.46,5.6,.62,.56,'stone');pad.box(x,-7.95,.78,5.73,.66,.13,'wood')
    building=group("访客中心｜通透双层体量")
    building.box(0,1.4,3.66,22,10,7.0,'earth')
    for x in [-8.1,-4.05,0,4.05,8.1]:
        for z,h in [(1.79,2.88),(5.33,2.77)]:
            window(building,x,-3.62,z,3.98,h,cols=3,sill=False,glazing='darkglass')
    for x in [-11.03,11.03]:
        for y in [-1.3,2.0,4.6]:
            window(building,x,y,5.33,2.27,2.29,(-1 if x<0 else 1,0),cols=3)
    bamboo=group("双层竹屏｜竖向遮阳与深檐")
    for x in [-11.5,-8,-4,0,4,8,11.5]:
        bamboo.beam((x,-5.0,.19),(x,-5,7.67),.095,'bamboo',8)
    for i in range(112):
        x=-11.55+i*.208
        bamboo.box(x,-5.02,5.67,.084,.19,2.87,'bamboo')
        if abs(x)>6.1:bamboo.box(x,-4.75,1.78,.096,.17,3.12,'bamboo')
    for side in (-1,1):
        for i in range(47):
            bamboo.box(side*11.54,-4.88+i*.247,5.72,.18,.086,2.88,'bamboo')
    for z in [3.57,4.23,7.13]:bamboo.box(0,-5.02,z,23.45,.27,.13,'wood')
    for i in range(48):
        bamboo.box(-11.86+i*.51,.3,7.46,.13,13.5,.24,'bamboo')
    bamboo.box(0,.23,7.67,24.8,14.0,.19,'roofmetal')
    for side in (-1,1):bamboo.box(side*12.35,.23,7.66,.09,14,.25,'frame')
    steps(pad,0,-6.6,7,3,.39,.09)

def hall():
    base=group("村民礼堂｜错叠的白色体量")
    course(base,0,.5,32,21,.12,'pave')
    # Volumes enclose the raised galleries and leave visible voids beneath the upper halls.
    units=[(-10.3,2.6,7.7,9,3.8,8.8),(-3.6,4.8,6.3,8.4,6.6,11.45),(10.65,2,7.1,10.6,2.65,10.93),(.5,-4.4,10.1,5.4,2.85,6.12),(-9.2,-3.1,8.3,4.5,.2,2.80),(1.7,5.85,16.4,6.1,.2,5.0)]
    for x,y,w,d,b,t in units:
        base.box(x,y,(b+t)/2,w,d,t-b,'lime');cap(base,x,y,w,d,t+.07)
        for side in (-1,1):
            if b>2.5:base.box(x+side*(w/2-.55),y-d/2+.55,b/2,.38,.42,b,'stone')
    apertures=group("深窗洞｜错层立面")
    for x,y,z,w,h in [(-10,-1.91,6.27,3.6,2.27),(-3.6,.59,9.34,2.55,2.34),(10.8,-3.31,7.95,3.2,1.76),(10.8,-3.31,4.6,3.55,1.75),(-2.5,-7.11,4.59,1.35,.94),(3.6,-7.11,4.52,2.7,1.36),(-10.9,-5.36,1.42,2.75,1.19)]:
        window(apertures,x,y,z,w,h,cols=1,sill=False,glazing='darkglass')
    access=group("外楼梯｜横穿立面的公共走廊")
    for x0,x1,y,z0,z1 in [(-13.8,-5.8,-7.38,.17,3.18),(-4.6,3.2,-7.79,3.18,6.38),(3.2,9.8,-5.75,6.38,8.65)]:
        n=round((z1-z0)/.17)
        for i in range(n):
            f=i/n;xx=x0+(x1-x0)*f;zz=z0+(z1-z0)*f
            access.box(xx,y,zz,abs(x1-x0)/n+.03,1.6,.20,'stone')
        for sy in [-.80,.80]:
            a=(x0,y+sy,z0);b=(x1,y+sy,z1)
            for dz,k,r in [(0,'frame',.105),(.95,'wood',.075),(.30,'wood',.041)]:
                access.beam((a[0],a[1],a[2]+dz),(b[0],b[1],b[2]+dz),r,k,6)
            for j in range(21):
                f=j/20;x=x0+(x1-x0)*f;z=z0+(z1-z0)*f
                access.beam((x,y+sy,z),(x,y+sy,z+.95),.038,'bamboo',5)
    for x,y,z,w,d in [(-5.15,-7.6,3.18,1.9,2.12),(3.15,-6.77,6.38,1.7,3.75),(11,-5.05,8.65,3.8,3.65)]:
        access.box(x,y,z,w,d,.20,'stone')
    for x in [-2.4,5.8]:access.box(x,1.4,7.86,.25,.27,5.88,'wood')
    access.box(1.7,2,10.92,9.45,5.2,.22,'roofmetal')
    field=group("前庭菜畦｜垄沟与矮篱")
    rand=random.Random(276)
    for i in range(5):
        y=-8.1-i*.52;field.box(-1.0,y,.23,12.6,.44,.12,'soil')
        for j in range(15):tufts(field,-7+j*.83,y,.42,rand)

def lake():
    bank=group("坝岸｜石砌坡面和坝顶步道")
    # Local zero is the water level. A representative short reach keeps the rest of the game reservoir.
    section=[(-4.6,-.90),(-2.0,2.07),(1.4,2.07),(3.6,-.85)]
    for a,b in [(-32,-20),(-20,-8),(-8,4),(4,16),(16,28),(28,32)]:
        for j in range(3):
            y0,z0=section[j];y1,z1=section[j+1]
            bank.poly([(a,y0,z0),(b,y0,z0),(b,y1,z1),(a,y1,z1)],'pave' if j==1 else 'graybrick')
    for xx in [-32,32]:
        vs=[(xx,yy,zz) for yy,zz in section]
        bank.poly(vs if xx<0 else vs[::-1],"graybrick")
    for y in [-2,1.4]:bank.box(0,y,2.1,64,.28,.20,'stone')
    hut=group("水边小屋｜浅色外墙与窄桥")
    x,y=-16.4,7.75
    for a in [-2,2]:
        for b in [-1.6,1.6]:hut.box(x+a,y+b,.58,.44,.46,3.84,'stone')
    hut.box(x,y,2.22,5.65,4.64,.39,'stone')
    gable(hut,x,y,4.57,3.55,2.42,5.18,.64,'white','slate',.30)
    window(hut,x+1.02,y-1.79,3.81,1.2,1.04,cols=2)
    window(hut,x-.94,y-1.79,3.50,.96,2.05,cols=1,glazing='darkglass',sill=False)
    hut.box(x-.75,3.65,2.22,1.65,5.75,.29,'stone')
    rail(hut,(x-1.56,1.37),(x-1.56,5.95),2.36,.86,'white',1.18)
    rail(hut,(x+.06,1.37),(x+.06,5.95),2.36,.86,'white',1.18)
    rail(hut,(x-2.63,5.54),(x-1.52,5.54),2.42,.86,'white')
    rail(hut,(x+.08,5.54),(x+2.63,5.54),2.42,.86,'white')
    foot=group("坝头｜石阶与停步处")
    for i in range(6):
        h=(i+1)*.30;foot.box(25.4+(.36*i),-3.0,h/2,1.3,2.1,h,'graybrick')
    for i in range(9):
        x=11.4+i*1.8;foot.beam((x,1.26,2.16),(x,1.26,2.82),.061,'stone',8)

def wetland():
    rand=random.Random(564)
    site=group("田埂｜方田与进水沟")
    course(site,0,0,29,19,-.14,'lawn')
    site.box(-10.35,0,-.03,6.36,17.50,.20,'moss')
    site.box(-5.8,.0,.025,1.24,17.8,.20,'pave')
    site.box(-.73,-8.40,.01,24.1,.85,.18,'soil')
    pond=group("净水浅池｜泥岸与水生植物带")
    shapes=[(-.2,1.4,4.55,5.97,.3),(8.1,-.35,3.74,5.5,1.05)]
    for cx,cy,rx,ry,phase in shapes:
        def outline(frac):
            pts=[]
            for j in range(64):
                a=math.tau*j/64;r=1+.101*math.sin(3*a+phase)+.074*math.cos(2*a-.35)
                pts.append((cx+rx*frac*r*math.cos(a),cy+ry*frac*r*math.sin(a)))
            return pts
        rims=[pond.verts([(x,y,z) for x,y in outline(frac)]) for frac,z in [(1.12,-.135),(1.02,.16),(.91,.10),(.85,-.08)]]
        for a,b,k in zip(rims,rims[1:],["soil","moss","soil"]):
            for j in range(len(a)):
                h=(j+1)%len(a);pond.face([a[j],a[h],b[h],b[j]],k)
        pond.face(rims[-1],"water")
        for k in range(14):
            u=rand.uniform(-.62,.62);v=rand.uniform(-.64,.64)
            if u*u+v*v>.48:continue
            x=cx+u*rx;y=cy+v*ry
            pond.poly([(x-.36,y,-.074),(x+.26,y+.012,-.074),(x+.42,y+.045,-.074),(x-.20,y+.045,-.074)],'ripple')
    plants=group("菖蒲与稻行｜湿地观察样段")
    for i in range(9):
        for j in range(32):
            tufts(plants,-13.1+i*.63+rand.uniform(-.07,.07),-7.8+j*.49,.58,rand,True)
    for cx,cy,rx,ry,phase in shapes:
        for j in range(135):
            a=rand.uniform(.35,5.7);r=.92+rand.uniform(-.13,.12)
            factor=1+.101*math.sin(3*a+phase)+.074*math.cos(2*a-.35)
            start=len(plants.v);tufts(plants,cx+rx*r*factor*math.cos(a),cy+ry*r*factor*math.sin(a),rand.uniform(.51,1.23),rand)
            for idx in range(start,len(plants.v)):
                x,y,z=plants.v[idx];plants.v[idx]=(x,y,z+.09)
    sign=group("村内项目导览牌｜图形示意")
    sign.box(-4.25,-7.42,.91,.17,.15,1.82,'wood')
    def plaque(cx,cy,cz,rings,material):
        # Extrude the cloud-shaped headboards in the vertical plane.
        faces=[]
        for depth in [-.075,.075]:
            faces.append(sign.verts([(cx+dx,cy+depth,cz+dz) for dx,dz in rings]))
        sign.face(faces[0],material);sign.face(faces[1][::-1],material)
        for j in range(len(rings)):
            k=(j+1)%len(rings);sign.face([faces[0][j],faces[1][j],faces[1][k],faces[0][k]],material)
    plaque(-4.25,-7.42,1.43,[(-.62,-.48),(.56,-.48),(.74,-.22),(.60,.25),(.34,.53),(.20,.91),(-.22,.97),(-.45,.66),(-.34,.36),(-.70,-.11)],"moss")
    plaque(-4.22,-7.44,2.31,[(-.56,-.12),(.30,-.12),(.54,-.04),(.61,.12),(.54,.28),(.38,.34),(.22,.28),(.07,.43),(-.17,.44),(-.30,.35),(-.47,.36),(-.62,.23),(-.64,.03)],"ink")
    for j in range(3):sign.box(-4.27,-7.51,1.85-j*.13,.56-.06*j,.03,.025,"ink")
    for x,y,w,d in [(-5.65,1.7,2.85,.44),(4.42,.65,2.75,.48),(11.92,-2.1,2.82,.40)]:
        pond.box(x,y,-.068,w,d,.018,"water")


def factory_yard():
    yard=group("停用的泉水厂｜装卸院与矮附房")
    course(yard,0,0,32,22,.12,'pave')
    main=group("原厂主楼｜三层框架与局部顶层")
    main.box(1.4,6.3,4.64,28.6,7.2,9.04,'lime')
    cap(main,1.4,6.3,28.6,7.2,9.2,'stone')
    main.box(-8.1,6.5,10.28,8.4,5.2,2.06,'lime')
    cap(main,-8.1,6.5,8.4,5.2,11.32,'roofmetal')
    for x in [-10,-5.6,-1.2,3.2,7.6,12]:
        for z in [4.28,7.28]:
            window(main,x,2.68,z,1.8,1.36,cols=3,rows=2,glazing='darkglass',wood='metal')
    for x in [-4.3,5.4,12.1]:
        main.box(x,2.58,1.47,3.6,.16,2.70,'metal')
        for j in range(12):
            main.box(x,2.485,.31+j*.208,3.48,.04,.035,'frame')
    for y in [4.6,7.7]:
        for z in [1.6,4.28,7.28]:
            window(main,15.72,y,z,1.52,1.38,(1,0),3,2)
    long_gable(yard,-8.6,-2.4,10.0,7.5,.12,3.05,1.34,'graybrick','tile')
    for x in [-11.8,-8.6,-5.4]:
        window(yard,x,-6.18,1.65,1.52,1.22,cols=3,rows=2)
    yard.box(10.7,-1.8,1.10,8.5,3.7,2.07,'earth')
    cap(yard,10.7,-1.8,8.5,3.7,2.18,'roofmetal')
    yard.box(9.05,-3.69,1.08,1.70,.11,1.94,'wood')
    window(yard,12.2,-3.69,1.38,1.22,.72,cols=2)

def rice_drainage():
    rng=random.Random(29)
    fields=group("农田｜稻行与排水土沟")
    course(fields,0,0,29,19,-.24,'soil')
    for x,w in [(-8.3,10.6),(5.6,15.2)]:
        fields.box(x,0,-.08,w,17.5,.24,'moss')
        count=int(w/.75)
        for i in range(count):
            for j in range(26):
                tufts(fields,x-w/2+.43+i*.76+rng.uniform(-.05,.05),-8+j*.63,.54,rng,True)
    fields.box(-2.5,0,-.11,.98,17.5,.07,'water')
    for x in [-3.10,-1.90]:
        fields.box(x,0,.02,.22,17.68,.12,'soil')
    for y in [-8.73,8.73]:
        for x,w in [(-8.4,10.9),(5.75,15.4)]:
            fields.box(x,y,.075,w,.35,.14,'soil')

def unbuilt_lot():
    dirt=group("村口空地｜未建访客中心时的地块")
    course(dirt,0,0,28,17.2,.04,'soil')
    rng=random.Random(514)
    for i in range(120):
        x=rng.uniform(-13.6,13.6);y=rng.uniform(-8.1,8.1)
        if abs(x)>12.1 or abs(y)>7.24:
            tufts(dirt,x,y,rng.uniform(.15,.47),rng)
    # The aerial record resolves parked vehicles, not makes or paint colours.
    cars=group("临时停车｜车辆尺度参照")
    for x,y,k in [(-6.2,2.9,'white'),(-2.95,3.4,'slate')]:
        cars.box(x,y,.63,1.73,4.14,.60,k)
        cars.box(x,y+.10,1.04,1.55,2.31,.53,'darkglass')
        cars.box(x,y+.14,1.35,1.51,1.85,.11,k)
        for a in [-.82,.82]:
            for b in [-1.29,1.29]:
                cars.beam((x+a-.095,y+b,.34),(x+a+.095,y+b,.34),.31,'frame',12)
        for xx in [-.57,.57]:
            cars.box(x+xx,y-2.08,.64,.38,.048,.14,'paper')

def reservoir_period(restored):
    lake()
    water=group("龙坞水面｜两期共用同一水位示意")
    water.box(0,9.95,-.28,64,13.6,.54,'water')
    bank=group("水源林地｜同一片经营竹林")
    bank.solid([(-32,-15),(32,-15),(32,-3.45),(-32,-3.45)],-.53,-.17,'soil','moss' if restored else 'soil')
    rng=random.Random(938)
    for i in range(55):
        x=rng.uniform(-30.6,30.4);y=rng.uniform(-13.8,-4.5);h=rng.uniform(3.6,6.4)
        dx=rng.uniform(-.55,.55)
        bank.beam((x,y,-.17),(x+dx,y+.24,h),.065,'bamboo',7,.030)
        for j in range(6):
            z=h*(.45+.084*j);a=rng.random()*math.tau
            ex=x+dx*z/h+1.02*math.cos(a);ey=y+.24*z/h+1.02*math.sin(a)
            bank.beam((x+dx*z/h,y+.24*z/h,z),(ex,ey,z+.48),.028,'leaf',5,.01)
            for t in range(5):
                ang=a+(t-2)*.54;hx=math.cos(ang);hy=math.sin(ang)
                bank.poly([(ex-.32*hx,ey-.32*hy,z+.37),(ex-hy*.15,ey+hx*.15,z+.61),(ex+.64*hx,ey+.64*hy,z+.40)],'sage' if j%2 else 'leaf')
    if restored:
        lower=group("保护后的林下｜灌木与自然更新示意")
        for i in range(35):
            x=rng.uniform(-30.1,30.4);y=rng.uniform(-13.9,-4.9)
            tree(lower,x,y,rng.uniform(1.08,2.55),339+i)
        for i in range(370):
            tufts(lower,rng.uniform(-31.2,31.1),rng.uniform(-14.5,-3.85),rng.uniform(.31,.94),rng)

BUILDERS={"library":library,"nature":nature,"youth":youth,"lake":lambda: reservoir_period(True),"wetland":wetland,"school":school,"visitor":visitor,"hall":hall}
before = "--before" in args[1:]
if before:
    BUILDERS = {"youth":factory_yard, "wetland":rice_drainage, "visitor":unbuilt_lot, "lake":lambda: reservoir_period(False)}
for ident in ([arg for arg in args[1:] if arg!="--before"] or BUILDERS.keys()):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    parts=[]
    BUILDERS[ident]()
    for p in parts:p.finish()
    scene=bpy.context.scene
    period="发展前" if before else "发展后"
    scene.name=SITES[ident]+" · "+period
    filename="发展前" if before else SITES[ident]
    scene.unit_settings.system='METRIC'
    scene['尺寸口径']='依据照片、项目资料和游戏占地估算，以米为单位。'
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            sp=area.spaces.active;sp.shading.color_type='MATERIAL';sp.overlay.show_overlays=False
            sp.region_3d.view_distance=68 if ident in ('school','lake') else 45
            sp.region_3d.view_location=(0,0,2.5)
            sp.region_3d.view_rotation=Vector((-.48,1,-.54)).to_track_quat('-Z','Y')
    out=OUT/'模型'/SITES[ident];out.mkdir(parents=True,exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(out/(filename+'.blend')),compress=True)
    bpy.ops.export_scene.gltf(filepath=str(out/(filename+'.glb')),export_format='GLB',export_yup=True,export_image_format='AUTO',export_lights=False,export_cameras=False)
    print('LANDMARK',ident)

"""Blender 5 authoring file. Run after survey.gd and printwork.py (see README)."""
import argparse
import bpy
import json
import math
import random
import sys
from mathutils import Vector
from pathlib import Path

ROOT=Path(__file__).resolve().parents[3]
WORK=ROOT/"build/field_desk"
DEST=ROOT/"game/assets/field_desk"
sites=json.loads((ROOT/"game/data/old_sites.json").read_text())["sites"]
pins=json.loads((WORK/"pins.json").read_text())
rng=random.Random(4314)
parser=argparse.ArgumentParser()
parser.add_argument("--film",action="store_true")
args=parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene

def rgb(hexcol):
    values=[int(hexcol[i:i+2],16)/255 for i in (0,2,4)]
    return tuple(v/12.92 if v<.04045 else ((v+.055)/1.055)**2.4 for v in values)+(1,)

def material(name, col, texture=None, rough=.82, metal=0):
    m=bpy.data.materials.new(name);m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value=rgb(col);p.inputs["Roughness"].default_value=rough
    p.inputs["Metallic"].default_value=metal
    if texture:
        t=m.node_tree.nodes.new("ShaderNodeTexImage");t.image=bpy.data.images.load(str(WORK/texture),check_existing=True)
        m.node_tree.links.new(t.outputs["Color"],p.inputs["Base Color"])
    return m

def mesh(name,verts,faces,mat,uv=None,parent=None):
    me=bpy.data.meshes.new(name);me.from_pydata(verts,[],faces);me.update()
    if uv:
        layer=me.uv_layers.new()
        for poly in me.polygons:
            for k in poly.loop_indices:
                layer.data[k].uv=uv[me.loops[k].vertex_index]
    ob=bpy.data.objects.new(name,me);scene.collection.objects.link(ob)
    ob.parent=parent;me.materials.append(mat);return ob

def box(name, pos, size, mat, bevel=0,parent=None):
    x,y,z=(v/2 for v in size)
    pts=[(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),(-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)]
    faces=[(3,2,1,0),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)]
    uv=[(p[0]/size[0]+.5,p[1]/size[1]+.5) for p in pts]
    ob=mesh(name,pts,faces,mat,uv,parent);ob.location=pos
    if bevel:
        mod=ob.modifiers.new("Worn corners","BEVEL");mod.width=bevel;mod.segments=3
        mod=ob.modifiers.new("Face normals","WEIGHTED_NORMAL")
    return ob

def group(name, pos, rot=0,parent=None):
    ob=bpy.data.objects.new(name,None);scene.collection.objects.link(ob);ob.parent=parent
    ob.empty_display_type='PLAIN_AXES';ob.empty_display_size=.05;ob.location=pos
    ob.rotation_euler.z=math.radians(rot);return ob

def rod(name, a, b, radius, mat, parent=None, r2=None, verts=10):
    a,b=Vector(a),Vector(b);v=b-a
    bpy.ops.mesh.primitive_cone_add(vertices=verts,radius1=radius,radius2=radius if r2 is None else r2,depth=v.length)
    ob=bpy.context.object;ob.name=name;ob.parent=parent;ob.location=(a+b)/2
    ob.rotation_euler=v.to_track_quat('Z','Y').to_euler();ob.data.materials.append(mat);return ob

def line(name, points, width, mat, parent=None):
    data=bpy.data.curves.new(name,'CURVE');data.dimensions='3D';data.bevel_depth=width;data.bevel_resolution=1;data.resolution_u=3
    sp=data.splines.new('POLY');sp.points.add(len(points)-1)
    for p,v in zip(sp.points,points):p.co=(*v,1)
    ob=bpy.data.objects.new(name,data);scene.collection.objects.link(ob);ob.parent=parent;data.materials.append(mat);return ob

def paper(name,w,h,mat,origin,angle=0,parent=None,segments=(10,10),fold=False,uvscale=(1,1),uvoffset=(0,0)):
    nx,ny=segments;vs=[];uv=[];fs=[]
    for j in range(ny+1):
        v=j/ny
        for i in range(nx+1):
            u=i/nx
            x=(u-.5)*w;y=(v-.5)*h
            edge=min(u,1-u,v,1-v)
            warp=.0025*math.sin(u*17+v*8)+.006*math.exp(-edge*19)*math.sin(v*16+u*4)
            if fold:
                warp+=.028*math.exp(-((u-.333)/.029)**2)+.028*math.exp(-((u-.665)/.029)**2)+.019*math.exp(-((v-.48)/.020)**2)
                warp+=.038*math.exp(-edge*26)*(.5+.5*math.cos(u*20+v*17))
                if i in [0,nx]:x+=rng.uniform(-.005,.005)
                if j in [0,ny]:y+=rng.uniform(-.005,.005)
            vs.append((x,y,warp));uv.append((uvoffset[0]+u*uvscale[0],uvoffset[1]+v*uvscale[1]))
            if i and j:
                k=len(vs)-1;fs.append((k-nx-2,k-nx-1,k,k-1))
    ob=mesh(name,vs,fs,mat,uv,parent);ob.location=origin;ob.rotation_euler.z=math.radians(angle)
    return ob

wood=material("Hand-rubbed elm","715238","deskwood.jpg",.79)
dark=material("Dark timber joints","2d2720")
paper_edge=material("Oxidised rag paper","b9a981")
ivory=material("Unbleached paper","dbcba5")
leather=material("Book cloth edges","3a4b3f")
cloth=material("Threadbare bottle green linen","405147","cloth.jpg")
cart=material("Folded printed survey","d6c79d","map.jpg")
tickets=material("Cut place slips","d3c39c","tickets.jpg")
ink=material("Soft graphite","383c33")
brass=material("Tarnished brass","857246",rough=.59,metal=.68)
thread=material("Dark bookbinding thread","ac9e72")
red=material("Worn oxide print","834a39")
tea_stain=material("Tea stain on paper","af9b76")
contact=material("Sepia silver print","cab58d","contact.jpg")
# Real plank joints, fine scoring, end grain and a few partially inset nail heads.
table=group("Desk",(0,0,0))
box("UnderPlanks",(0,0,-.15),(24,17,.18),dark,parent=table)
for j in range(11):
    y=(j-5)*1.24
    board=box("ElmPlank"+str(j),(rng.uniform(-.12,.12),y,-.078),(21,1.235,.15),wood,.018,table)
    for loop in board.data.uv_layers.active.data:
        loop.uv.y=loop.uv.y*.30+(.071*j)% .70
        loop.uv.x=loop.uv.x*.90+(j%3)*.021
    for x in [-6.15,5.71]:
        rod("Iron nail",(x+.1*math.sin(j),y+.46,-.021),(x+.1*math.sin(j),y+.46,.001),.032,dark,table,verts=12)
# A stack of drawing sheets under the folded village chart.
maproot=group("Survey",(1.79,.09,.0),4.5)
mw,mh=8.33,6.13
for i in range(3):
    paper("Loose sheet "+str(i),mw*(.987+i*.003),mh,(paper_edge if i%2==0 else ivory),(.035*i,-.10+.034*i,.011+i*.008),-.9+i*.28,maproot)
sheet=paper("FoldingMap",mw,mh,cart,(0,0,.055),parent=maproot,segments=(78,52),fold=True)
for i,site in enumerate(sites):
    id=site["id"];u,v=pins[id]
    x=(u-.5)*mw;y=(.5-v)*mh
    width=(len(site["name"])*.155+.21)
    label=paper("Ticket_"+id,width,.239,tickets,(x,y-.112,.117),parent=maproot,segments=(6,2),uvscale=(1,1/7),uvoffset=(0,(6-i)/7))
    # A worn metal pin holds each removable caption. The sketch above it is also clickable.
    rod("Pin "+id,(x-width/2+.022,y-.116,.126),(x-width/2+.022,y-.116,.151),.021,brass,maproot,verts=10)
# Hand-bound cloth book with its own visible page block and frayed hinge.
book=group("Notebook",(-4.24,.0,.0),-4.1)
bw,bh=3.82,5.88
box("BackBoard",(0,0,.065),(bw,bh,.092),leather,.052,book)
box("TextBlock",(.014,-.007,.167),(bw-.115,bh-.105,.178),paper_edge,.035,book)
for i in range(14):
    box("Gathering "+str(i),(.029+rng.uniform(-.01,.01),rng.uniform(-.008,.008),.09+i*.011),(bw-.132,bh-.12,.008),ivory if i%4 else paper_edge,.003,book)
cover=group("FrontCover",(-bw/2,0,.277),0,book)
box("ClothBoard",(bw/2,0,0),(bw,bh,.088),leather,.052,cover)
paper("CoverPrint",bw-.04,bh-.04,cloth,(bw/2,0,.047),parent=cover,segments=(20,18))
line("Binding hinge",[(.22,-bh*.49,.051),(.21,0,.052),(.22,bh*.49,.051)],.012,leather,cover)
for i in range(46):
    y=-bh*.47+i*bh*.94/45
    line("Waxed stitch",[(.105,y,.052),(.110,y+.044,.058)],.005,thread,cover)
for i in range(27):
    x=rng.uniform(.09,.60);y=-bh*.494+rng.uniform(-.008,.025)
    line("Loose fibre",[(x,y,.033),(x+.018,y-.045,.019),(x+.041,y-.042,-.004)],.0036,thread,cover)
ribbon=paper("Cloth bookmark",.206,.81,red,(1.23,-bh*.50-.19,.035),-13,book)
# Photograph, retaining corners, adhesive strips, and the physical entry ticket.
photo=group("ContactPrint",(bw/2,-.32,.077),2,cover)
box("Photograph paper",(0,0,0),(2.62,1.79,.018),ivory,.009,photo)
paper("ContactImage",2.41,1.507,contact,(0,.071,.012),parent=photo,segments=(6,3))
for sign in [-1,1]:
    paper("Linen tape",.53,.16,paper_edge,(sign*1.12,.824,.021),sign*-28,photo,segments=(8,2))
print_entry=material("Rubbed red entry slip","814532","entry.jpg")
print_journal=material("Journal insert","405042","journal.jpg")
print_settings=material("Settings insert","405042","settings.jpg")
cta=box("EntryTicket",(bw/2,-1.66,.081),(2.92,.515,.046),print_entry,.027,cover)
box("JournalTab",(bw/2-.74,-2.34,.070),(1.39,.423,.028),print_journal,.015,cover)
box("SettingsTab",(bw/2+.76,-2.34,.070),(1.39,.423,.028),print_settings,.015,cover)
# Thread-wrapped pencil with worn lacquer, an exposed wood cone and graphite.
pencil=group("CarpentersPencil",(2.94,-3.73,.124),11)
rod("Ochre lacquer",(-1.73,0,0),(1.47,0,0),.086,material("Old ochre lacquer","926e3b"),pencil,verts=6)
rod("Cut cedar",(1.47,0,0),(1.82,0,0),.086,material("Sharpened cedar","b58c5c"),pencil,.019,6)
rod("Lead",(1.79,0,0),(1.91,0,0),.022,ink,pencil,.001,6)
for j in range(8):
    rod("Binding on split pencil",(-1.59+j*.027,0,0),(-1.57+j*.027,0,0),.089,thread,pencil,verts=12)
# Shallow chipped celadon teacup, the unglazed foot and an irregular tea meniscus.
cup=group("TeaCup",(5.37,3.72,.008),-11)
glaze=material("Craqueled celadon","869a83",rough=.34)
rim=material("Exposed ceramic body","b5a487",rough=.87)
liquid=material("Brewed tea","573c22",rough=.16)
profile=[(.34,.0),(.42,.036),(.41,.12),(.46,.17),(.62,.27),(.75,.48),(.81,.70),(.819,.768),(.793,.786),(.769,.756),(.751,.66),(.68,.44),(.49,.22),(.30,.18)]
vs=[];fs=[];nseg=120
for j,(radius,z) in enumerate(profile):
    for i in range(nseg):
        theta=math.tau*i/nseg
        wheel=.005*math.sin(theta*3+z*4)+.003*math.cos(theta*7)
        chip=.044*math.exp(-((theta-4.15)/.058)**2) if j in [6,7,8,9] else 0
        vs.append(((radius+wheel)*math.cos(theta),(radius+wheel)*math.sin(theta),z-chip))
        if j:
            k=(j-1)*nseg+i;kn=(j-1)*nseg+(i+1)%nseg
            fs.append((k,kn,kn+nseg,k+nseg))
cupbody=mesh("Wheel thrown cup",vs,fs,glaze,parent=cup);cupbody.data.materials.append(rim)
for face in cupbody.data.polygons:
    face.use_smooth=True
    row=face.index//nseg
    if row<2 or row in [6,7] and 77<=face.index%nseg<=82:face.material_index=1
rod("Tea",(.0,.0,.603),(.0,.0,.612),.731,liquid,cup,verts=96)
for j in range(6):
    ang=rng.uniform(0,math.tau);rad=rng.uniform(.60,.718)
    xy=(rad*math.cos(ang),rad*math.sin(ang))
    line("Tea leaf",[(xy[0]+i*.025,xy[1]+math.sin(i*.8)*.017,.615) for i in range(5)],.009,dark,cup)
for theta in [1.57,3.3,4.25,4.9]:
    path=[]
    for k in range(10):
        t=k/9; ang=theta+.03*math.sin(k*1.8);r=.775-.077*t
        path.append((math.cos(ang)*r,math.sin(ang)*r,.748-.28*t))
    line("Glaze crazing",path,.0022,tea_stain,cup)
# Pair of removable brass paper clips on the folded corner.
for i in range(2):
    clip=group("Bent wire"+str(i),(-mw/2+.53+i*.37,mh/2-.13,.116),-10+i*12,maproot)
    pts=[]
    for k in range(23):
        th=k*math.pi/22
        pts.append((-.078*math.cos(th),.26+.078*math.sin(th),.02))
    pts.extend([(.078,-.30,.02)])
    for k in range(23):
        th=k*math.pi/22
        pts.append((.078*math.cos(th),-.30-.078*math.sin(th),.02))
    pts.extend([(-.078,.16,.02),(-.018,.185,.036),(.021,.15,.043),(.021,-.18,.043)])
    line("Clip wire",pts,.012,brass,clip)
# Export the manipulable pieces before adding off-camera lights.
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=str(DEST/"writing_desk.glb"),export_format='GLB',use_selection=True,export_apply=True,export_image_format='AUTO',export_texcoords=True,export_extras=False)
def area(name,loc,energy,size,color,target):
    d=bpy.data.lights.new(name,'AREA');d.energy=energy;d.shape='DISK';d.size=size;d.color=color
    ob=bpy.data.objects.new(name,d);scene.collection.objects.link(ob);ob.location=loc
    ob.rotation_euler=(Vector(target)-ob.location).to_track_quat('-Z','Y').to_euler()
area("Cloudy window",(-4.4,4.4,8.8),1300,6.8,(1,.87,.69),(0,0,0))
area("Reflected daylight",(4,-2,7),430,7.5,(.72,.81,1),(0,0,0))
scene.world=bpy.data.worlds.new("Winter room");scene.world.color=(.28,.28,.28)
camera=bpy.data.cameras.new("Desk lens");camera.type='ORTHO';camera.clip_start=.01;camera.clip_end=65
cam=bpy.data.objects.new("Field camera",camera);scene.collection.objects.link(cam);scene.camera=cam
def pose(frame,loc,target,width):
    cam.location=loc;cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler()
    camera.ortho_scale=width
    cam.keyframe_insert(data_path='location',frame=frame);cam.keyframe_insert(data_path='rotation_euler',frame=frame)
    camera.keyframe_insert(data_path='ortho_scale',frame=frame)
pose(1,(-1.48,-5.58,8.4),(-2.0,-.55,0),7.6)
pose(52,(0,-3.2,14),(0,0,0),12.8)
scene.frame_start=1;scene.frame_end=52;scene.render.fps=24
scene.render.engine='CYCLES';scene.cycles.samples=12;scene.cycles.use_denoising=True
# Metal is faster on the target Mac. CPU rendering is also supported by the source.
try:
    cp=bpy.context.preferences.addons["cycles"].preferences
    cp.compute_device_type="METAL";cp.get_devices()
    for device in cp.devices: device.use=device.type=="METAL"
    if any(d.use for d in cp.devices):scene.cycles.device='GPU'
except (TypeError, RuntimeError):pass
scene.view_settings.view_transform="AgX";scene.view_settings.look='AgX - Medium High Contrast'
scene.render.resolution_x=1280;scene.render.resolution_y=800;scene.render.resolution_percentage=100
scene.render.image_settings.file_format='JPEG';scene.render.image_settings.quality=92
scene.render.film_transparent=False
scene.frame_set(52)
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(WORK/"writing_desk.blend"))
scene.render.filepath=str(WORK/"cover-beauty.jpg");bpy.ops.render.render(write_still=True)
if args.film:
    (WORK/"frames").mkdir(exist_ok=True)
    scene.render.resolution_percentage=90
    scene.cycles.samples=6
    scene.render.filepath=str(WORK/"frames/frame_");bpy.ops.render.render(animation=True)
    last_frame = bpy.data.images.load(str(WORK/"frames/frame_0052.jpg"))
    last_frame.filepath_raw = str(DEST/"last_frame.webp")
    last_frame.file_format = "WEBP"
    last_frame.save()

"""Blender background script. Render each pair from a single orthographic camera."""
import bpy, json, math, sys
from mathutils import Vector
from pathlib import Path

args = sys.argv[sys.argv.index('--')+1:]
root=Path(args[0]).resolve()
poses={
    '融设计图书馆':(.68,-1,.62), '青山自然学校':(-.28,-1,.65),
    '龙坞里青年社':(.51,-1,.62), '龙坞水库':(-.46,1,.71),
    '田间小微湿地':(-.51,-1,1.16),'青山学堂':(-.40,-1,.60),
    '青山访客中心':(.46,-1,.57),'新文化礼堂':(-.35,-1,.48),'塔边市场':(.52,-1,.75)}
def open_model(path):
    bpy.ops.wm.open_mainfile(filepath=str(path))
    return [o.matrix_world@Vector(p) for o in bpy.context.scene.objects if o.type=='MESH' for p in o.bound_box]
def aim(obj,point):
    obj.rotation_euler=(point-obj.location).to_track_quat('-Z','Y').to_euler()
for site in args[1:] or poses:
    directory=root/'模型'/site
    sources=[directory/'发展前.blend',directory/(site+'.blend')]
    pts=open_model(sources[0])+open_model(sources[1])
    direction=Vector(poses[site]).normalized()
    rot=(-direction).to_track_quat('-Z','Y')
    u,v=rot@Vector((1,0,0)),rot@Vector((0,1,0))
    mid=Vector(tuple((max(p[k] for p in pts)+min(p[k] for p in pts))/2 for k in range(3)))
    xs=[(p-mid).dot(u) for p in pts];ys=[(p-mid).dot(v) for p in pts]
    center=mid+u*((min(xs)+max(xs))*.5)+v*((min(ys)+max(ys))*.5)
    frame_width=max(max(xs)-min(xs),(max(ys)-min(ys))*1.6)*1.11
    floor_z=min(p.z for p in pts)-.035
    if site=='龙坞水库': floor_z=-.56
    for source,dest in zip(sources,['发展前全貌.jpg','模型全貌.jpg']):
        open_model(source)
        scene=bpy.context.scene
        # Source files may include their own studio setup; use one lighting rig for the pair.
        for ob in list(scene.objects):
            if ob.type in ('LIGHT','CAMERA'):bpy.data.objects.remove(ob,do_unlink=True)
        scene.world=bpy.data.worlds.new('两期共用天光')
        scene.world.use_nodes=True
        bg=scene.world.node_tree.nodes.get('Background')
        bg.inputs[0].default_value=(.81,.86,.93,1);bg.inputs[1].default_value=.73
        bpy.ops.mesh.primitive_plane_add(size=1200,location=(0,0,floor_z))
        floor=bpy.context.object
        mat=bpy.data.materials.new('素色模型台')
        mat.diffuse_color=(.66,.635,.55,1)
        floor.data.materials.append(mat)
        sun=bpy.data.lights.new('南侧日光','SUN');sun.energy=2.16;sun.angle=math.radians(14);sun.color=(1,.94,.86)
        light=bpy.data.objects.new('南侧日光',sun);scene.collection.objects.link(light)
        light.location=(-24,-24,38);aim(light,Vector((0,0,0)))
        camera=bpy.data.cameras.new('两期固定机位')
        eye=bpy.data.objects.new('两期固定机位',camera);scene.collection.objects.link(eye)
        eye.location=center+direction*100;eye.rotation_euler=rot.to_euler()
        camera.type='ORTHO';camera.ortho_scale=frame_width;camera.clip_end=1500;scene.camera=eye
        scene.render.engine='CYCLES';scene.cycles.samples=14;scene.cycles.use_denoising=True
        scene.render.resolution_x=1104;scene.render.resolution_y=690;scene.render.resolution_percentage=100
        scene.render.image_settings.file_format='JPEG';scene.render.image_settings.quality=93
        scene.render.film_transparent=False
        scene.render.filepath=str(directory/dest);bpy.ops.render.render(write_still=True)
    godot=lambda p:[round(p.x,4),round(p.z,4),round(-p.y,4)]
    (directory/'对照机位.json').write_text(json.dumps(dict(center=godot(center),direction=godot(direction),width=round(frame_width,4),floor=round(floor_z,4)),ensure_ascii=False))
    print('PAIR',site, flush=True)

import bpy,sys
from mathutils import Vector
from pathlib import Path
args = sys.argv[sys.argv.index('--') + 1:]
folder = Path(args[0]).resolve()
names = ('融设计图书馆','青山自然学校','青山学堂','新文化礼堂','塔边市场')
for name in (args[1:] or names):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    p=folder/'模型'/name/'发展前.glb'
    bpy.ops.import_scene.gltf(filepath=str(p))
    scene=bpy.context.scene
    scene.name=name+' · 发展前'
    scene.unit_settings.system='METRIC'
    scene['阶段']='该处改造之前，复原依据见地标设计索引。'
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            space=area.spaces.active;space.shading.color_type='MATERIAL';space.overlay.show_overlays=False
            space.region_3d.view_distance=52;space.region_3d.view_location=(0,0,2)
            space.region_3d.view_rotation=Vector((-.48,1,-.58)).to_track_quat('-Z','Y')
    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(p.with_suffix('.blend')),compress=True)

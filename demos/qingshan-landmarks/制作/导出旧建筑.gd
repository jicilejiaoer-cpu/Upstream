extends SceneTree
## Run against the old village project. Material replacements are local to this export.
const SITES := {"library":"融设计图书馆", "nature":"青山自然学校", "school":"青山学堂", "hall":"新文化礼堂", "market":"塔边市场"}

func _initialize() -> void:
    export_models.call_deferred()

func export_models() -> void:
    var folder := OS.get_cmdline_user_args()[0]
    var args := OS.get_cmdline_user_args()
    for id in SITES:
        if args.size()>1 and id!=args[1]: continue
        var original: PackedScene = load("res://assets/models/old_qingshan/"+id+".scn")
        var node := original.instantiate()
        root.add_child(node)
        for mesh_node: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
            for surface in mesh_node.mesh.get_surface_count():
                var mat := mesh_node.get_active_material(surface)
                if mat is ShaderMaterial:
                    var replacement := StandardMaterial3D.new()
                    replacement.resource_name = mat.resource_name
                    var color: Color = mat.get_shader_parameter("lime")
                    replacement.albedo_color = color.lerp(mat.get_shader_parameter("earth"),.15)
                    replacement.albedo_texture = mat.get_shader_parameter("grain")
                    replacement.roughness = .96
                    replacement.cull_mode = BaseMaterial3D.CULL_DISABLED
                    mesh_node.mesh.surface_set_material(surface,replacement)
        if id=="market": add_market_yard(node)
        var directory := folder.path_join("模型").path_join(SITES[id])
        DirAccess.make_dir_recursive_absolute(directory)
        var state := GLTFState.new()
        var doc := GLTFDocument.new()
        if doc.append_from_scene(node,state) != OK or doc.write_to_filesystem(state,directory.path_join("发展前.glb")) != OK:
            quit(1)
            return
        root.remove_child(node)
        node.free()
        print("已导出 ",id)
    quit()

## Archive confirms three prior uses. Their positions and the stall furniture are interpretive.
func add_box(parent: Node3D, title: String, where: Vector3, size: Vector3, tint: String) -> void:
    var box:=BoxMesh.new()
    box.size=size
    var surface:=StandardMaterial3D.new()
    surface.albedo_color=Color(tint)
    surface.roughness=.96
    box.material=surface
    var ob:=MeshInstance3D.new()
    ob.name=title
    ob.mesh=box
    ob.position=where
    parent.add_child(ob,true)
    ob.owner=parent

func add_market_yard(mark: Node3D) -> void:
    add_box(mark,"旧市场地坪",Vector3(0,-.16,0),Vector3(32,.30,19),"aa9980")
    add_box(mark,"场边服务用房",Vector3(-7.5,1.36,-6.1),Vector3(8.2,2.7,3.5),"b6aa97")
    add_box(mark,"瓦檐",Vector3(-7.5,2.77,-6.1),Vector3(8.6,.23,3.9),"726f62")
    for x: float in [-9.7,-7.2]:
        add_box(mark,"入口",Vector3(x,.99,-4.335),Vector3(.90,1.96,.09),"524d43")
    add_box(mark,"回收点矮围",Vector3(8.2,.73,-6.3),Vector3(6.2,1.44,.30),"b4ab97")
    for x: float in [6.,7.45,8.9]:
        add_box(mark,"收集箱",Vector3(x,.60,-5.6),Vector3(1.06,1.19,.87),"627364")
        add_box(mark,"箱盖",Vector3(x,1.24,-5.6),Vector3(1.13,.09,.91),"455446")
    for x: float in [-11.1,9.4]:
        add_box(mark,"花坛矮缘",Vector3(x,.22,6.2),Vector3(4.3,.44,1.45),"aaa38f")
        add_box(mark,"花坛土面",Vector3(x,.446,6.2),Vector3(3.98,.025,1.16),"88785e")
    add_box(mark,"场地照壁",Vector3(11.0,1.06,3.0),Vector3(.31,2.12,4.1),"b9ad95")

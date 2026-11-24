extends SceneTree

# Run with the Upstream game as the project. Only this preview instance is edited.
class PreviewControls extends Node:
    signal selected(event: InputEventKey)
    func _input(event: InputEvent) -> void:
        if event is InputEventKey and event.pressed and not event.echo:
            if event.keycode in [KEY_1, KEY_2, KEY_3, KEY_TAB, KEY_ESCAPE]:
                selected.emit(event)
                get_viewport().set_input_as_handled()

var world: Node3D
var rig: Node3D
var prototype: Node3D
var before_model: Node3D
var site_index := -1
var native_parts: Array[Node3D] = []
var furnishings: Array[Dictionary] = []
var show_prototype := true
var mode := 0
var hints: Label
var captures := ""
var names := ["市场鸟瞰", "步行机位", "场内近看"]

func _initialize() -> void:
    start.call_deferred()

func start() -> void:
    root.mode = Window.MODE_WINDOWED
    root.size = Vector2i(1280, 800)
    var folder: String = get_script().resource_path.get_base_dir().path_join("../模型/塔边市场").simplify_path()
    var document := GLTFDocument.new()
    var state := GLTFState.new()
    var err := document.append_from_file(folder.path_join("塔边市场.glb"), state)
    if err != OK:
        push_error("无法读取市场模型。错误码 %s" % err)
        quit(1)
        return
    prototype = document.generate_scene(state)
    var old_document := GLTFDocument.new()
    var old_state := GLTFState.new()
    var old_file := folder.path_join("发展前.glb")
    if old_document.append_from_file(old_file,old_state)!=OK:
        push_error("无法读取发展前的市场模型 "+old_file)
        quit(1)
        return
    before_model=old_document.generate_scene(old_state)
    err = change_scene_to_file("res://scenes/world/valley.tscn")
    if err != OK:
        quit(1)
        return
    await scene_changed
    world = current_scene
    rig = world.get_node("CameraRig")
    for i in rig.sites.size():
        if rig.sites[i].id == "market":
            site_index = i
            break
    if site_index == -1:
        push_error("找不到市场点位")
        quit(1)
        return
    var civic := world.get_node("Civic")
    for item in civic.get_children():
        var part := String(item.name)
        if (part.begins_with("Landmark_market_") or part.begins_with("Details_market_")) and part not in ["Landmark_market_paving","Landmark_market_stoneBlock"]:
            native_parts.append(item)
    world.add_child(prototype)
    var orbit: Array = rig.sites[site_index].orbit
    var platform: MeshInstance3D = civic.get_node("Landmark_market_paving")
    var bounds: AABB = platform.global_transform * platform.get_aabb()
    prototype.position = Vector3(orbit[0], bounds.end.y + .008, orbit[2])
    prototype.rotation.y = 0.19
    world.add_child(before_model)
    before_model.transform=prototype.transform
    before_model.position.y+=.035
    collect_furnishings()
    root.title = "塔边市场 · 发展前后"
    var args := OS.get_cmdline_user_args()
    if args.size() == 2 and args[0] == "--capture":
        captures = args[1]
    set_prototype(not captures.is_empty())
    set_view(0)
    if captures.is_empty():
        var ui := CanvasLayer.new()
        root.add_child(ui)
        hints = Label.new()
        ui.add_child(hints)
        var font := SystemFont.new()
        font.font_names = PackedStringArray(["PingFang SC", "Microsoft YaHei", "Noto Sans CJK SC"])
        hints.add_theme_font_override("font", font)
        hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
        hints.position = Vector2(20,15)
        hints.add_theme_constant_override("outline_size",5)
        hints.add_theme_font_size_override("font_size",17)
        var controls := PreviewControls.new()
        controls.selected.connect(keypress)
        root.add_child(controls)
        update_hint()
    else:
        capture_all()

func collect_furnishings() -> void:
    # The village batches loose fruit, bikes, and roof fixtures across multiple sites.
    # In each affected batch, keep all instances that lie outside the market footprint.
    var local_box := AABB(Vector3(-16.8,-.25,-10.8), Vector3(33.6,8.0,21.6))
    var site_box := prototype.global_transform * local_box
    var layers := [world.get_node("Landscape/Furnishings"), world.get_node("Landscape/Understory"), world.get_node("Landscape/Groves")]
    for layer: Node in layers:
        for batch: Node in layer.get_children():
            if not batch is MultiMeshInstance3D:
                continue
            var original: MultiMesh = batch.multimesh
            if not site_box.intersects(batch.global_transform * original.custom_aabb):
                continue
            var filtered: MultiMesh = null
            for i in original.instance_count:
                var pose := original.get_instance_transform(i)
                var here: Vector3 = prototype.to_local(batch.to_global(pose.origin))
                if not local_box.has_point(here):
                    continue
                if filtered == null:
                    filtered = original.duplicate()
                pose.origin.y -= 300.
                filtered.set_instance_transform(i,pose)
            if filtered != null:
                furnishings.append({"batch":batch,"original":original,"filtered":filtered})

func set_prototype(enabled: bool) -> void:
    show_prototype = enabled
    prototype.visible = enabled
    before_model.visible = not enabled
    for record in furnishings:
        record.batch.multimesh = record.filtered
    for part in native_parts:
        part.visible = false

func set_view(id: int) -> void:
    mode = id
    rig.release_external_drive()
    rig.walking = id == 1
    rig.orbit_enabled = id == 0
    rig.show_site(site_index)
    if id == 2:
        var eye := prototype.to_global(Vector3(6.1,1.72,6.42))
        var look := prototype.to_global(Vector3(1.2,2.43,-1.4))
        rig.set_external_camera_pose(eye,look,65.)
    update_hint()

func update_hint() -> void:
    if hints == null:
        return
    hints.text = "%s  ·  %s    |    1 鸟瞰   2 街边   3 场内   Tab 对比   Esc 退出" % [names[mode],"发展后 · 竹屋盖下的共享市场" if show_prototype else "发展前 · 旧菜市，摊棚布局为推定"]

func keypress(event: InputEventKey) -> void:
    match event.keycode:
        KEY_1: set_view(0)
        KEY_2: set_view(1)
        KEY_3: set_view(2)
        KEY_TAB:
            set_prototype(not show_prototype)
            update_hint()
        KEY_ESCAPE: quit()

func capture_all() -> void:
    for idx in 3:
        set_view(idx)
        for frame in 8:
            await process_frame
        await RenderingServer.frame_post_draw
        var picture := root.get_texture().get_image()
        if picture.save_png(captures.path_join(["市场鸟瞰","步行机位","棚下天井"][idx]+".png")) != OK:
            quit(1)
            return
        print("CAPTURE ",idx," | ",picture.get_size()," | ",rig.camera.global_position)
    quit()

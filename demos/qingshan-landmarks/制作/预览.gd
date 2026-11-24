extends SceneTree
## Both periods share the same local origin, light and orbit camera.
class Controls extends Node:
    signal pressed_key(code: Key)
    signal orbit(delta: Vector2)
    signal scale_by(factor: float)
    func _unhandled_input(e: InputEvent) -> void:
        if e is InputEventKey and e.pressed and not e.echo:
            pressed_key.emit(e.keycode)
        elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
            orbit.emit(e.relative)
        elif e is InputEventMouseButton and e.pressed:
            if e.button_index==MOUSE_BUTTON_WHEEL_UP: scale_by.emit(.90)
            if e.button_index==MOUSE_BUTTON_WHEEL_DOWN: scale_by.emit(1.11)

var folder: String
var sites: Array
var index := 0
var after := false
var world := Node3D.new()
var floor_mesh := MeshInstance3D.new()
var camera := Camera3D.new()
var model_pair: Array[Node3D] = []
var framing: Dictionary = {}
var target := Vector3.ZERO
var heading := 0.0
var elevation := 0.0
var zoom := 1.0
var title_label := Label.new()
var note := Label.new()
var phase_buttons: Array[Button] = []
var light_panel := Color("#f6f2e8")
var ink := Color("#263f36")
var font := SystemFont.new()

func _initialize() -> void:
    start.call_deferred()

func start() -> void:
    folder=String(get_script().resource_path).get_base_dir().get_base_dir()
    sites=JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("制作/地标时期.json")))
    root.title="青山村地标 · 发展前后"
    root.min_size=Vector2i(850,540)
    var args:=OS.get_cmdline_user_args()
    var option:=args.find("--site")
    if option>=0 and option+1<args.size():
        for i in sites.size():
            if sites[i].id==args[option+1]: index=i
    root.add_child(world)
    var env:=Environment.new()
    env.background_mode=Environment.BG_COLOR
    env.background_color=Color("#d8d6cb")
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color("#faf6ee")
    env.ambient_light_energy=.49
    env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
    var sky:=WorldEnvironment.new()
    sky.environment=env
    world.add_child(sky)
    var light:=DirectionalLight3D.new()
    world.add_child(light)
    light.position=Vector3(-24,38,24)
    light.look_at(Vector3.ZERO)
    light.light_energy=.50
    light.shadow_opacity=.67
    light.shadow_enabled=true
    light.directional_shadow_max_distance=220
    var floor_shape:=BoxMesh.new()
    floor_shape.size=Vector3(900,.12,900)
    var clay:=StandardMaterial3D.new()
    clay.albedo_color=Color("#77766e")
    clay.roughness=1.
    clay.metallic_specular=0.
    floor_shape.material=clay
    floor_mesh.mesh=floor_shape
    world.add_child(floor_mesh)
    camera.projection=Camera3D.PROJECTION_ORTHOGONAL
    camera.keep_aspect=Camera3D.KEEP_HEIGHT
    camera.far=1200
    world.add_child(camera)
    camera.current=true
    var controls:=Controls.new()
    root.add_child(controls)
    controls.pressed_key.connect(handle)
    controls.orbit.connect(rotate_view)
    controls.scale_by.connect(change_zoom)
    root.size_changed.connect(update_camera)
    build_toolbar()
    select_site(index)

func add_button(row: HBoxContainer,caption: String,callback: Callable) -> Button:
    var b:=Button.new()
    b.text=caption
    b.custom_minimum_size=Vector2(92,38)
    b.focus_mode=Control.FOCUS_NONE
    b.add_theme_font_override("font",font)
    b.add_theme_font_size_override("font_size",17)
    var normal:=StyleBoxFlat.new()
    normal.bg_color=Color("#e0e2d7")
    normal.set_corner_radius_all(4)
    var hovering:=normal.duplicate() as StyleBoxFlat
    hovering.bg_color=Color("#cad6c6")
    var active:=normal.duplicate() as StyleBoxFlat
    active.bg_color=Color("#385447")
    b.add_theme_stylebox_override("normal",normal)
    b.add_theme_stylebox_override("hover",hovering)
    b.add_theme_stylebox_override("pressed",active)
    b.add_theme_stylebox_override("hover_pressed",active)
    b.add_theme_color_override("font_color",ink)
    b.add_theme_color_override("font_hover_color",ink)
    b.add_theme_color_override("font_pressed_color",Color.WHITE)
    b.add_theme_color_override("font_hover_pressed_color",Color.WHITE)
    b.pressed.connect(callback)
    row.add_child(b)
    return b

func build_toolbar() -> void:
    font.font_names=PackedStringArray(["PingFang SC","Microsoft YaHei","Noto Sans CJK SC"])
    var layer:=CanvasLayer.new()
    root.add_child(layer)
    var band:=ColorRect.new()
    layer.add_child(band)
    band.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    band.offset_bottom=83
    band.color=light_panel
    var row:=HBoxContainer.new()
    band.add_child(row)
    row.position=Vector2(20,21)
    row.add_theme_constant_override("separation",9)
    add_button(row,"上一处",func(): select_site(index-1))
    add_button(row,"下一处",func(): select_site(index+1))
    for label in [title_label,note]:
        label.add_theme_font_override("font",font)
        label.add_theme_color_override("font_color",ink)
    title_label.add_theme_font_size_override("font_size",22)
    title_label.custom_minimum_size=Vector2(175,38)
    title_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    row.add_child(title_label)
    for j in 2:
        var b:=add_button(row,["发展前","发展后"][j],set_after.bind(j==1))
        b.toggle_mode=true
        phase_buttons.append(b)
    add_button(row,"复位",reset_camera)
    var footer:=ColorRect.new()
    layer.add_child(footer)
    footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    footer.offset_top=-68
    footer.color=light_panel
    footer.add_child(note)
    note.position=Vector2(20,5)
    note.add_theme_font_size_override("font_size",17)
    var help:=Label.new()
    footer.add_child(help)
    help.position=Vector2(20,36)
    help.text="← → 换地点     Tab 切换发展前后     拖动环绕     滚轮缩放     1 全貌     2 近看     Esc 退出"
    help.add_theme_font_override("font",font)
    help.add_theme_font_size_override("font_size",14)
    help.add_theme_color_override("font_color",Color("#52665a"))

func select_site(i: int) -> void:
    index=posmod(i,sites.size())
    for item in model_pair: item.free()
    model_pair.clear()
    var site: Dictionary=sites[index]
    var path:=folder.path_join("模型").path_join(site.name)
    for file in ["发展前.glb",String(site.name)+".glb"]:
        var doc:=GLTFDocument.new()
        var state:=GLTFState.new()
        if doc.append_from_file(path.path_join(file),state)!=OK:
            push_error("读取失败 "+path.path_join(file))
            quit(1)
            return
        var mesh:=doc.generate_scene(state) as Node3D
        world.add_child(mesh)
        model_pair.append(mesh)
    framing=JSON.parse_string(FileAccess.get_file_as_string(path.path_join("对照机位.json")))
    title_label.text=site.name
    floor_mesh.position.y=float(framing.floor)-.06
    reset_camera()
    set_after(after)

func vec(a: Array) -> Vector3:
    return Vector3(a[0],a[1],a[2])

func reset_camera() -> void:
    var dir:=vec(framing.direction)
    target=vec(framing.center)
    heading=atan2(dir.x,dir.z)
    elevation=asin(dir.y)
    zoom=1.
    update_camera()

func rotate_view(delta: Vector2) -> void:
    heading-=delta.x*.009
    elevation=clampf(elevation+delta.y*.007,.08,1.47)
    update_camera()

func change_zoom(factor: float) -> void:
    zoom=clampf(zoom*factor,.28,2.3)
    update_camera()

func update_camera() -> void:
    if framing.is_empty(): return
    var dir:=Vector3(sin(heading)*cos(elevation),sin(elevation),cos(heading)*cos(elevation))
    camera.position=target+dir*110.
    camera.look_at(target)
    var ratio:=float(root.size.x)/maxi(root.size.y,1)
    camera.size=float(framing.width)*maxf(1./ratio,.625)*zoom*1.12

func set_after(value: bool) -> void:
    after=value
    for i in model_pair.size():
        model_pair[i].visible=(i==int(after))
        phase_buttons[i].set_pressed_no_signal(i==int(after))
    var site: Dictionary=sites[index]
    var description: String=site.after if after else site.before
    note.text=("发展后　" if after else "发展前　")+description+"　｜　"+String(site.evidence)

func handle(code: Key) -> void:
    match code:
        KEY_LEFT: select_site(index-1)
        KEY_RIGHT: select_site(index+1)
        KEY_TAB,KEY_SPACE: set_after(not after)
        KEY_1: reset_camera()
        KEY_2:
            reset_camera()
            change_zoom(.68)
        KEY_ESCAPE: quit()

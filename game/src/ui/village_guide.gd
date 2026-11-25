extends Control

signal household_requested(id: StringName)
signal site_requested(index: int)
signal walk_requested
signal mood_requested
signal ground_requested(position: Vector2)
signal overhead_requested
signal modal_changed(open: bool)
signal hud_changed(hidden: bool)

@onready var visit: FieldInteractionHUD = %VisitHUD
@onready var body := $Modal/Panel/Content
@onready var map = $Modal/Panel/Content/MapBody/Map
@onready var list := $Modal/Panel/Content/MapBody/Scroll/Locations
@onready var photo := $Modal/Panel/Content/PhotoBody
@onready var map_body := $Modal/Panel/Content/MapBody
@onready var map_hint := $Modal/Panel/Content/MapHint
@onready var photo_image := $Modal/Panel/Content/PhotoBody/Image
var current_camera: Camera3D
var copy: Dictionary
var sites: Array
var references: Dictionary
var current := 0
var hud_hidden := false
var _photo := 0
var _last_button: Button


func _ready() -> void:
	resized.connect(_layout_tools)
	_layout_tools()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/qingshan_sites.json"))
	sites = data.sites
	references = data.references
	copy = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui.json")).guide
	visit.interaction_requested.connect(household_requested.emit)
	$Restore.text = copy.restore
	$Restore.pressed.connect(set_hud_hidden.bind(false))
	$Actions/Families.text = copy.families
	$Actions/Map.text = copy.map
	$Actions/Photo.text = copy.photo
	$Actions/Map.tooltip_text = copy.map_key
	$Actions/Walk.tooltip_text = copy.walk_key
	$Actions/Mood.tooltip_text = copy.mood_key
	$Actions/Photo.tooltip_text = copy.photo_key
	body.get_node("Header/Close").text = copy.close
	map_hint.text = copy.map_hint
	photo.get_node("Credit/Back").text = copy.previous
	photo.get_node("Credit/Next").text = copy.next
	for i in sites.size()+1:
		var is_family := i == sites.size()
		var pos: Array = [-459.,291.] if is_family else [sites[i].orbit[0],sites[i].orbit[2]]
		map.locations.append(Vector2(pos[0],pos[1]))
		var button := _location_button("%02d    %s" % [i+1,copy.families if is_family else sites[i].name])
		button.pressed.connect(_select.bind(i))
	_location_button(copy.overhead).pressed.connect(func() -> void:
		close_modal()
		overhead_requested.emit())
	map.site_chosen.connect(_select)
	map.ground_chosen.connect(func(p: Vector2) -> void: ground_requested.emit(p))
	$Actions/Families.pressed.connect(_select.bind(sites.size()))
	$Actions/Map.pressed.connect(open_map)
	$Actions/Walk.pressed.connect(func() -> void: walk_requested.emit())
	$Actions/Mood.pressed.connect(func() -> void: mood_requested.emit())
	$Actions/Photo.pressed.connect(open_photo)
	body.get_node("Header/Close").pressed.connect(close_modal)
	photo.get_node("Credit/Back").pressed.connect(_change_photo.bind(-1))
	photo.get_node("Credit/Next").pressed.connect(_change_photo.bind(1))
	$Modal.gui_input.connect(_on_backdrop_input)
	set_view(0,false)
	set_mood(0)


func _layout_tools() -> void:
	var lift := 66.0 if size.x < 1180.0 else 0.0
	$Actions.offset_top = -78.0 - lift
	$Actions.offset_bottom = -38.0 - lift


func bind_houses(actor: Fieldworker, houses: Node3D) -> void:
	var labels := {}
	for house in houses.get_children():
		labels[house.household_id] = copy.visit_house % GameStore.content.households[house.household_id].name
	visit.bind_scene(actor, houses, labels, copy.locality, sites[current].name if current < sites.size() else copy.families)

func _location_button(label: String) -> Button:
	var button := Button.new()
	button.text = label
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.theme_type_variation = &"PaperButton"
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	list.add_child(button)
	return button


func _select(i: int) -> void:
	close_modal()
	site_requested.emit(i)


func set_view(i: int, walking: bool) -> void:
	current = i
	var name_text: String = copy.families if i == sites.size() else sites[i].name
	visit.set_location(copy.locality, name_text)
	visit.targets_enabled = walking
	if walking:
		visit.set_help(copy.touch_walk if DisplayServer.is_touchscreen_available() else copy.walk_controls)
	elif i == sites.size():
		visit.set_help(copy.family_controls)
	else:
		visit.set_help(copy.touch_orbit if DisplayServer.is_touchscreen_available() else copy.orbit_controls)
	$Actions/Walk.text = copy.to_orbit if walking else copy.to_walk
	$Actions/Photo.disabled = i == sites.size()


func set_mood(index: int) -> void:
	$Actions/Mood.text = copy.moods[index]


func open_map() -> void:
	_last_button = $Actions/Map
	body.get_node("Header/Title").text = copy.map
	map_body.show()
	map_hint.text = copy.map_hint
	map_hint.show()
	photo.hide()
	map.current = current
	var eye := current_camera.global_position
	map.camera_xz = Vector2(eye.x,eye.z)
	map.queue_redraw()
	_open_modal()
	list.get_child(current).grab_focus.call_deferred()


func show_custom_view(walking: bool, overhead: bool = false) -> void:
	visit.set_location(copy.locality, copy.overhead if overhead else copy.custom_walk if walking else copy.custom_orbit)
	visit.targets_enabled = walking


func open_photo() -> void:
	if $Actions/Photo.disabled:
		return
	_last_button = $Actions/Photo
	map_body.hide()
	map_hint.hide()
	photo.show()
	_photo = 0
	_change_photo(0)
	_open_modal()


func _change_photo(step: int) -> void:
	var images: Array = sites[current].photos
	_photo = posmod(_photo+step,images.size())
	var id: String = images[_photo]
	var ref: Dictionary = references[id]
	body.get_node("Header/Title").text = ref.title
	photo_image.texture = load("res://assets/textures/qingshan/ref-" + id + ".webp")
	photo.get_node("Credit/Source").text = ref.by
	photo.get_node("Credit/Source").uri = ref.url
	photo.get_node("Credit/Count").text = "%d / %d" % [_photo+1, images.size()]


func _open_modal() -> void:
	visit.set_active(false)
	$Modal.show()
	modal_changed.emit(true)
	body.get_node("Header/Close").grab_focus.call_deferred()


func close_modal() -> void:
	if not $Modal.visible:
		return
	$Modal.hide()
	visit.set_active(not hud_hidden)
	photo_image.texture = null
	modal_changed.emit(false)
	if is_instance_valid(_last_button) and is_visible_in_tree():
		_last_button.grab_focus.call_deferred()


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		close_modal()
		accept_event()


func handle_shortcut(event: InputEvent) -> bool:
	if $Modal.visible:
		if event.is_action_pressed("ui_cancel"):
			close_modal()
			return true
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode in [KEY_M,KEY_E,KEY_P]:
				close_modal()
				return true
		return false
	if event is InputEventKey and event.pressed and not event.echo and not event.is_command_or_control_pressed():
		match event.keycode:
			KEY_H: set_hud_hidden(not hud_hidden)
			KEY_M: open_map()
			KEY_E, KEY_P: open_photo()
			KEY_T: mood_requested.emit()
			KEY_V: walk_requested.emit()
			_: return false
		return true
	return false

func set_hud_hidden(hide_hud: bool) -> void:
	hud_hidden = hide_hud
	visit.set_active(not hide_hud and not $Modal.visible)
	for item in [visit,$Actions,$Shade]:
		item.visible = not hide_hud
	$Restore.visible = hide_hud
	hud_changed.emit(hide_hud)

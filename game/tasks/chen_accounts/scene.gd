extends Node3D

const LocationTag = preload("res://components/field_visit/location_tag.tscn")
const DialogueOverlay = preload("res://components/field_dialogue/dialogue_overlay.tscn")
const TopRightActions = preload("res://components/field_visit/top_right_actions.tscn")
const SHADER_SKY := preload("res://src/world/qingshan/sky.gdshader")
const TEX_SKY := preload("res://assets/textures/qingshan/sky.webp")

const TASK := "chen_accounts"
const Props = preload("props.gd")
const FONT = preload("res://assets/fonts/village_print.otf")
const TABLE_Y := 0.96
const OPS := ["compensation", "work_note"]

var words: Dictionary
var camera: Camera3D
var cards: Dictionary = {}
var slots: Dictionary = {}
var rims: Dictionary = {}
var homes: Dictionary = {}
var actor: Dictionary
var abacus: Dictionary
var knife: Node3D
var seal: Label3D
var keepsake: Label3D
var dialogue: FieldDialogueOverlay
var top_actions: FieldTopRightActions
var counter: Label
var readings: Label
var audio: AudioStreamPlayer
var selected := ""
var focused_slot := "compensation"
var press_position := Vector2.ZERO
var pointer_down := false
var dragging := false
var active_touch := -1
var completed_on_arrival := false
var completion_plays := 0
var motion: Tween

var _current_line := ""
var _current_hint := ""
var _is_done := false
var _pose_initialized := false


func _ready() -> void:
	words = JSON.parse_string(FileAccess.get_file_as_string("res://tasks/chen_accounts/text.json"))
	var entry: Dictionary = TaskLink.entry(TASK)
	completed_on_arrival = entry.record.done
	_current_hint = String(words.instructions)
	_build_world()
	_build_ledger()
	_build_interface()
	_restore()
	get_viewport().size_changed.connect(_fit_camera)
	_fit_camera()


func _build_world() -> void:
	# Match Qingshan's shared overcast sky & warm daylight palette across all tasks.
	var environment := WorldEnvironment.new()
	var settings := Environment.new()
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SHADER_SKY
	sky_mat.set_shader_parameter("panorama", TEX_SKY)
	sky_mat.set_shader_parameter("mist", 0.24)
	sky.sky_material = sky_mat
	settings.background_mode = Environment.BG_SKY
	settings.sky = sky
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color(0.86, 0.88, 0.89)
	settings.ambient_light_sky_contribution = 0.25
	settings.ambient_light_energy = 0.62
	settings.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	settings.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.environment = settings
	add_child(environment)

	var sunlight := DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-54.0, -28.0, 0.0)
	sunlight.light_color = Color(1.0, 0.94, 0.84)
	sunlight.light_energy = 0.68
	sunlight.shadow_enabled = true
	sunlight.shadow_opacity = 0.72
	sunlight.shadow_bias = 0.05
	add_child(sunlight)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-24.0, 145.0, 0.0)
	fill.light_color = Color(0.80, 0.86, 0.88)
	fill.light_energy = 0.20
	fill.shadow_enabled = false
	add_child(fill)

	camera = Camera3D.new()
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position = Vector3(0, 8.6, 6.7)
	camera.look_at(Vector3(0, 0.95, -0.1))
	camera.current = true
	Props.market(self, FONT, words)
	Props.table(self)
	actor = Props.chen(self)
	abacus = Props.abacus(self)
	knife = Props.billhook(self)
	keepsake = Props.label(self, words.billhook, Vector3(-2.5, 1.0, 1.75), 25, FONT)
	audio = AudioStreamPlayer.new()
	audio.stream = preload("abacus.wav")
	add_child(audio)


func _fit_camera() -> void:
	var viewport := get_viewport().get_visible_rect().size
	camera.size = maxf(6.5, 9.9 * viewport.y / maxf(viewport.x, 1.0))


func _build_ledger() -> void:
	var paper := Props.material("e0d2aa", 0.25)
	var binding := Props.material("5b655d")
	Props.box(self, Vector3(0.75, 0.94, -0.35), Vector3(3.8, 0.09, 2.6), binding)
	for i in 5:
		Props.box(self, Vector3(0.75, 0.98 + i * 0.007, -0.35), Vector3(3.72, 0.008, 2.52), paper)
	Props.box(self, Vector3(0.75, 1.024, -0.35), Vector3(0.025, 0.004, 2.52), Props.material("b5a17f"))
	Props.label(self, words.ledger_title, Vector3(0.75, 1.04, -1.41), 35, FONT)
	Props.label(self, words.ledger_footer, Vector3(0.75, 1.04, 0.76), 22, FONT)
	for i in 2:
		var op: String = OPS[i]
		var x := -0.17 + i * 1.84
		slots[op] = Vector3(x, 1.055, -0.20)
		homes[op] = Vector3(x, 1.02, 1.55)
		Props.label(self, words.land if i == 0 else words.labor, Vector3(x, 1.04, -1.04), 32, FONT)
		var rim := Node3D.new()
		add_child(rim)
		rim.position = slots[op]
		var ink := Props.material("9c8a68")
		for side in [-1.0, 1.0]:
			Props.box(rim, Vector3(side * 0.80, -0.02, 0), Vector3(0.015, 0.008, 1.10), ink)
			Props.box(rim, Vector3(0, -0.02, side * 0.55), Vector3(1.60, 0.008, 0.015), ink)
		rims[op] = rim
		Props.label(self, words.land_hint if i == 0 else words.labor_hint, Vector3(x, 1.04, -0.2), 25, FONT, true, Color("968566"))
		var card := Node3D.new()
		card.name = op
		add_child(card)
		Props.box(card, Vector3.ZERO, Vector3(1.53, 0.018, 0.99), Props.material("ebddb5", 0.2))
		Props.box(card, Vector3(-0.68, 0.012, 0), Vector3(0.015, 0.004, 0.89), Props.material("9f6553"))
		Props.label(card, words[op + "_title"], Vector3(0, 0.025, -0.32), 40, FONT)
		Props.label(card, words[op + "_body"], Vector3(0, 0.025, 0.09), 29, FONT)
		var confirmed := Props.label(card, words.confirmed, Vector3(0.52, 0.03, 0.35), 20, FONT, true, Color("8e503c"))
		confirmed.name = "Confirmed"
		confirmed.visible = false
		cards[op] = card
	seal = Props.label(self, words.stamp, Vector3(0.75, 1.07, 0.57), 30, FONT, true, Color("9d4f39"))
	seal.visible = false


func _meter_strip_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.082, 0.165, 0.145, 0.88)
	style.border_color = Color(0.79, 0.69, 0.48, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style


func _meter_label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _build_interface() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var frame := Control.new()
	frame.name = "Overlay"
	layer.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Top-left shared LocationTag + dark-jade MeterStrip (unified with Tasks 02 & 03)
	var location = LocationTag.instantiate()
	frame.add_child(location)
	location.set_location(words.chapter, words.title)

	var strip := PanelContainer.new()
	strip.name = "MeterStrip"
	strip.position = Vector2(34.0, 106.0)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override("panel", _meter_strip_style())
	frame.add_child(strip)

	var meter_row := HBoxContainer.new()
	meter_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter_row.add_theme_constant_override("separation", 10)
	strip.add_child(meter_row)

	counter = _meter_label("", Color(0.97, 0.94, 0.85, 1.0))
	meter_row.add_child(counter)
	meter_row.add_child(_meter_label("/", Color(0.74, 0.70, 0.58, 0.65)))
	readings = _meter_label("", Color(0.89, 0.90, 0.82, 1.0))
	meter_row.add_child(readings)

	# Top-right shared A1 icon bar (map return icon; journal drawer not needed for desk task)
	top_actions = TopRightActions.instantiate() as FieldTopRightActions
	top_actions.name = "TopRightActions"
	top_actions.show_journal = false
	frame.add_child(top_actions)
	top_actions.map_requested.connect(_leave)

	# Bottom shared Chinese ink-wash FieldDialogueOverlay (non-blocking for desk drags & Enter keys)
	dialogue = DialogueOverlay.instantiate() as FieldDialogueOverlay
	dialogue.name = "DialogueOverlay"
	frame.add_child(dialogue)
	dialogue.choice_selected.connect(_on_dialogue_choice)


func _on_dialogue_choice(choice_id: String) -> void:
	if choice_id == "leave":
		_leave()


func _show_dialogue() -> void:
	if dialogue == null:
		return
	var speaker := "老陈 · 塔边市场"
	var clean_line := _current_line.trim_prefix("老陈：")
	var choices: Array = []
	if _is_done:
		choices = [{"id": "leave", "label": String(words.back), "accent": true}]
	dialogue.show_beat(speaker, clean_line, choices, {
		"hint": _current_hint,
		"show_continue": false,
		"instant": true,
		"capture_confirm_keys": false,
		"choices_bottom": 144.0,
	})


func _set_hint(text: String) -> void:
	_current_hint = text
	_show_dialogue()


func _restore() -> void:
	var entry: Dictionary = TaskLink.entry(TASK)
	var count := 0
	for op: String in OPS:
		var placed: bool = entry.record[op]
		cards[op].position = slots[op] if placed else homes[op]
		cards[op].rotation_degrees.y = 0.0 if placed else (-4.0 if op == "compensation" else 3.0)
		cards[op].get_node("Confirmed").visible = placed
		count += int(placed)
	_is_done = bool(entry.record.done)
	seal.visible = _is_done
	var rig: FieldNpcRig = actor.get("rig") as FieldNpcRig
	if _is_done:
		_current_line = String(words.revisit if completed_on_arrival else words.complete)
		if rig:
			rig.set_pose(&"seated_relieved", not _pose_initialized)
		knife.position = Vector3(-1.45, 1.0, 0.85)
		keepsake.text = words.keepsake
	else:
		_current_line = String(words.fresh if count == 0 else words["partial_compensation" if entry.record.compensation else "partial_work_note"])
		if rig:
			rig.set_pose(&"seated_attentive" if count > 0 else &"seated_worried", not _pose_initialized)
	_pose_initialized = true
	top_actions.set_map_back_text(String(words.back if _is_done else words.back_partial))
	counter.text = words.status % [count, words.filed if _is_done else words.pending]
	readings.text = words.readings % [entry.progress.clarity, words.unrecorded if entry.progress.warmth < 0 else str(entry.progress.warmth), entry.progress.tokens]
	_show_dialogue()
	_highlight()


func select_note(op: String) -> bool:
	if op not in TaskLink.entry(TASK).available:
		_set_hint(String(words.saved))
		return false
	selected = op
	_set_hint(String(words.selected) % String(words[op + "_title"]))
	cards[op].position.y = 1.13
	_highlight()
	return true


func place_note(slot: String) -> bool:
	if selected.is_empty():
		_set_hint(String(words.empty))
		return false
	if slot != selected:
		_set_hint(String(words.wrong))
		cards[selected].position = homes[selected] + Vector3(0, 0.10, 0)
		return false
	if not TaskLink.submit(selected):
		_set_hint(String(words.failed))
		return false
	selected = ""
	_current_hint = String(words.instructions)
	_restore()
	if TaskLink.entry(TASK).record.done:
		_celebrate()
	return true


func cancel_note() -> void:
	selected = ""
	pointer_down = false
	dragging = false
	_current_hint = String(words.instructions)
	_restore()


func _highlight() -> void:
	for op: String in OPS:
		rims[op].scale = Vector3.ONE * (1.035 if not selected.is_empty() and op == focused_slot else 1.0)


func _celebrate() -> void:
	completion_plays += 1
	audio.play()
	if EntryPreferences.reduced_motion:
		return
	knife.position = Vector3(-2.5, 1.0, -0.65)
	motion = create_tween().set_parallel(true)
	motion.tween_property(knife, "position", Vector3(-1.45, 1.0, 0.85), 0.9).set_trans(Tween.TRANS_SINE)
	for i in abacus.beads.size():
		var bead: MeshInstance3D = abacus.beads[i]
		motion.tween_property(bead, "position:z", bead.position.z + (0.025 if i % 2 else -0.025), 0.15).set_delay(float(i % 9) * 0.04)


func _point_on_table(pixel: Vector2) -> Variant:
	return Plane(Vector3.UP, TABLE_Y).intersects_ray(camera.project_ray_origin(pixel), camera.project_ray_normal(pixel))


func _hit(pixel: Vector2, positions: Dictionary) -> String:
	var point: Variant = _point_on_table(pixel)
	if point == null:
		return ""
	for op: String in OPS:
		var location: Vector3 = positions[op]
		if absf(point.x - location.x) < 0.84 and absf(point.z - location.z) < 0.59:
			return op
	return ""


func _press(pixel: Vector2) -> void:
	var slot := _hit(pixel, slots)
	if not selected.is_empty() and not slot.is_empty():
		place_note(slot)
		return
	var op := _hit(pixel, homes)
	if not op.is_empty():
		if not selected.is_empty():
			cancel_note()
		if select_note(op):
			pointer_down = true
			press_position = pixel
			dragging = false


func _move(pixel: Vector2) -> void:
	if not pointer_down or selected.is_empty():
		return
	if pixel.distance_to(press_position) > 8:
		dragging = true
	if dragging:
		var point: Variant = _point_on_table(pixel)
		if point != null:
			cards[selected].position = Vector3(clampf(point.x, -3.3, 3.3), 1.18, clampf(point.z, -1.8, 2.1))
		var slot := _hit(pixel, slots)
		if not slot.is_empty():
			focused_slot = slot
			_highlight()


func _release(pixel: Vector2) -> void:
	if pointer_down and dragging and not selected.is_empty():
		var slot := _hit(pixel, slots)
		if slot.is_empty():
			cancel_note()
			_set_hint(String(words.outside))
		else:
			place_note(slot)
	pointer_down = false
	dragging = false


func _input(event: InputEvent) -> void:
	# Capture an active drag even over the footer, so release never strands a card.
	if event is InputEventMouseMotion and pointer_down:
		_move(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and pointer_down:
		_release(event.position)
	elif event is InputEventScreenDrag and event.index == active_touch:
		_move(event.position)
	elif event is InputEventScreenTouch and not event.pressed and event.index == active_touch:
		_release(event.position)
		active_touch = -1


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_press(event.position)
	elif event is InputEventScreenTouch and event.pressed and active_touch == -1:
		active_touch = event.index
		_press(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1, KEY_2:
				cancel_note()
				select_note(OPS[0 if event.keycode == KEY_1 else 1])
			KEY_LEFT, KEY_RIGHT:
				focused_slot = OPS[0 if event.keycode == KEY_LEFT else 1]
				_highlight()
			KEY_ENTER, KEY_KP_ENTER:
				place_note(focused_slot)
			KEY_ESCAPE:
				if selected.is_empty():
					_leave()
				else:
					cancel_note()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(dialogue):
		active_touch = -1
		cancel_note()


func _leave() -> void:
	TaskLink.remember("market")
	TaskLink.leave()

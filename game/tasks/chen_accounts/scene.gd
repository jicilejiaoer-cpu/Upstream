extends Node3D

const LocationTag = preload("res://components/field_visit/location_tag.tscn")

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
var dialogue: Label
var hint: Label
var counter: Label
var readings: Label
var back: Button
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


func _ready() -> void:
	words = JSON.parse_string(FileAccess.get_file_as_string("res://tasks/chen_accounts/text.json"))
	var entry: Dictionary = TaskLink.entry(TASK)
	completed_on_arrival = entry.record.done
	_build_world()
	_build_ledger()
	_build_interface()
	_restore()
	get_viewport().size_changed.connect(_fit_camera)
	_fit_camera()


func _build_world() -> void:
	var environment := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("d4d1b9")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("f0eee3")
	settings.ambient_light_energy = 0.8
	settings.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.environment = settings
	add_child(environment)
	var sunlight := DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-55,-25,0)
	sunlight.light_color = Color("fff8ea")
	sunlight.light_energy = 0.65
	sunlight.shadow_enabled = true
	add_child(sunlight)
	camera = Camera3D.new()
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position = Vector3(0, 8.6, 6.7)
	camera.look_at(Vector3(0,0.95,-0.1))
	camera.current = true
	Props.market(self, FONT, words)
	Props.table(self)
	actor = Props.chen(self)
	abacus = Props.abacus(self)
	knife = Props.billhook(self)
	Props.label(self, words.name, Vector3(-2.25, 2.9, -1.5), 38, FONT, false)
	keepsake = Props.label(self, words.billhook, Vector3(-2.5, 1.0, 1.75), 25, FONT)
	audio = AudioStreamPlayer.new()
	audio.stream = preload("abacus.wav")
	add_child(audio)


func _fit_camera() -> void:
	var viewport := get_viewport().get_visible_rect().size
	camera.size = maxf(6.5, 9.9 * viewport.y / maxf(viewport.x, 1.0))


func _build_ledger() -> void:
	var paper := Props.material("e0d2aa",0.25)
	var binding := Props.material("5b655d")
	Props.box(self, Vector3(0.75,0.94,-0.35),Vector3(3.8,0.09,2.6),binding)
	for i in 5:
		Props.box(self, Vector3(0.75,0.98+i*0.007,-0.35),Vector3(3.72,0.008,2.52),paper)
	Props.box(self,Vector3(0.75,1.024,-0.35),Vector3(0.025,0.004,2.52),Props.material("b5a17f"))
	Props.label(self, words.ledger_title,Vector3(0.75,1.04,-1.41),35,FONT)
	Props.label(self, words.ledger_footer,Vector3(0.75,1.04,0.76),22,FONT)
	for i in 2:
		var op: String = OPS[i]
		var x := -0.17 + i * 1.84
		slots[op] = Vector3(x,1.055,-0.20)
		homes[op] = Vector3(x,1.02,1.55)
		Props.label(self, words.land if i == 0 else words.labor,Vector3(x,1.04,-1.04),32,FONT)
		var rim := Node3D.new()
		add_child(rim)
		rim.position = slots[op]
		var ink := Props.material("9c8a68")
		for side in [-1.0,1.0]:
			Props.box(rim,Vector3(side*0.80,-0.02,0),Vector3(0.015,0.008,1.10),ink)
			Props.box(rim,Vector3(0,-0.02,side*0.55),Vector3(1.60,0.008,0.015),ink)
		rims[op] = rim
		Props.label(self,words.land_hint if i == 0 else words.labor_hint,Vector3(x,1.04,-0.2),25,FONT,true,Color("968566"))
		var card := Node3D.new()
		card.name = op
		add_child(card)
		Props.box(card,Vector3.ZERO,Vector3(1.53,0.018,0.99),Props.material("ebddb5",0.2))
		Props.box(card,Vector3(-0.68,0.012,0),Vector3(0.015,0.004,0.89),Props.material("9f6553"))
		Props.label(card,words[op+"_title"],Vector3(0,0.025,-0.32),40,FONT)
		Props.label(card,words[op+"_body"],Vector3(0,0.025,0.09),29,FONT)
		var confirmed := Props.label(card,words.confirmed,Vector3(0.52,0.03,0.35),20,FONT,true,Color("8e503c"))
		confirmed.name = "Confirmed"
		confirmed.visible = false
		cards[op] = card
	seal = Props.label(self,words.stamp,Vector3(0.75,1.07,0.57),30,FONT,true,Color("9d4f39"))
	seal.visible = false


func _style(background: Color, border := Color("9d987e")) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style


func _ui_label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font",FONT)
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",Color("353e37"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _build_interface() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var frame := Control.new()
	layer.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var header := PanelContainer.new()
	frame.add_child(header)
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_bottom = 110
	header.add_theme_stylebox_override("panel",_style(Color(0.91,0.88,0.77,0.97)))
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var location = LocationTag.instantiate()
	frame.add_child(location)
	location.set_location(words.chapter, words.title)
	var right := VBoxContainer.new()
	frame.add_child(right)
	right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right.offset_left = -370
	right.offset_right = -28
	right.offset_top = 24
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counter = _ui_label("",20)
	counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(counter)
	readings = _ui_label("",16)
	readings.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(readings)
	var subtitle := _ui_label(words.subtitle, 15)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(subtitle)
	var lower := PanelContainer.new()
	frame.add_child(lower)
	lower.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	lower.offset_left = 24
	lower.offset_right = -24
	lower.offset_top = -150
	lower.offset_bottom = -18
	lower.add_theme_stylebox_override("panel",_style(Color(0.93,0.90,0.79,0.97)))
	var row := HBoxContainer.new()
	lower.add_child(row)
	row.add_theme_constant_override("separation",24)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lines)
	dialogue = _ui_label("",19)
	dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lines.add_child(dialogue)
	hint = _ui_label(words.instructions,14)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(hint)
	back = Button.new()
	back.text = words.back
	back.custom_minimum_size = Vector2(215,52)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.add_theme_font_override("font",FONT)
	back.add_theme_font_size_override("font_size",18)
	back.add_theme_color_override("font_color",Color("f0e3bf"))
	back.add_theme_stylebox_override("normal",_style(Color("3f5b50")))
	back.add_theme_stylebox_override("hover",_style(Color("526b5a")))
	back.add_theme_stylebox_override("focus",_style(Color("526b5a"),Color("d5b97c")))
	back.pressed.connect(_leave)
	row.add_child(back)


func _restore() -> void:
	var entry: Dictionary = TaskLink.entry(TASK)
	var count := 0
	for op: String in OPS:
		var placed: bool = entry.record[op]
		cards[op].position = slots[op] if placed else homes[op]
		cards[op].rotation_degrees.y = 0.0 if placed else (-4.0 if op == "compensation" else 3.0)
		cards[op].get_node("Confirmed").visible = placed
		count += int(placed)
	seal.visible = entry.record.done
	if entry.record.done:
		dialogue.text = words.revisit if completed_on_arrival else words.complete
		actor.head.rotation_degrees.x = 0
		for brow in actor.brows:
			brow.rotation_degrees.z = 0
		knife.position = Vector3(-1.45,1.0,0.85)
		keepsake.text = words.keepsake
	else:
		dialogue.text = words.fresh if count == 0 else words["partial_compensation" if entry.record.compensation else "partial_work_note"]
	back.text = words.back if entry.record.done else words.back_partial
	counter.text = words.status % [count,words.filed if entry.record.done else words.pending]
	readings.text = words.readings % [entry.progress.clarity,words.unrecorded if entry.progress.warmth < 0 else str(entry.progress.warmth),entry.progress.tokens]
	_highlight()


func select_note(op: String) -> bool:
	if op not in TaskLink.entry(TASK).available:
		hint.text = words.saved
		return false
	selected = op
	hint.text = words.selected % words[op+"_title"]
	cards[op].position.y = 1.13
	_highlight()
	return true


func place_note(slot: String) -> bool:
	if selected.is_empty():
		hint.text = words.empty
		return false
	if slot != selected:
		hint.text = words.wrong
		cards[selected].position = homes[selected] + Vector3(0,0.10,0)
		return false
	if not TaskLink.submit(selected):
		hint.text = words.failed
		return false
	selected = ""
	_restore()
	hint.text = words.instructions
	if TaskLink.entry(TASK).record.done:
		_celebrate()
	return true


func cancel_note() -> void:
	selected = ""
	pointer_down = false
	dragging = false
	_restore()
	hint.text = words.instructions


func _highlight() -> void:
	for op: String in OPS:
		rims[op].scale = Vector3.ONE * (1.035 if not selected.is_empty() and op == focused_slot else 1.0)


func _celebrate() -> void:
	completion_plays += 1
	audio.play()
	if EntryPreferences.reduced_motion:
		return
	knife.position = Vector3(-2.5,1.0,-0.65)
	motion = create_tween().set_parallel(true)
	motion.tween_property(knife,"position",Vector3(-1.45,1.0,0.85),0.9).set_trans(Tween.TRANS_SINE)
	for i in abacus.beads.size():
		var bead: MeshInstance3D = abacus.beads[i]
		motion.tween_property(bead,"position:z",bead.position.z + (0.025 if i % 2 else -0.025),0.15).set_delay(float(i % 9)*0.04)


func _point_on_table(pixel: Vector2) -> Variant:
	return Plane(Vector3.UP,TABLE_Y).intersects_ray(camera.project_ray_origin(pixel),camera.project_ray_normal(pixel))


func _hit(pixel: Vector2, positions: Dictionary) -> String:
	var point: Variant = _point_on_table(pixel)
	if point == null:
		return ""
	for op: String in OPS:
		var location: Vector3 = positions[op]
		if absf(point.x-location.x) < 0.84 and absf(point.z-location.z) < 0.59:
			return op
	return ""


func _press(pixel: Vector2) -> void:
	var slot := _hit(pixel,slots)
	if not selected.is_empty() and not slot.is_empty():
		place_note(slot)
		return
	var op := _hit(pixel,homes)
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
			cards[selected].position = Vector3(clampf(point.x,-3.3,3.3),1.18,clampf(point.z,-1.8,2.1))
		var slot := _hit(pixel,slots)
		if not slot.is_empty():
			focused_slot = slot
			_highlight()


func _release(pixel: Vector2) -> void:
	if pointer_down and dragging and not selected.is_empty():
		var slot := _hit(pixel,slots)
		if slot.is_empty():
			cancel_note()
			hint.text = words.outside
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
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(hint):
		active_touch = -1
		cancel_note()


func _leave() -> void:
	TaskLink.remember("market")
	TaskLink.leave()

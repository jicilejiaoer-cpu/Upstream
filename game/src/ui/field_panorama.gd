extends Control
## The survey has its own orthographic world, independent of the book and its camera.

signal chosen(id: String)

const SurveyLayout = preload("res://src/ui/field_survey_layout.gd")
const Rules = preload("res://src/sim/chapter_map.gd")
const LandmarkInk := preload("res://src/ui/field_atlas_landmark.gdshader")
const Atlas = preload("res://src/ui/field_illustration.gd")
const TaskPin = preload("res://src/ui/field_task_pin.gd")
const TASK_PREFIX := "task:"
const PAPER_HEIGHT := 6.13
const Navigation := preload("res://src/ui/field_map_navigation.gd")

@onready var first_visit_guide = $FirstVisitGuide
@onready var _guide_replay: Button = $FirstVisitReplay
@onready var _chart: Navigation = $ChartClip
@onready var _ink: Control = $ChartClip/MapInk
@onready var _illustration: Atlas = %FieldIllustration
@onready var _screen: SubViewportContainer = $ChartClip/Screen
@onready var _viewport: SubViewport = $ChartClip/Screen/Viewport
@onready var _camera: Camera3D = $ChartClip/Screen/Viewport/Stage/Camera
@onready var _survey: Node3D = $ChartClip/Screen/Viewport/Stage/Survey
var _sites: Dictionary = {}
var _tickets: Dictionary[String, MeshInstance3D] = {}
var _colliders: Dictionary[String, CollisionShape3D] = {}
var _hit_rects: Dictionary[String, Rect2] = {}
var _focus: Dictionary[String, Button] = {}
var _stamps: Dictionary[String, Label] = {}
var _task_pins: Dictionary[String, Control] = {}
var _task_points: Dictionary[String, Array] = {}
var _actions: Dictionary[String, Button] = {}
var _act_guide: Button
var _act_guide_data: Dictionary = {}
var _primary_entry: Dictionary = {}
var _act_cycle_index := 0
var _act_font: Font
var _copy: Dictionary
var _shown_tokens := -1
var _token_change := 0
var _hover := ""
var _previewing := false
var map_zoom: float:
	get: return _chart.zoom
var _blank := StyleBoxEmpty.new()
var _underline := StyleBoxFlat.new()


func _ready() -> void:
	_copy = JSON.parse_string(FileAccess.get_file_as_string("res://data/field_panorama.json"))
	_sites = _illustration.atlas.sites
	$Sheet.draw.connect(_draw_map_scale)
	$ZoomBar.setup(_copy.zoom)
	$ZoomBar.stepped.connect(_chart.zoom_by)
	$ZoomBar.reset_requested.connect(_chart.reset)
	_chart.view_changed.connect(_apply_view)
	_chart.tapped.connect(_tap_chart)
	_chart.pointed.connect(func(at: Vector2) -> void: _highlight(_pick(at)))
	$Footer.build(_copy)
	_actions = $Footer.actions
	for id: String in _actions:
		_actions[id].pressed.connect(_choose.bind(id, _actions[id]))
	_underline.bg_color = Color("286b5c1c")
	_underline.border_color = Color("9c3825")
	_underline.border_width_bottom = 2
	_build_act_guide()
	_guide_replay.text = _copy.guide.replay
	_guide_replay.pressed.connect(func() -> void: chosen.emit("first_visit_guide"))
	first_visit_guide.go.connect(_open_guided_pin)
	first_visit_guide.skipped.connect(dismiss_first_visit_guide)
	_underline.corner_radius_top_left = 3
	_underline.corner_radius_top_right = 3
	_build_survey()
	resized.connect(_layout)
	_viewport.size_changed.connect(_apply_view.call_deferred)
	visibility_changed.connect(_refresh_visibility)
	mouse_exited.connect(_highlight.bind(""))
	_layout()
	_refresh_visibility()


func _build_act_guide() -> void:
	_act_font = preload("res://components/field_visit/qingshan_serif.tres")

	_act_guide = Button.new()
	_act_guide.name = "ActGuideBar"
	_act_guide.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_act_guide.clip_text = true
	_act_guide.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_act_guide.add_theme_font_override("font", _act_font)
	_act_guide.add_theme_font_size_override("font_size", 13)
	_act_guide.add_theme_color_override("font_color", Color("2e271d"))
	_act_guide.add_theme_color_override("font_hover_color", Color("8f2e1f"))
	_act_guide.add_theme_color_override("font_pressed_color", Color("7a2518"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("f4ecd8ea")
	normal.border_color = Color("8c543bc8")
	normal.set_border_width_all(1)
	normal.border_width_left = 3
	normal.set_corner_radius_all(3)
	normal.content_margin_left = 13
	normal.content_margin_right = 13
	normal.content_margin_top = 4
	normal.content_margin_bottom = 4
	normal.shadow_color = Color(0.14, 0.11, 0.08, 0.16)
	normal.shadow_size = 6
	normal.shadow_offset = Vector2(0, 2)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("faf3e2f7")
	hover.border_color = Color("b63724")
	var focus_sb := hover.duplicate() as StyleBoxFlat
	_act_guide.add_theme_stylebox_override("normal", normal)
	_act_guide.add_theme_stylebox_override("hover", hover)
	_act_guide.add_theme_stylebox_override("pressed", hover)
	_act_guide.add_theme_stylebox_override("focus", focus_sb)
	_act_guide.pressed.connect(_on_act_guide_pressed)
	add_child(_act_guide)


func act_guide_button() -> Button:
	return _act_guide


func act_guide_data() -> Dictionary:
	return _act_guide_data.duplicate(true)


func primary_entry() -> Dictionary:
	return _primary_entry.duplicate(true)


func visible_task_pin_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for key: String in _task_pins:
		if _task_pins[key].visible:
			ids.append(key.trim_prefix(TASK_PREFIX))
	ids.sort()
	return ids


func focus_task_pin(task_id: String, zoom_target := 1.62, pulse := true) -> bool:
	var key := TASK_PREFIX + task_id
	if not _task_pins.has(key) or not _task_pins[key].visible or not _task_points.has(key):
		return false
	var plate := _illustration.plate_rect()
	if plate.size.x <= 0.0 or plate.size.y <= 0.0:
		return false
	var anchor := _hit_rects[key].get_center() if _hit_rects.has(key) else _illustration.world_point(_task_points[key])
	var norm := (anchor - plate.position) / plate.size
	var desired_zoom := maxf(map_zoom, zoom_target) if zoom_target > 0.0 else map_zoom
	_chart.animate_to(norm, desired_zoom, 0.68)
	if pulse and _task_pins[key].has_method("play_ink_drop"):
		_task_pins[key].call("play_ink_drop")
	return true


func celebrate_unlocked_pins(new_ids: Array[String]) -> void:
	if new_ids.is_empty() or _previewing:
		return
	var primary := ""
	for id: String in new_ids:
		var key := TASK_PREFIX + id
		if _task_pins.has(key) and _task_pins[key].visible:
			if primary.is_empty():
				primary = id
			if _task_pins[key].has_method("play_ink_drop"):
				_task_pins[key].call("play_ink_drop")
	if not primary.is_empty():
		focus_task_pin(primary, 1.52, false)


func has_fresh_campaign() -> bool:
	return TaskLink.snapshot() == Rules.initial_state()


func open_first_visit_guide() -> void:
	if _previewing or not is_visible_in_tree():
		return
	var target := String(_act_guide_data.get("next_pin_id", ""))
	var pin := TaskLink.map_pin(target) if not target.is_empty() else {}
	if pin.is_empty():
		return
	_guide_replay.hide()
	first_visit_guide.present(pin, _copy.guide)
	_layout_first_visit_guide()
	_link_focus()


func close_first_visit_guide() -> void:
	first_visit_guide.hide()
	_guide_replay.visible = _act_guide.visible and not _previewing and not String(_act_guide_data.get("next_pin_id", "")).is_empty()
	_link_focus()


func dismiss_first_visit_guide() -> void:
	EntryPreferences.set_first_visit_guide_dismissed(true)
	close_first_visit_guide()
	_guide_replay.grab_focus()


func _open_guided_pin(task_id: String) -> void:
	if not first_visit_guide.visible:
		return
	close_first_visit_guide()
	focus_task_pin(task_id)
	chosen.emit(TASK_PREFIX + task_id)


func _on_act_guide_pressed() -> void:
	if _previewing or _act_guide_data.is_empty():
		return
	if first_visit_guide.visible:
		close_first_visit_guide()
	var pending: Array = _act_guide_data.get("pending_pins", [])
	var target_id := ""
	if not pending.is_empty():
		_act_cycle_index = posmod(_act_cycle_index, pending.size())
		target_id = String(pending[_act_cycle_index].get("id", ""))
		_act_cycle_index = posmod(_act_cycle_index + 1, pending.size())
	else:
		target_id = String(_act_guide_data.get("next_pin_id", ""))
	if not target_id.is_empty():
		focus_task_pin(target_id, 1.68, true)
		_update_act_guide_text()


func _refresh_act_guide(snapshot: Dictionary, developer_preview: bool) -> void:
	if _act_guide == null:
		return
	_act_guide_data = TaskLink.act_guide(snapshot)
	var visible_bar := not developer_preview and not _previewing and int(_act_guide_data.get("total_tasks", 0)) > 0
	_act_guide.visible = visible_bar
	if not visible_bar or (first_visit_guide.visible and first_visit_guide.task_id != _act_guide_data.next_pin_id):
		first_visit_guide.hide()
	_guide_replay.visible = visible_bar and not first_visit_guide.visible and not String(_act_guide_data.next_pin_id).is_empty()
	if not visible_bar:
		return
	var pending: Array = _act_guide_data.get("pending_pins", [])
	if _act_cycle_index >= pending.size():
		_act_cycle_index = 0
	_update_act_guide_text()
	_layout_act_guide()


func _update_act_guide_text() -> void:
	if _act_guide == null or _act_guide_data.is_empty():
		return
	var narrow_view := _illustration.narrow() if _illustration != null else false
	var base_label := String(_act_guide_data.get("label", ""))
	var pending: Array = _act_guide_data.get("pending_pins", [])
	var tip := "点击平滑摇镜定位下一个待办任务图钉"
	var display := "◈  " + base_label
	if not pending.is_empty():
		var idx := posmod(_act_cycle_index, pending.size())
		var next_title := String(pending[idx].get("title", ""))
		if narrow_view:
			display = "◈  %s · %s (%d/%d) ›" % [
				String(_act_guide_data.get("act_name", "")),
				String(_act_guide_data.get("year", "")),
				int(_act_guide_data.get("done_in_act", 0)),
				int(_act_guide_data.get("total_in_act", 0)),
			]
		elif not next_title.is_empty():
			display += "   ·   " + next_title + " ›"
		if pending.size() > 1:
			tip = "当前有 %d 处并行走访，连续点击依次摇镜聚焦" % pending.size()
	else:
		display += "   ›"
		tip = "十三段走访已齐备，点击定位终幕新文化礼堂"
	_act_guide.text = display
	_act_guide.tooltip_text = tip
	_act_guide.accessibility_name = base_label
	_act_guide.accessibility_description = tip


func _layout_act_guide() -> void:
	if _act_guide == null or not _act_guide.visible or _chart.size.x <= 0.0:
		return
	var font_px := 12 if _illustration.narrow() else 13
	_act_guide.add_theme_font_size_override("font_size", font_px)
	var text_w := _act_font.get_string_size(_act_guide.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x if _act_font != null else 320.0
	var needed_w := ceilf(text_w) + 34.0
	var zoom_left: float = $ZoomBar.position.x - 10.0
	var min_left := _chart.position.x + 12.0
	var max_w := maxf(200.0, minf(_chart.size.x - 24.0, (zoom_left - min_left) if zoom_left > min_left + 200.0 else _chart.size.x - 24.0))
	var w := minf(needed_w, max_w)
	var h := float(font_px) + 16.0
	var centered_x := _chart.position.x + (_chart.size.x - w) * 0.5
	if centered_x + w > zoom_left and zoom_left - w >= min_left:
		centered_x = zoom_left - w
	_act_guide.size = Vector2(w, h)
	_act_guide.position = Vector2(maxf(min_left, centered_x), _chart.position.y + 9.0).round()
	_layout_first_visit_guide()


func _layout_first_visit_guide() -> void:
	var left: float = _chart.position.x + 12.0
	var top: float = _chart.position.y + 7.0
	var replay_size := _guide_replay.get_combined_minimum_size().max(Vector2(104, 48))
	if left + replay_size.x + 10.0 > _act_guide.position.x:
		top = _act_guide.get_rect().end.y + 6.0
	_guide_replay.position = Vector2(left, top).round()
	_guide_replay.size = replay_size
	first_visit_guide.position = Vector2(left, _act_guide.get_rect().end.y + 8.0).round()
	first_visit_guide.custom_minimum_size.x = minf(clampf(_chart.size.x * 0.35, 290.0, 388.0), _chart.size.x - 24.0)
	first_visit_guide.reset_size()


func _build_survey() -> void:
	# Every ink print is a real horizontal 3D plane with its own picking area.
	# Both generations of a landmark share the same geographic pin and route.
	for id: String in _sites:
		var print := MeshInstance3D.new()
		print.name = id
		print.mesh = PlaneMesh.new()
		var ink := ShaderMaterial.new()
		ink.shader = LandmarkInk
		var site: Dictionary = _sites[id]
		var native_box := Vector2(site.width, 39)
		for phase: String in ["old", "new"]:
			var texture := load("res://assets/field_atlas/landmarks/%s_%s.webp" % [id, phase]) as Texture2D
			var scale_to_box := minf(native_box.x / texture.get_width(), native_box.y / texture.get_height())
			ink.set_shader_parameter(phase + "_print", texture)
			ink.set_shader_parameter(phase + "_extent", texture.get_size() * scale_to_box / native_box)
		print.material_override = ink
		print.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_survey.add_child(print)
		_tickets[id] = print
		var area := Area3D.new()
		area.name = "InkAndCaption"
		area.set_meta(&"site", id)
		var collision := CollisionShape3D.new()
		collision.shape = BoxShape3D.new()
		area.add_child(collision)
		_survey.add_child(area)
		_colliders[id] = collision
		_add_controls(id)


func _add_controls(id: String) -> void:
	var sign := Button.new()
	sign.name = "Focus" + id.to_pascal_case()
	sign.accessibility_name = _illustration.site_label(id)
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for state in ["normal", "hover", "pressed"]:
		sign.add_theme_stylebox_override(state, _blank)
	sign.add_theme_stylebox_override("focus", _underline)
	%Signs.add_child(sign)
	sign.pressed.connect(_choose.bind(id, sign))
	sign.focus_entered.connect(_reveal_focused.bind(id))
	_focus[id] = sign


func show_map() -> void:
	_chart.reset()
	show()
	_refresh_visibility()
	focus_item("enter")


func focus_item(id: String) -> void:
	var target: Button = _actions.get(id)
	if not target and _focus.has(id):
		target = _focus[id]
	if target and target.is_visible_in_tree():
		target.grab_focus()


func reset_for_volume(state: Dictionary) -> void:
	_chart.reset()
	clear_field_echo()
	_shown_tokens = -1
	for pin: Control in _task_pins.values():
		pin.clear_ink_drop()
	set_growth_snapshot(state)


func set_growth_snapshot(state: Dictionary, developer_preview: bool = false) -> void:
	var source := TaskLink.display_snapshot() if state.is_empty() else state
	var snapshot := Rules.restore(source)
	_token_change = int(snapshot.tokens) - _shown_tokens if _shown_tokens >= 0 else 0
	_shown_tokens = snapshot.tokens
	var built_levels := 0
	var possible_levels := 0
	if not developer_preview:
		for id: String in Rules.Growth.LEVELS:
			built_levels += int(snapshot.nodes[id])
			possible_levels += Rules.Growth.LEVELS[id].size()
	var invested: int = snapshot.tokens + built_levels * Rules.Growth.COST
	var completed := float(built_levels) / possible_levels if possible_levels > 0 else 0.0
	_illustration.restored_sites.clear()
	if not developer_preview and not _previewing:
		var manifests := TaskLink.tasks()
		for task_id: String in manifests:
			var site: String = manifests[task_id].get("restored_site", "")
			if _sites.has(site) and snapshot.tasks.get(task_id, {}).get("done", false):
				_illustration.restored_sites[site] = 1.0
	_illustration.set_readings(snapshot.tokens, snapshot.warmth, snapshot.clarity, invested, completed)
	$Footer.present(snapshot, developer_preview)
	$Sheet/StageCaption.text = _illustration.stage_text
	for id: String in _tickets:
		var ink := _tickets[id].material_override as ShaderMaterial
		ink.set_shader_parameter("restoration", _illustration.site_restoration(id))
		var known := _illustration.site_label(id)
		var visited := OldVisit.is_visited(id)
		_focus[id].accessibility_name = known + ("　" + str(_copy.visited) if visited else "")
		_focus[id].tooltip_text = ("回访 · " + known) if visited else known
	_sync_task_pins(snapshot, developer_preview)
	_refresh_act_guide(snapshot, developer_preview)
	if not developer_preview and not _previewing:
		_primary_entry = TaskLink.primary_entry(snapshot)
		$Footer.set_entry_action(_primary_entry)
	if _screen.size.y > 0.0:
		_place_signs()


func _sync_task_pins(snapshot: Dictionary, developer_preview: bool) -> void:
	var pins := TaskLink.map_pins(snapshot)
	var active_keys := {}
	for pin: Dictionary in pins:
		var key := TASK_PREFIX + String(pin.id)
		active_keys[key] = true
		_task_points[key] = pin.point
		if not _task_pins.has(key):
			var ctrl := TaskPin.new()
			ctrl.name = "TaskPin" + String(pin.id).to_pascal_case()
			%Signs.add_child(ctrl)
			_task_pins[key] = ctrl
			var sign := Button.new()
			sign.name = "FocusTask" + String(pin.id).to_pascal_case()
			sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for state_name in ["normal", "hover", "pressed"]:
				sign.add_theme_stylebox_override(state_name, _blank)
			sign.add_theme_stylebox_override("focus", _underline)
			%Signs.add_child(sign)
			sign.pressed.connect(_choose.bind(key, sign))
			sign.focus_entered.connect(_reveal_focused.bind(key))
			_focus[key] = sign
		var ctrl: Control = _task_pins[key]
		ctrl.apply_pin(pin)
		var show_pin := not developer_preview and not _previewing
		ctrl.visible = show_pin
		var focus_btn: Button = _focus[key]
		focus_btn.visible = show_pin
		var pin_title := String(pin.title)
		var pin_done := bool(pin.get("done", false))
		focus_btn.accessibility_name = ("回访·%s　%s" % [pin_title, String(pin.subtitle)]) if pin_done else ("%s　%s" % [pin_title, String(pin.subtitle)])
		focus_btn.tooltip_text = ("回访 · " + pin_title) if pin_done else pin_title
	for existing: String in _task_pins.keys():
		if not active_keys.has(existing):
			_task_pins[existing].visible = false
			if _focus.has(existing):
				_focus[existing].visible = false
	_link_focus()


func hud_rect() -> Rect2:
	return $Footer.hud_rect()


func show_exploration_progress(progress: float, failed := false) -> void:
	$Footer.show_exploration_progress(progress, failed)


func exploration_titles() -> Dictionary:
	return _copy.exploration


func set_sample_active(on: bool) -> void:
	_previewing = on
	_chart.cancel_gesture()
	close_first_visit_guide()
	$Footer.set_sample_active(on)
	if _act_guide != null:
		_act_guide.visible = not on and int(_act_guide_data.get("total_tasks", 0)) > 0
	for key: String in _task_pins:
		_task_pins[key].visible = not on
		if _focus.has(key):
			_focus[key].visible = not on
	if _screen.size.y > 0.0:
		_place_signs()
	_link_focus()


func show_field_echo(kind: String, brief: String) -> void:
	var mark: String = {"level": "bamboo", "warmth": "hearth", "clarity": "water", "tokens": "fund"}.get(kind, kind)
	if mark == "hall_fund":
		var badge := brief if not brief.is_empty() else ("+%d 枚" % maxi(33, _token_change))
		$Footer.highlight_record("fund", badge)
		%FieldEcho.accessibility_description = String(_copy.echo.get("hall_fund", badge))
		%FieldEcho.present("hall_fund", String(_copy.echo.get("hall_fund", badge)))
		return
	if mark == "fund_return":
		var badge := brief if not brief.is_empty() else ("+%d 枚" % maxi(10, _token_change))
		$Footer.highlight_record("fund", badge)
		var summary: String = _copy.echo[mark]
		%FieldEcho.accessibility_description = summary
		%FieldEcho.present(mark, summary)
		return
	if mark == "rebate":
		$Footer.highlight_record("fund", brief)
		var summary := String(_copy.echo.get("rebate", brief))
		%FieldEcho.accessibility_description = summary if brief.is_empty() else "%s · %s" % [summary, brief]
		%FieldEcho.present("", "")
		return
	var highlight_id := ""
	if mark in ["hearth", "ledger_hearth"]:
		highlight_id = "hearth"
	elif mark in ["water", "sample_mark", "slope_ban"]:
		highlight_id = "water"
	elif mark == "fund":
		highlight_id = "fund"
	var cost := "%+d 枚" % _token_change if highlight_id == "fund" and _token_change != 0 else ""
	$Footer.highlight_record(highlight_id, cost)
	var caption: String = _copy.echo.get(mark, brief)
	%FieldEcho.accessibility_description = caption if mark in [
		"school_bell", "market_lantern", "veto_seal", "night_school", "firefly_creek", "river_pact",
		"ledger_hearth", "sample_mark", "camphor_seal", "slope_ban", "hall_beam",
	] else brief
	%FieldEcho.present(mark, caption)


func clear_field_echo() -> void:
	%FieldEcho.accessibility_description = ""
	$Footer.highlight_record("")
	%FieldEcho.present("", "")


func _refresh_visibility() -> void:
	var active := is_visible_in_tree()
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if active else SubViewport.UPDATE_DISABLED
	if not active:
		first_visit_guide.hide()
		_highlight("")
		clear_field_echo()
		return
	set_growth_snapshot({})
	for id: String in _sites:
		var visited := OldVisit.is_visited(id)
		if visited and not _stamps.has(id):
			_add_stamp(id)
		if _stamps.has(id):
			_stamps[id].visible = visited
		var name_and_status: String = _illustration.site_label(id)
		if visited:
			name_and_status += "　" + String(_copy.visited)
		_focus[id].accessibility_name = name_and_status
		_focus[id].tooltip_text = ("回访 · " + _illustration.site_label(id)) if visited else _illustration.site_label(id)
	_layout()


func _add_stamp(id: String) -> void:
	var stamp := Label.new()
	stamp.name = "Visit" + id.to_pascal_case()
	stamp.text = _copy.visited
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.rotation = -0.055
	stamp.add_theme_color_override("font_color", Color("9c2e20"))
	var box := StyleBoxFlat.new()
	box.bg_color = Color("f5ecd6f0")
	box.border_color = Color("a63626d8")
	box.set_border_width_all(1)
	box.set_corner_radius_all(2)
	box.shadow_color = Color(0.12, 0.08, 0.05, 0.18)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0, 1)
	box.content_margin_left = 4
	box.content_margin_right = 4
	stamp.add_theme_stylebox_override("normal", box)
	%Signs.add_child(stamp)
	_stamps[id] = stamp


func sheet_rect() -> Rect2:
	var rect := SurveyLayout.sheet_rect(size)
	return Rect2(global_position + rect.position, rect.size)


func chart_rect() -> Rect2:
	return _chart.get_global_rect()


func _layout() -> void:
	if not is_node_ready():
		return
	var sheet := SurveyLayout.sheet_rect(size)
	$Sheet.position = sheet.position
	$Sheet.size = sheet.size
	_ink.size = sheet.size
	_illustration.size = sheet.size
	_illustration.fit()
	var plate := _illustration.plate_rect()
	_chart.position = sheet.position + plate.position
	_chart.size = plate.size
	_screen.size = plate.size
	var units := _illustration.unit_scale()
	var caption := $Sheet/StageCaption as Label
	caption.add_theme_font_size_override("font_size", maxi(13, roundi(31.0 * units.x)))
	caption.size = Vector2(sheet.size.x * .25, 66.0 * units.y)
	caption.position = Vector2(1519.0 * units.x - caption.size.x, 67.0 * units.y - caption.size.y * .5)
	$Footer.size = size
	$Footer.fit(sheet, size)
	$ZoomBar.fit(Rect2(_chart.position, _chart.size), size)
	_layout_act_guide()
	_place_signs()
	_apply_view()
	_link_focus()


func _apply_view() -> void:
	if not is_node_ready() or _chart.size.y <= 0:
		return
	var plate := _illustration.plate_rect()
	if not is_equal_approx(_illustration.view_zoom, map_zoom):
		_illustration.view_zoom = map_zoom
		_illustration.queue_redraw()
		_place_signs()
	var center_on_sheet := plate.position + _chart.center * plate.size
	var origin := _chart.size * .5 - center_on_sheet * map_zoom
	for layer: Control in [_ink, %Signs, %FieldEcho]:
		layer.position = origin
		layer.size = _illustration.size
		layer.scale = Vector2.ONE * map_zoom
	# The 3D ink is redrawn at the window's resolution, even at maximum zoom.
	var units := PAPER_HEIGHT / _illustration.size.y
	var eye := (center_on_sheet - _illustration.size * .5) * units
	_camera.position = Vector3(eye.x, 6.0, eye.y)
	_camera.size = _chart.size.y * units / map_zoom
	$Sheet.queue_redraw()
	$ZoomBar.show_zoom(map_zoom)
	_highlight("")


func _draw_map_scale() -> void:
	if map_zoom <= 1.0:
		return
	# The original legend is printed on the paper. At detail scale, use stock from
	# just below it and a measured rule derived from the survey's horizontal extent.
	var sheet: TextureRect = $Sheet
	var units := _illustration.unit_scale()
	var patch := Rect2(Vector2(1368, 898) * units, Vector2(166, 39) * units)
	var tex_scale := sheet.texture.get_size() / Vector2(1586.0, 992.0)
	sheet.draw_texture_rect_region(sheet.texture, patch, Rect2(Vector2(1368, 940) * tex_scale, Vector2(166, 39) * tex_scale))
	var meters := 100
	for distance: int in [500, 250, 200]:
		if distance * map_zoom <= 500.0:
			meters = distance
			break
	var right := Vector2(1526, 931) * units
	var length := _chart.size.x * map_zoom * meters / float(_illustration.atlas.extent[0])
	var ink := Color("555844")
	sheet.draw_line(right - Vector2(length, 0), right, ink, maxf(1.0, 1.5 * units.x), true)
	for fraction: float in [0.0, .5, 1.0]:
		var bottom := right - Vector2(length * fraction, 0)
		sheet.draw_line(bottom - Vector2(0, 7 * units.y), bottom, ink, maxf(1.0, 1.5 * units.x), true)
	var pen: Font = $Sheet/StageCaption.get_theme_font("font")
	var px := maxi(11, roundi(18 * units.x))
	var caption := str(meters) + str(_copy.meters)
	var width := pen.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	sheet.draw_string(pen, right - Vector2(width, 13 * units.y), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


func _place_signs() -> void:
	if not _illustration or _illustration.size.y <= 0:
		return
	var units := PAPER_HEIGHT / _illustration.size.y
	var center := _illustration.size * .5
	var reserved: Array[Rect2] = []
	for id: String in _sites:
		var image := _illustration.image_box(id)
		var mesh := _tickets[id]
		var plane := mesh.mesh as PlaneMesh
		plane.size = image.size * units
		var loc := (image.get_center() - center) * units
		mesh.position = Vector3(loc.x, .015, loc.y)
		var caption := _illustration.label_rect(id)
		var hit := image.merge(caption).grow(2.5 * _illustration.unit_scale().x)
		if _illustration.narrow():
			var min_hit := 28.0 * _illustration.size.x / 480.0
			var extra := (Vector2.ONE * min_hit - hit.size).max(Vector2.ZERO)
			hit = hit.grow_individual(extra.x * .5, extra.y * .5, extra.x * .5, extra.y * .5)
		var collision := _colliders[id]
		var shape := collision.shape as BoxShape3D
		shape.size = Vector3(hit.size.x * units, .055, hit.size.y * units)
		var middle := (hit.get_center() - center) * units
		collision.position = Vector3(middle.x, .035, middle.y)
		_hit_rects[id] = hit
		_focus[id].position = _hit_rects[id].position
		_focus[id].size = hit.size
		reserved.append(_hit_rects[id])
		if _stamps.has(id):
			var stamp := _stamps[id]
			stamp.add_theme_font_size_override("font_size", maxi(9,roundi(_illustration.font_size_for_site() * .64)))
			stamp.reset_size()
			stamp.position = caption.end - Vector2(0, caption.size.y * .53)
	var keys := _task_pins.keys()
	keys.sort()
	var plate := _illustration.plate_rect()
	var gap := maxf(1.5, 3.0 * _illustration.unit_scale().x)
	for key: String in keys:
		var pin_ctrl: TaskPin = _task_pins[key]
		if not pin_ctrl.visible:
			_hit_rects.erase(key)
			continue
		var anchor := _illustration.world_point(_task_points[key])
		var pin_hit := pin_ctrl.fit_at(anchor, _illustration.unit_scale().x, _illustration.view_zoom, _illustration.narrow())
		pin_hit.position = SurveyLayout.pin_position(pin_hit, plate, reserved, gap)
		pin_ctrl.place_label(pin_hit.position)
		_hit_rects[key] = pin_hit
		_focus[key].position = pin_hit.position
		_focus[key].size = pin_hit.size
		reserved.append(pin_hit)
	%FieldEcho.fit(Rect2(Vector2.ZERO, _illustration.size), reserved)


func _link_focus() -> void:
	var order: Array[Button] = []
	for id: String in _sites:
		order.append(_focus[id])
	for key: String in _task_pins:
		if _task_pins[key].visible and _focus.has(key):
			order.append(_focus[key])
	if _act_guide.visible:
		order.append(_act_guide)
	if _guide_replay.visible:
		order.append(_guide_replay)
	if first_visit_guide.visible:
		order.append_array(first_visit_guide.choices())
	order.append_array([_actions.fund, _actions.hearth, _actions.water])
	order.append_array($ZoomBar.get_node("Marks").get_children())
	if _actions.enter.visible:
		order.append_array([_actions.enter, _actions.archive, _actions.explore_village])
	for i in order.size():
		var b := order[i]
		b.focus_next = b.get_path_to(order[(i + 1) % order.size()])
		b.focus_previous = b.get_path_to(order[posmod(i - 1, order.size())])


func item_rect(id: String) -> Rect2:
	if id == "first_visit_guide":
		return _guide_replay.get_global_rect() if _guide_replay.is_visible_in_tree() else Rect2()
	if _actions.has(id):
		return _actions[id].get_global_rect() if _actions[id].is_visible_in_tree() else Rect2()
	if not _hit_rects.has(id):
		return Rect2()
	var hit: Rect2 = _hit_rects[id]
	return Rect2(_ink.global_position + hit.position * map_zoom, hit.size * map_zoom).intersection(chart_rect())


func screen_point(id: String) -> Vector2:
	var bounds := item_rect(id)
	return bounds.get_center() if bounds.has_area() else Vector2(-1, -1)


func _pick(at: Vector2) -> String:
	if not Rect2(Vector2.ZERO, _chart.size).has_point(at):
		return ""
	if not _previewing:
		var sheet_at := (at - _ink.position) / map_zoom
		for key: String in _task_pins:
			if _task_pins[key].visible and _hit_rects.has(key) and _hit_rects[key].has_point(sheet_at):
				return key
	var local := at * Vector2(_viewport.size) / _chart.size
	var ray_from := _camera.project_ray_origin(local)
	var query := PhysicsRayQueryParameters3D.create(ray_from, ray_from + _camera.project_ray_normal(local) * _camera.far)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := _camera.get_world_3d().direct_space_state.intersect_ray(query)
	return str(hit.collider.get_meta(&"site")) if not hit.is_empty() else ""


func _reveal_focused(id: String) -> void:
	if map_zoom <= 1.0 or not _hit_rects.has(id) or item_rect(id).has_area():
		return
	var plate := _illustration.plate_rect()
	_chart.center_on((_hit_rects[id].get_center() - plate.position) / plate.size)


func _highlight(id: String) -> void:
	var cursor := Control.CURSOR_DRAG if map_zoom > 1.0 else Control.CURSOR_ARROW
	_chart.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _focus.has(id) and not _previewing else cursor
	if _hover == id:
		return
	if _task_pins.has(_hover):
		_task_pins[_hover].set_hovered(false)
	elif _focus.has(_hover):
		_focus[_hover].add_theme_stylebox_override("normal", _blank)
		if _tickets.has(_hover):
			(_tickets[_hover].material_override as ShaderMaterial).set_shader_parameter("highlight", 0.0)
	_hover = id
	if _task_pins.has(id):
		_task_pins[id].set_hovered(true)
	elif _focus.has(id):
		_focus[id].add_theme_stylebox_override("normal", _underline)
		if _tickets.has(id):
			(_tickets[id].material_override as ShaderMaterial).set_shader_parameter("highlight", 1.0)


func _choose(id: String, opener: Button) -> void:
	if _previewing:
		return
	opener.grab_focus()
	chosen.emit(id)


func _tap_chart(start: Vector2, at: Vector2) -> void:
	if _previewing:
		return
	var id := _pick(at)
	if _focus.has(id) and _pick(start) == id:
		_choose(id, _focus[id])


func handle_zoom_key(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.ctrl_pressed or event.meta_pressed or event.alt_pressed:
		return false
	match event.keycode:
		KEY_PLUS, KEY_EQUAL, KEY_KP_ADD:
			_chart.zoom_by(Navigation.STEP)
		KEY_MINUS, KEY_KP_SUBTRACT:
			_chart.zoom_by(1.0 / Navigation.STEP)
		KEY_0, KEY_KP_0:
			_chart.reset()
		_:
			return false
	return true

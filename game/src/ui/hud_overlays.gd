extends Control
## Gameplay HUD (vertical round inscription, 3 ink footprints, seal buttons),
## Hold-D Data Mode 3D-projected overlay, Pause Menu (Esc), Notice Toast, and Dev Debug Panel (`).

const SimConfig = preload("res://src/sim/config.gd")
const SimSelectors = preload("res://src/sim/selectors.gd")

signal go_out_requested
signal back_council_requested
signal restart_requested
signal title_requested
signal journal_requested

var valley_ref: Node3D
var camera_ref: Camera3D

# Gameplay HUD (LOOK & WALK)
var _hud_layer: Control
var _round_col_label: Label
var _prompt_label: Label
var _footprint_box: HBoxContainer
var _footprints: Array[Label] = []
var _go_out_btn: Button
var _council_btn: Button
var _village_stats: Label
var _journal_btn: Button
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: float = 0.0

# Data mode overlay (Hold D)
var _data_layer: Control
var _data_reservoir_lbl: Label
var _data_house_labels: Dictionary = {}
var _data_fund_label: Label

# Pause menu (Esc)
var _pause_layer: ColorRect
var _menu_mute_btn: Button

# Dev debug panel (`)
var _debug_panel: PanelContainer
var _dbg_c_slider: HSlider
var _dbg_c_val: Label
var _dbg_h_slider: HSlider
var _dbg_h_val: Label
var _dbg_g_slider: HSlider
var _dbg_g_val: Label
var _dbg_night_chk: CheckButton


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_hud()
	_build_data_mode()
	_build_pause_menu()
	_build_debug_panel()
	GameStore.state_changed.connect(func(_s: Dictionary) -> void: refresh_hud())
	GameStore.phase_changed.connect(func(_p: int) -> void: refresh_hud())
	GameStore.data_mode_changed.connect(func(on: bool) -> void: _data_layer.visible = on)
	GameStore.notice_requested.connect(show_toast)
	GameStore.mute_changed.connect(_refresh_mute_label)
	refresh_hud()


func is_pause_open() -> bool:
	return _pause_layer.visible


func mount_menus(layer: Control) -> void:
	_pause_layer.reparent(layer, false)
	_debug_panel.reparent(layer, false)


func toggle_pause_menu() -> void:
	_pause_layer.visible = not _pause_layer.visible
	_refresh_mute_label(GameStore.muted)


func close_pause_menu() -> void:
	_pause_layer.visible = false


func toggle_debug_panel() -> void:
	_debug_panel.visible = not _debug_panel.visible


func show_toast(message: String) -> void:
	if message.strip_edges().is_empty():
		return
	_toast_label.text = message
	_toast_panel.visible = true
	_toast_timer = 4.2


func refresh_hud() -> void:
	var phase := GameStore.phase
	var in_play_map := (phase == GameStore.Phase.LOOK or phase == GameStore.Phase.WALK)
	_hud_layer.visible = in_play_map
	if phase in [GameStore.Phase.TITLE, GameStore.Phase.YEAR_END, GameStore.Phase.ENDING, GameStore.Phase.LEDGER, GameStore.Phase.UPSTREAM, GameStore.Phase.TEASER]:
		_toast_panel.visible = false
	if not in_play_map:
		return

	var ui_copy: Dictionary = GameStore.content.ui
	var hud_copy: Dictionary = ui_copy.get("hud", {})
	var labels: Array = ui_copy.get("roundLabels", [])
	var r_idx := clampi(int(GameStore.sim.get("round", 1)) - 1, 0, maxi(labels.size() - 1, 0))
	var raw_label := String(labels[r_idx]) if r_idx < labels.size() else "第一回合"
	# Vertical calligraphy inscription on top-left
	var chars: Array[String] = []
	for ch in raw_label:
		if ch != " ":
			chars.append(ch)
	_round_col_label.text = "\n".join(chars)

	var walk_left: int = int(GameStore.sim.get("walkLeft", 0))
	var in_walk := phase == GameStore.Phase.WALK
	var state := GameStore.sim
	var copy: Dictionary = ui_copy["roundtable"]
	var residents := SimConfig.BASE_RESIDENTS + int(state["newResidents"])
	_village_stats.text = "   /   ".join([String(copy["hudWater"]) % copy["classShort"][int(state["waterClass"]) - 1], String(copy["hudFund"]) % state["fund"], String(copy["hudPeople"]) % residents])
	_journal_btn.text = copy["progressBtn"]
	_go_out_btn.text = String(hud_copy.get("goOut", "出门走访"))
	_go_out_btn.visible = phase == GameStore.Phase.LOOK
	_council_btn.text = String(hud_copy.get("backCouncil", "回村委议事"))
	_council_btn.visible = in_walk
	_footprint_box.visible = in_walk

	for i in _footprints.size():
		var available := i < walk_left
		_footprints[i].visible = i < int(state["seasonWalkCapacity"])
		_footprints[i].modulate.a = 1.0 if available else 0.24

	if phase == GameStore.Phase.LOOK:
		_prompt_label.text = String(hud_copy.get("lookPrompt", "俯瞰山谷，点一户人家或点击「出门走访」"))
	elif walk_left <= 0:
		_prompt_label.text = String(hud_copy.get("walkExhausted", "本回合脚力已用尽，请回村委议事"))
	else:
		_prompt_label.text = String(hud_copy.get("walkPrompt", "点击任意一户屋顶敲门拜访，或点击「回村委议事」"))


func _process(delta: float) -> void:
	if _toast_panel.visible:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false
	if _data_layer.visible and camera_ref != null and valley_ref != null:
		_update_data_mode_overlay()


func _update_data_mode_overlay() -> void:
	var sim: Dictionary = GameStore.sim
	var view: Dictionary = GameStore.world_view()
	var d_copy: Dictionary = GameStore.content.ui.get("dataMode", {})
	var w_names: Dictionary = GameStore.content.ui.get("waterClassNames", {})
	var w_class := int(view["waterClass"])
	var w_label := String(w_names.get(str(w_class), str(w_class)))

	# Reservoir projection
	var res_pos: Vector3 = valley_ref.get_reservoir_anchor()
	if not camera_ref.is_position_behind(res_pos):
		var sp := camera_ref.unproject_position(res_pos)
		_data_reservoir_lbl.visible = true
		_data_reservoir_lbl.position = sp - Vector2(90, 26)
		_data_reservoir_lbl.text = String(d_copy.get("reservoirFormat", "龙坞水库\nC = %.1f · %s")) % [float(view["c"]), w_label]
	else:
		_data_reservoir_lbl.visible = false

	# Household projections
	var houses_sim: Dictionary = sim.get("households", {})
	for id: String in SimConfig.HOUSEHOLD_IDS:
		var lbl: Label = _data_house_labels[id]
		var node: Node3D = valley_ref.get_house_node(id)
		if node == null or not houses_sim.has(id):
			lbl.visible = false
			continue
		var world_pt := node.global_position + Vector3(0.0, 14.0, 0.0)
		if camera_ref.is_position_behind(world_pt):
			lbl.visible = false
			continue
		var sp := camera_ref.unproject_position(world_pt)
		lbl.visible = true
		lbl.position = sp - Vector2(72, 34)
		var h: Dictionary = houses_sim[id]
		var cfg := SimConfig.household_config(id)
		var rec: Dictionary = GameStore.content.households.get(id, {})
		var status := "封山" if bool(h["evicted"]) else ("未签约" if h["signed"] == null else ("已签 %d%%" % int(round(float(h["signed"]["tier"]) * 100.0))))
		lbl.text = String(d_copy.get("houseFormat", "%s\n视野 %.1f 年 · %.1f 亩\n%s")) % [
			String(rec.get("name", id)), float(h["horizon"]), float(cfg["area"]), status
		]

	# Bottom-left fund & queue panel
	var queue: Array = sim.get("creekQueue", [60.0, 60.0])
	var q0 := float(queue[0]) if queue.size() > 0 else 0.0
	var q1 := float(queue[1]) if queue.size() > 1 else 0.0
	_data_fund_label.text = String(d_copy.get("fundPanel", "善水池：%.2f 万\n预计支出：%.2f 万\n均视野：%.2f\n队列：[%.1f, %.1f]")) % [
		float(sim.get("fund", 0.0)),
		SimSelectors.estimated_round_outflow(sim),
		float(view["avgHorizon"]),
		q0,
		q1,
	]


func _refresh_mute_label(is_muted: bool) -> void:
	if _menu_mute_btn == null:
		return
	var ui_copy: Dictionary = GameStore.content.ui
	_menu_mute_btn.text = String(ui_copy.get("muteOff", "声音：静音")) if is_muted else String(ui_copy.get("muteOn", "声音：开"))


func _build_hud() -> void:
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Source Han Serif SC", "Noto Serif CJK SC", "Songti SC", "SimSun"])

	_hud_layer = Control.new()
	_hud_layer.name = "GameHUD"
	_hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_layer)
	_hud_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Top-left vertical scroll round inscription
	var tag_panel := PanelContainer.new()
	tag_panel.offset_left = 36.0
	tag_panel.offset_top = 64.0
	var tstyle := StyleBoxFlat.new()
	tstyle.bg_color = Color(0.953, 0.945, 0.891, 0.92)
	tstyle.border_width_left = 2
	tstyle.border_width_right = 2
	tstyle.border_color = Color(0.64, 0.27, 0.20, 0.85)
	tstyle.content_margin_left = 10.0
	tstyle.content_margin_right = 10.0
	tstyle.content_margin_top = 12.0
	tstyle.content_margin_bottom = 12.0
	tag_panel.add_theme_stylebox_override("panel", tstyle)
	tag_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(tag_panel)

	_round_col_label = Label.new()
	_round_col_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round_col_label.add_theme_font_override("font", serif)
	_round_col_label.add_theme_font_size_override("font_size", 19)
	_round_col_label.add_theme_color_override("font_color", Color(0.14, 0.28, 0.24, 1.0))
	tag_panel.add_child(_round_col_label)

	# Top-center subtle prompt pill
	_prompt_label = Label.new()
	_prompt_label.anchor_left = 0.22
	_prompt_label.anchor_right = 0.78
	_prompt_label.anchor_top = 0.0
	_prompt_label.anchor_bottom = 0.0
	_prompt_label.offset_left = 0.0
	_prompt_label.offset_right = 0.0
	_prompt_label.offset_top = 24.0
	_prompt_label.offset_bottom = 52.0
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 16)
	_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.98, 0.91, 1.0))
	_prompt_label.add_theme_constant_override("outline_size", 4)
	_prompt_label.add_theme_color_override("font_outline_color", Color(0.08, 0.16, 0.13, 0.72))
	_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_prompt_label)

	# Top-right walk footprints + seal action button
	var top_right := HBoxContainer.new()
	top_right.anchor_left = 1.0
	top_right.anchor_right = 1.0
	top_right.anchor_top = 0.0
	top_right.anchor_bottom = 0.0
	top_right.offset_left = -460.0
	top_right.offset_right = -158.0
	top_right.offset_top = 20.0
	top_right.offset_bottom = 66.0
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 14)
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(top_right)

	_footprint_box = HBoxContainer.new()
	_footprint_box.add_theme_constant_override("separation", 6)
	top_right.add_child(_footprint_box)
	for _i in SimConfig.WALK_POINTS + SimConfig.EXTRA_WALK:
		var fp := Label.new()
		fp.text = "步"
		fp.add_theme_font_override("font", serif)
		fp.add_theme_font_size_override("font_size", 20)
		fp.add_theme_color_override("font_color", Color(0.98, 0.95, 0.84, 1.0))
		fp.add_theme_constant_override("outline_size", 4)
		fp.add_theme_color_override("font_outline_color", Color(0.10, 0.19, 0.16, 0.92))
		_footprint_box.add_child(fp)
		_footprints.append(fp)

	_go_out_btn = Button.new()
	_go_out_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_go_out_btn.pressed.connect(func() -> void: go_out_requested.emit())
	top_right.add_child(_go_out_btn)

	_council_btn = Button.new()
	_council_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_council_btn.pressed.connect(func() -> void: back_council_requested.emit())
	top_right.add_child(_council_btn)

	var strip := HBoxContainer.new()
	strip.position = Vector2(88.0, 82.0)
	strip.add_theme_constant_override("separation", 4)
	_hud_layer.add_child(strip)
	var readings := PanelContainer.new()
	var ink := StyleBoxFlat.new()
	ink.bg_color = Color(0.07, 0.17, 0.14, 0.92)
	ink.border_width_left = 3
	ink.border_color = Color("#c8aa72")
	ink.content_margin_left = 14
	ink.content_margin_right = 14
	readings.add_theme_stylebox_override("panel", ink)
	readings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(readings)
	_village_stats = Label.new()
	_village_stats.add_theme_color_override("font_color", Color("#faf4df"))
	_village_stats.add_theme_font_size_override("font_size", 16)
	readings.add_child(_village_stats)
	_journal_btn = Button.new()
	_journal_btn.theme_type_variation = &"GuideButton"
	_journal_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_journal_btn.pressed.connect(func() -> void: journal_requested.emit())
	strip.add_child(_journal_btn)

	# Notice toast
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.anchor_left = 0.24
	_toast_panel.anchor_right = 0.76
	_toast_panel.anchor_top = 0.0
	_toast_panel.anchor_bottom = 0.0
	_toast_panel.offset_left = 0.0
	_toast_panel.offset_right = 0.0
	_toast_panel.offset_top = 74.0
	_toast_panel.offset_bottom = 122.0
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ts := StyleBoxFlat.new()
	ts.bg_color = Color(0.958, 0.948, 0.895, 0.96)
	ts.border_width_left = 3
	ts.border_color = Color(0.64, 0.27, 0.20, 1.0)
	ts.content_margin_left = 18.0
	ts.content_margin_right = 18.0
	ts.content_margin_top = 8.0
	ts.content_margin_bottom = 8.0
	_toast_panel.add_theme_stylebox_override("panel", ts)
	add_child(_toast_panel)
	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 16)
	_toast_panel.add_child(_toast_label)


func _build_data_mode() -> void:
	_data_layer = Control.new()
	_data_layer.name = "DataModeOverlay"
	_data_layer.visible = false
	_data_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_data_layer)
	_data_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var tag_style := StyleBoxFlat.new()
	tag_style.bg_color = Color(0.08, 0.15, 0.13, 0.88)
	tag_style.border_width_left = 2
	tag_style.border_color = Color(0.96, 0.82, 0.44, 0.9)
	tag_style.content_margin_left = 10.0
	tag_style.content_margin_right = 10.0
	tag_style.content_margin_top = 6.0
	tag_style.content_margin_bottom = 6.0

	_data_reservoir_lbl = Label.new()
	_data_reservoir_lbl.add_theme_stylebox_override("normal", tag_style)
	_data_reservoir_lbl.add_theme_font_size_override("font_size", 14)
	_data_reservoir_lbl.add_theme_color_override("font_color", Color(0.96, 0.98, 0.92, 1.0))
	_data_layer.add_child(_data_reservoir_lbl)

	for id: String in SimConfig.HOUSEHOLD_IDS:
		var lbl := Label.new()
		lbl.add_theme_stylebox_override("normal", tag_style)
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color(0.96, 0.96, 0.90, 1.0))
		_data_layer.add_child(lbl)
		_data_house_labels[id] = lbl

	var fund_panel := PanelContainer.new()
	fund_panel.anchor_top = 1.0
	fund_panel.anchor_bottom = 1.0
	fund_panel.offset_left = 36.0
	fund_panel.offset_top = -235.0
	fund_panel.offset_right = 315.0
	fund_panel.offset_bottom = -125.0
	fund_panel.add_theme_stylebox_override("panel", tag_style)
	_data_layer.add_child(fund_panel)
	_data_fund_label = Label.new()
	_data_fund_label.add_theme_font_size_override("font_size", 15)
	_data_fund_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.82, 1.0))
	fund_panel.add_child(_data_fund_label)


func _build_pause_menu() -> void:
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Source Han Serif SC", "Noto Serif CJK SC", "Songti SC", "SimSun"])

	_pause_layer = ColorRect.new()
	_pause_layer.name = "PauseMenu"
	_pause_layer.color = Color(0.05, 0.10, 0.08, 0.62)
	_pause_layer.visible = false
	_pause_layer.z_index = 20
	add_child(_pause_layer)
	_pause_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.35
	panel.anchor_right = 0.65
	panel.anchor_top = 0.24
	panel.anchor_bottom = 0.76
	panel.offset_left = 0.0
	panel.offset_right = 0.0
	panel.offset_top = 0.0
	panel.offset_bottom = 0.0
	panel.theme_type_variation = &"GuidePanel"
	_pause_layer.add_child(panel)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	var m_copy: Dictionary = GameStore.content.ui.get("menu", {})
	var title := Label.new()
	title.text = String(m_copy.get("title", "暂歇片刻"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", serif)
	title.add_theme_font_size_override("font_size", 30)
	v.add_child(title)

	var resume_btn := Button.new()
	resume_btn.text = String(m_copy.get("resume", "继续走访"))
	resume_btn.pressed.connect(close_pause_menu)
	v.add_child(resume_btn)

	var restart_btn := Button.new()
	restart_btn.theme_type_variation = &"PaperButton"
	restart_btn.text = String(m_copy.get("restart", "重新开始第一幕"))
	restart_btn.pressed.connect(func() -> void:
		close_pause_menu()
		restart_requested.emit()
	)
	v.add_child(restart_btn)

	_menu_mute_btn = Button.new()
	_menu_mute_btn.theme_type_variation = &"PaperButton"
	_menu_mute_btn.pressed.connect(func() -> void: GameStore.toggle_mute())
	v.add_child(_menu_mute_btn)

	var title_btn := Button.new()
	title_btn.theme_type_variation = &"PaperButton"
	title_btn.text = String(m_copy.get("toTitle", "返回标题"))
	title_btn.pressed.connect(func() -> void:
		close_pause_menu()
		title_requested.emit()
	)
	v.add_child(title_btn)
	_refresh_mute_label(GameStore.muted)


func _build_debug_panel() -> void:
	_debug_panel = PanelContainer.new()
	_debug_panel.name = "DevDebugPanel"
	_debug_panel.visible = false
	_debug_panel.z_index = 25
	_debug_panel.offset_left = 18.0
	_debug_panel.offset_top = 120.0
	_debug_panel.offset_right = 330.0
	_debug_panel.offset_bottom = 445.0
	var ds := StyleBoxFlat.new()
	ds.bg_color = Color(0.08, 0.13, 0.11, 0.92)
	ds.border_width_left = 1
	ds.border_width_top = 1
	ds.border_width_right = 1
	ds.border_width_bottom = 1
	ds.border_color = Color(0.82, 0.78, 0.56, 0.6)
	ds.content_margin_left = 14.0
	ds.content_margin_right = 14.0
	ds.content_margin_top = 12.0
	ds.content_margin_bottom = 12.0
	_debug_panel.add_theme_stylebox_override("panel", ds)
	add_child(_debug_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_debug_panel.add_child(v)

	var header := Label.new()
	header.text = "开发调试面板（按 ` 关闭）"
	header.add_theme_font_size_override("font_size", 15)
	header.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55, 1.0))
	v.add_child(header)

	_dbg_c_val = Label.new()
	_dbg_c_val.text = "水库污染 C: 60"
	_dbg_c_val.add_theme_font_size_override("font_size", 14)
	_dbg_c_val.add_theme_color_override("font_color", Color.WHITE)
	v.add_child(_dbg_c_val)
	_dbg_c_slider = HSlider.new()
	_dbg_c_slider.min_value = 5.0
	_dbg_c_slider.max_value = 90.0
	_dbg_c_slider.value = 60.0
	_dbg_c_slider.value_changed.connect(func(val: float) -> void:
		_dbg_c_val.text = "水库污染 C: %.1f" % val
		GameStore.set_debug_override({"c": val})
	)
	v.add_child(_dbg_c_slider)

	_dbg_h_val = Label.new()
	_dbg_h_val.text = "全村视野: 1.5 年"
	_dbg_h_val.add_theme_font_size_override("font_size", 14)
	_dbg_h_val.add_theme_color_override("font_color", Color.WHITE)
	v.add_child(_dbg_h_val)
	_dbg_h_slider = HSlider.new()
	_dbg_h_slider.min_value = 0.5
	_dbg_h_slider.max_value = 5.0
	_dbg_h_slider.step = 0.1
	_dbg_h_slider.value = 1.5
	_dbg_h_slider.value_changed.connect(func(val: float) -> void:
		_dbg_h_val.text = "全村视野: %.1f 年" % val
		GameStore.set_debug_override({"avgHorizon": val})
	)
	v.add_child(_dbg_h_slider)

	_dbg_g_val = Label.new()
	_dbg_g_val.text = "逆流资金: 0.0 万"
	_dbg_g_val.add_theme_font_size_override("font_size", 14)
	_dbg_g_val.add_theme_color_override("font_color", Color.WHITE)
	v.add_child(_dbg_g_val)
	_dbg_g_slider = HSlider.new()
	_dbg_g_slider.min_value = 0.0
	_dbg_g_slider.max_value = 25.0
	_dbg_g_slider.step = 0.5
	_dbg_g_slider.value = 0.0
	_dbg_g_slider.value_changed.connect(func(val: float) -> void:
		_dbg_g_val.text = "逆流资金: %.1f 万" % val
		GameStore.set_debug_override({"goldFlow": val})
	)
	v.add_child(_dbg_g_slider)

	_dbg_night_chk = CheckButton.new()
	_dbg_night_chk.text = "夜景模式（插章）"
	_dbg_night_chk.toggled.connect(func(on: bool) -> void:
		GameStore.set_debug_override({"night": on})
	)
	v.add_child(_dbg_night_chk)

	var reset_btn := Button.new()
	reset_btn.theme_type_variation = &"GuideButton"
	reset_btn.text = "恢复模拟实时值"
	reset_btn.pressed.connect(func() -> void:
		_dbg_night_chk.button_pressed = false
		GameStore.clear_debug_override()
	)
	v.add_child(reset_btn)

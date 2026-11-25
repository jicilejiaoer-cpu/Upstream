extends Node3D
## Main GameController: binds Valley, CameraRig, AudioMixer, PostProcess, UIRoot, and GameStore.

const SimStep = preload("res://src/sim/step.gd")
const AudioMixerScript = preload("res://src/audio/audio_mixer.gd")
const PostProcessShader = preload("res://src/ui/post_process.gdshader")

@onready var valley: Node3D = $Valley
@onready var camera_rig: Node3D = $Valley/CameraRig
@onready var ui: Control = $UI/UIRoot

var audio_mixer: Node
var post_process_mat: ShaderMaterial
var _cur_saturation: float = 0.82
var _target_saturation: float = 0.82
var _return_walk: Dictionary
var _return_site := 0
var _prev_phase: int = GameStore.Phase.BOOT


func _ready() -> void:
	_setup_post_process()
	_setup_audio()

	ui.bind_world(valley, camera_rig.camera)
	var guide = ui.guide
	guide.current_camera = camera_rig.camera
	guide.bind_houses(camera_rig.fieldworker, valley.get_node("Houses"))
	guide.household_requested.connect(_visit_household)
	guide.site_requested.connect(camera_rig.fly_to_site)
	camera_rig.ground_view_changed.connect(guide.show_custom_view)
	guide.walk_requested.connect(camera_rig.toggle_walk)
	guide.ground_requested.connect(_go_to_map_point)
	guide.overhead_requested.connect(func() -> void:
		camera_rig.show_overhead()
		guide.show_custom_view(false, true)
	)
	guide.mood_requested.connect(func() -> void:
		valley.set_mood(valley.mood + 1)
		guide.set_mood(valley.mood)
	)
	guide.modal_changed.connect(func(open: bool) -> void:
		camera_rig.modal_open = open
		ui.hud_overlays.set_field_controls_hidden(open or guide.hud_hidden)
		ui.return_button.visible = not open and not guide.hud_hidden
	)
	guide.hud_changed.connect(func(hidden: bool) -> void:
		ui.hud_overlays.set_field_controls_hidden(hidden)
		ui.return_button.visible = not hidden
	)
	camera_rig.view_changed.connect(guide.set_view)
	camera_rig.view_changed.connect(func(_site: int, walking: bool) -> void: ui.hud_overlays.set_field_view(walking))

	# Title & HUD action wiring
	ui.enter_requested.connect(func() -> void: GameStore.start_new_game(false))
	ui.continue_requested.connect(func() -> void: GameStore.continue_saved_game())
	ui.skip_prologue_requested.connect(func() -> void: GameStore.start_new_game(true))
	ui.return_requested.connect(func() -> void: ui.hud_overlays.toggle_pause_menu())
	ui.close_household_requested.connect(func() -> void: GameStore.leave_household())

	ui.hud_overlays.go_out_requested.connect(func() -> void: GameStore.begin_walk())
	ui.hud_overlays.back_council_requested.connect(func() -> void: GameStore.return_to_council())
	ui.hud_overlays.restart_requested.connect(func() -> void: GameStore.start_new_game(true))
	ui.hud_overlays.title_requested.connect(func() -> void: GameStore.set_phase(GameStore.Phase.TITLE))
	ui.roundtable_panel.journal_toggled.connect(func(open: bool) -> void:
		camera_rig.modal_open = open
	)

	ui.ending_flow.teaser_site_requested.connect(func(site_idx: int) -> void:
		camera_rig.release_external_drive()
		camera_rig.fly_to_site(site_idx)
	)

	# 3D world signal wiring
	valley.household_selected.connect(_visit_household)
	valley.eco_visuals.flow_finished.connect(func() -> void:
		if not ui.ending_flow.holding_sample():
			GameStore.finish_flow_animation()
	)

	# Prologue Director -> Overlay & Ink Splash
	var pd = valley.prologue_director
	pd.beat_changed.connect(ui.prologue_overlay.on_beat_changed)
	pd.subtitle_changed.connect(ui.prologue_overlay.on_subtitle_changed)
	pd.prologue_ready_to_continue.connect(ui.prologue_overlay.on_ready_to_continue)
	pd.mist_cut_changed.connect(func(opacity: float) -> void:
		post_process_mat.set_shader_parameter("mist_cut", opacity)
	)
	pd.ink_splash_changed.connect(func(p: float) -> void:
		if post_process_mat != null:
			post_process_mat.set_shader_parameter("ink_splash", p)
	)

	GameStore.phase_changed.connect(_on_phase_changed)
	GameStore.world_view_changed.connect(_on_world_view_changed)
	GameStore.set_phase(GameStore.Phase.TITLE)
	_on_phase_changed(GameStore.phase)
	_on_world_view_changed(GameStore.world_view())
	ui.show_phase(GameStore.phase)
	if "--market-day" in OS.get_cmdline_user_args():
		GameStore.start_market_demo()


func _visit_household(id: StringName) -> void:
	if camera_rig.modal_open or ui.hud_overlays.is_pause_open():
		return
	_return_walk = camera_rig.walk_pose()
	_return_site = camera_rig.site_index
	if not GameStore.visit_household(String(id)):
		_return_walk.clear()


func _process(delta: float) -> void:
	if post_process_mat != null:
		_cur_saturation = lerpf(_cur_saturation, _target_saturation, clampf(delta * 1.6, 0.0, 1.0))
		post_process_mat.set_shader_parameter("saturation", _cur_saturation)


func _unhandled_key_input(event: InputEvent) -> void:
	if GameStore.phase == GameStore.Phase.MARKET_DAY and ui.market_panel.handle_key(event):
		get_viewport().set_input_as_handled()
		return
	if ui.roundtable_panel.journal_open:
		if event.is_action_pressed("ui_cancel"):
			ui.roundtable_panel.toggle_journal()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		# Dev debug panel toggle (`)
		if event.keycode == KEY_QUOTELEFT and event.pressed and not event.echo:
			ui.hud_overlays.toggle_debug_panel()
			get_viewport().set_input_as_handled()
			return

		# Hold D for Data Mode (disabled in Prologue, Title, and while walking)
		if event.keycode == KEY_D and not event.echo:
			var allow_data := not (GameStore.phase in [GameStore.Phase.BOOT, GameStore.Phase.TITLE, GameStore.Phase.PROLOGUE])
			if allow_data and not camera_rig.walking:
				GameStore.set_data_mode(event.pressed)
				get_viewport().set_input_as_handled()
				return

	# Village guide shortcuts in LOOK / WALK
	if (GameStore.phase == GameStore.Phase.LOOK or GameStore.phase == GameStore.Phase.WALK) and not ui.hud_overlays.is_pause_open():
		if ui.guide.handle_shortcut(event):
			get_viewport().set_input_as_handled()
			return

	# Space / Enter confirm or advance
	if event.is_action_pressed("ui_accept"):
		if GameStore.phase == GameStore.Phase.PROLOGUE:
			if valley.prologue_director.ready_to_continue:
				GameStore.advance_from_prologue()
				get_viewport().set_input_as_handled()
				return
		elif ui.handle_confirm():
			get_viewport().set_input_as_handled()
			return

	# Escape: close guide modal -> close OFFER -> toggle pause menu
	if event.is_action_pressed("ui_cancel"):
		if ui.hud_overlays.is_pause_open():
			ui.hud_overlays.close_pause_menu()
		elif GameStore.phase == GameStore.Phase.OFFER:
			GameStore.close_offer()
		elif GameStore.phase != GameStore.Phase.TITLE:
			ui.hud_overlays.toggle_pause_menu()
		get_viewport().set_input_as_handled()


func _on_world_view_changed(view: Dictionary) -> void:
	# Spec: saturation Class V 0.75 -> Class I 1.0
	var w_class: int = clampi(int(view.get("waterClass", 4)), 1, 5)
	_target_saturation = lerpf(1.0, 0.75, float(w_class - 1) / 4.0)


func _on_phase_changed(phase: int) -> void:
	var old_phase := _prev_phase
	_prev_phase = phase
	var is_map_play := (phase == GameStore.Phase.LOOK or phase == GameStore.Phase.WALK)
	valley.visible = phase != GameStore.Phase.MARKET_DAY
	camera_rig.orbit_enabled = is_map_play

	if old_phase == GameStore.Phase.PROLOGUE and phase != GameStore.Phase.PROLOGUE:
		valley.prologue_director.stop_prologue()
		camera_rig.release_external_drive()
	if old_phase in [GameStore.Phase.FLOW, GameStore.Phase.FOLLOWUP_FLOW]:
		valley.eco_visuals.stop_flow_animation()
	if old_phase == GameStore.Phase.INTERLUDE and phase != GameStore.Phase.INTERLUDE:
		camera_rig.release_external_drive()

	match phase:
		GameStore.Phase.TITLE:
			_return_walk.clear()
			ui.guide.set_hud_hidden(false)
			camera_rig.reset_view()
			valley.set_mood(0)
			ui.guide.set_mood(0)
		GameStore.Phase.PROLOGUE:
			valley.prologue_director.start_prologue(GameStore.content.prologue)
		GameStore.Phase.ROUND_INTRO:
			camera_rig.release_external_drive()
			camera_rig.show_site(0)
		GameStore.Phase.LOOK:
			camera_rig.release_external_drive()
			if old_phase != GameStore.Phase.ROUND_INTRO:
				camera_rig.fly_to_site(0)
		GameStore.Phase.WALK:
			camera_rig.release_external_drive()
			if old_phase in [GameStore.Phase.DIALOG, GameStore.Phase.OFFER] and not _return_walk.is_empty():
				camera_rig.site_index = _return_site
				camera_rig.restore_walk_pose(_return_walk)
				_return_walk.clear()
			else:
				camera_rig.fly_to_families()
		GameStore.Phase.DIALOG:
			if not GameStore.focus.is_empty():
				var house: Node3D = valley.get_house_node(GameStore.focus)
				if house != null:
					camera_rig.fly_to_household_door(house)
		GameStore.Phase.COUNCIL:
			camera_rig.fly_to_site(4)
		GameStore.Phase.ROUND_TABLE, GameStore.Phase.FIELDWORK:
			camera_rig.release_external_drive()
			var chapter: String = GameStore.Roundtable.current_chapter(GameStore.sim)
			camera_rig.fly_to_site(int(GameStore.content.chapters[chapter]["site"]))
		GameStore.Phase.FLOW:
			camera_rig.fly_to_flow_overview()
			valley.eco_visuals.start_flow_animation(5.0)
		GameStore.Phase.FOLLOWUP_FLOW:
			camera_rig.show_reservoir_water()
			valley.eco_visuals.start_flow_animation(4.0)
		GameStore.Phase.INTERLUDE:
			var h02: Node3D = valley.get_house_node("h02")
			if h02 != null:
				camera_rig.fly_to_interlude_door(h02)
		GameStore.Phase.ENDING:
			var ending_id := SimStep.ending_of(GameStore.sim)
			camera_rig.fly_to_ending_shot(ending_id)


func _go_to_map_point(p: Vector2) -> void:
	if camera_rig.go_to_point(p):
		ui.guide.close_modal()
		ui.guide.show_custom_view(camera_rig.walking)
	else:
		ui.guide.map_hint.text = ui.guide.copy.no_ground


func _setup_post_process() -> void:
	var layer := CanvasLayer.new()
	layer.name = "PostProcess"
	layer.layer = 0
	add_child(layer)
	$UI.layer = 2
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_process_mat = ShaderMaterial.new()
	post_process_mat.shader = PostProcessShader
	post_process_mat.set_shader_parameter("saturation", _cur_saturation)
	post_process_mat.set_shader_parameter("paper_strength", 0.12)
	post_process_mat.set_shader_parameter("grain_strength", 0.015)
	post_process_mat.set_shader_parameter("vignette_strength", 0.18)
	post_process_mat.set_shader_parameter("ink_splash", 0.0)
	rect.material = post_process_mat
	layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _setup_audio() -> void:
	audio_mixer = AudioMixerScript.new()
	audio_mixer.name = "AudioMixer"
	add_child(audio_mixer)

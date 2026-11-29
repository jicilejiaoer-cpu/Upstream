extends SceneTree
## Headless verification suite for the shared multi-AI task infrastructure kit:
## task_theme.tres, FieldMeterStrip, FieldJournalDrawer, FieldHoldSealDock,
## FieldRoamController, FieldAudio, FieldPropKit, FieldNpcRig, and field_env presets.
## Run: godot --headless --path game --script res://tests/task_kit_test.gd

const THEME_PATH := "res://components/field_visit/task_theme.tres"
const METER_SCENE := "res://components/field_visit/meter_strip.tscn"
const TOP_ACTIONS_SCENE := "res://components/field_visit/top_right_actions.tscn"
const JOURNAL_SCENE := "res://components/field_visit/journal_drawer.tscn"
const SEAL_SCENE := "res://components/field_visit/hold_seal_dock.tscn"
const FIELDWORKER_SCENE := "res://characters/fieldworker/fieldworker.tscn"
const INTERACTION_HUD_SCENE := "res://components/field_visit/interaction_hud.tscn"
const DIALOGUE_SCENE := "res://components/field_dialogue/dialogue_overlay.tscn"
const CHEN_GLB := "res://tasks/chen_accounts/assets/chen_elder.glb"
const ENV_SCENES := [
	"res://components/field_env/env_daylight_spring.tscn",
	"res://components/field_env/env_rainy_night.tscn",
	"res://components/field_env/env_summer_dusk.tscn",
]

var failures := PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)


func _run() -> void:
	var prefs := root.get_node_or_null("EntryPreferences")
	if prefs:
		prefs.reduced_motion = true

	var host := Node3D.new()
	host.name = "KitTestHost"
	root.add_child(host)

	var hud_layer := CanvasLayer.new()
	host.add_child(hud_layer)
	var hud := Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_layer.add_child(hud)

	_test_theme()
	await _test_meter_and_journal(hud)
	await _test_hold_seal_dock(hud)
	await _test_roam_controller(host, hud)
	_test_audio_and_prop_kit(host)
	_test_env_presets(host)
	_test_npc_rig(host)

	host.queue_free()
	for _i in 4:
		await physics_frame

	for f in failures:
		push_error(f)
	if failures.is_empty():
		print("PASS: shared task kit (theme, meter strip, journal drawer, hold seal dock, roam controller, audio, prop kit, NPC rig, env presets)")
	quit(0 if failures.is_empty() else 1)


func _test_theme() -> void:
	var theme := load(THEME_PATH) as Theme
	_check(theme != null, "task_theme.tres loads cleanly")
	if theme == null:
		return
	_check(theme.get_stylebox("panel", "MeterStrip") != null, "task_theme defines MeterStrip stylebox")
	_check(theme.get_stylebox("panel", "SealDock") != null, "task_theme defines SealDock stylebox")
	_check(theme.get_stylebox("normal", "SealButton") != null, "task_theme defines SealButton stylebox")
	_check(theme.get_stylebox("normal", "PaperTab") != null, "task_theme defines PaperTab stylebox")
	_check(theme.get_stylebox("normal", "WorldPin") != null, "task_theme defines WorldPin stylebox")
	_check(theme.get_stylebox("normal", "WorldPinPrimary") != null, "task_theme defines WorldPinPrimary stylebox")
	var visit_theme := load("res://components/field_visit/field_visit_theme.tres") as Theme
	var map_theme := load("res://scenes/ui/chapter_map_theme.tres") as Theme
	var shared_font := load("res://components/field_visit/qingshan_serif.tres") as Font
	_check(shared_font != null and theme.default_font == shared_font and visit_theme.default_font == shared_font and map_theme.default_font == shared_font,
		"task_theme, field_visit_theme and chapter_map_theme share qingshan_serif.tres")


func _test_meter_and_journal(hud: Control) -> void:
	var meter := (load(METER_SCENE) as PackedScene).instantiate() as FieldMeterStrip
	var top_actions := (load(TOP_ACTIONS_SCENE) as PackedScene).instantiate() as FieldTopRightActions
	var journal := (load(JOURNAL_SCENE) as PackedScene).instantiate() as FieldJournalDrawer
	hud.add_child(meter)
	hud.add_child(top_actions)
	hud.add_child(journal)
	await process_frame

	meter.set_standard_readings({"clarity": 20, "warmth": -1, "tokens": 0, "vetoes": 0})
	var txt1 := meter.summary_text()
	_check("水质 20／Ⅳ 类" in txt1 and "烟火 待访" in txt1 and "筹码 0" in txt1 and "否决印" not in txt1,
		"FieldMeterStrip formats initial unvisited readings (%s)" % txt1)

	meter.set_standard_readings({"clarity": 52, "warmth": 35, "tokens": 33, "vetoes": 2}, "已归档")
	var txt2 := meter.summary_text()
	_check("水质 52／Ⅲ 类" in txt2 and "烟火 35" in txt2 and "筹码 33" in txt2 and "否决印 2 次" in txt2 and "已归档" in txt2,
		"FieldMeterStrip formats active readings with vetoes and extra tag (%s)" % txt2)
	meter.set_standard_readings({"clarity": 80, "warmth": 70, "tokens": 20, "vetoes": 0, "spring": true})
	_check("否决印 0 次" in meter.summary_text(), "FieldMeterStrip keeps veto reading visible after spring opens")
	_check(FieldMeterStrip.water_class(75) == "Ⅱ 类" and FieldMeterStrip.water_class(90) == "Ⅰ 类",
		"FieldMeterStrip water_class thresholds match IV/III/II/I tiers")

	journal.bind_top_actions(top_actions)
	_check(not journal.visible, "FieldJournalDrawer starts collapsed")
	journal.set_header("善水公账", "1 / 2")
	journal.set_steps([
		{"done": true, "text": "核验核算账页"},
		{"done": false, "text": "长按加盖启封印"},
	])
	journal.set_footer_note("老陈已签名")
	var clicked_shortcuts: Array[String] = []
	journal.shortcut_pressed.connect(func(sid: String) -> void: clicked_shortcuts.append(sid))
	journal.set_shortcuts([{"id": "desk", "label": "公账案"}, {"id": "gate", "label": "礼堂门"}])

	top_actions.set_journal_open(true)
	await process_frame
	_check(journal.visible, "FieldJournalDrawer opens when FieldTopRightActions toggles open")
	var btn := journal.shortcut_button("desk")
	_check(btn != null and btn.text == "公账案", "FieldJournalDrawer builds shortcut buttons")
	if btn:
		btn.pressed.emit()
	_check(clicked_shortcuts == ["desk"], "FieldJournalDrawer emits shortcut_pressed")

	# Long chronicle steps must scroll cleanly inside 960x600 without overflowing.
	var many_steps: Array = []
	for i in 12:
		many_steps.append({"done": i < 8, "text": "青山十年纪事第 %d 条：上下游五村共护一条清溪。" % [i + 1]})
	journal.set_steps(many_steps)
	journal.set_footer_note("长文手记测试：从龙坞库岸到黄湖五村，每一步均留纸质归档与村图水墨回响。")
	for vp_size in [Vector2i(1280, 800), Vector2i(960, 600)]:
		root.size = vp_size
		await process_frame
		await process_frame
		_check(root.get_visible_rect().encloses(meter.get_global_rect()), "MeterStrip stays inside %s" % [vp_size])
		_check(root.get_visible_rect().encloses(journal.get_global_rect()), "JournalDrawer stays inside %s even with long chronicle" % [vp_size])

	top_actions.set_journal_open(false)
	await process_frame
	_check(not journal.visible, "FieldJournalDrawer hides when toggled closed")


func _test_hold_seal_dock(hud: Control) -> void:
	var dlg := (load(DIALOGUE_SCENE) as PackedScene).instantiate() as FieldDialogueOverlay
	var dock := (load(SEAL_SCENE) as PackedScene).instantiate() as FieldHoldSealDock
	hud.add_child(dlg)
	hud.add_child(dock)
	await process_frame

	dock.visible = true
	dock.hold_duration = 0.2
	dock.configure(true, "长按落印")

	var cancelled: Array[int] = []
	var completed := [false]
	dock.hold_cancelled.connect(func(c: int) -> void: cancelled.append(c))
	dock.hold_completed.connect(func() -> void: completed[0] = true)

	# Early release cancels and increments counter.
	_check(dock.start_hold(&"button") and dock.holding, "HoldSealDock starts holding")
	dock._process(0.05)
	dock.end_hold(&"button")
	_check(not dock.holding and cancelled == [1] and dock.early_release_count == 1 and not completed[0],
		"HoldSealDock cancels cleanly on early release")

	# Window focus loss safely resets without counting as user error.
	_check(dock.start_hold(&"button"), "HoldSealDock restarts cleanly")
	dock._process(0.08)
	dock.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not dock.holding and is_zero_approx(dock.hold_progress) and cancelled == [1],
		"HoldSealDock resets safely on window focus loss")

	# Full hold completes cleanly.
	_check(dock.start_hold(&"keyboard"), "HoldSealDock supports keyboard hold")
	dock._process(0.12)
	_check(dock.holding and not completed[0], "HoldSealDock tracks mid-hold progress")
	dock._process(0.12)
	_check(not dock.holding and completed[0], "HoldSealDock emits hold_completed at 100%")

	# Auto-avoidance against a sibling FieldDialogueOverlay with 2 choices on both 1280x800 and 960x600.
	dlg.show_beat(
		"镇长",
		"长按空格盖下五村共治印。",
		[{"id": "look", "label": "再看流域沙盘"}, {"id": "back", "label": "退一步"}],
		{"capture_confirm_keys": false, "choices_bottom": 145.0, "instant": true}
	)
	for vp_size in [Vector2i(1280, 800), Vector2i(960, 600)]:
		root.size = vp_size
		await process_frame
		await process_frame
		_check(root.get_visible_rect().encloses(dock.get_global_rect()), "HoldSealDock fits inside %s" % [vp_size])
		_check(not dock.get_global_rect().intersects(dlg.choice_box.get_global_rect()),
			"HoldSealDock avoids overlapping sibling FieldDialogueOverlay choices at %s" % [vp_size])
	dlg.hide_dialogue()
	dock.visible = false
	dlg.queue_free()
	dock.queue_free()


func _test_roam_controller(host: Node3D, hud: Control) -> void:
	var pins := Control.new()
	pins.set_anchors_preset(Control.PRESET_FULL_RECT)
	pins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(pins)

	var targets := Node3D.new()
	host.add_child(targets)
	var cam := Camera3D.new()
	host.add_child(cam)
	var player := (load(FIELDWORKER_SCENE) as PackedScene).instantiate() as Fieldworker
	host.add_child(player)
	var ihud := (load(INTERACTION_HUD_SCENE) as PackedScene).instantiate() as FieldInteractionHUD
	hud.add_child(ihud)
	var dlg := (load(DIALOGUE_SCENE) as PackedScene).instantiate() as FieldDialogueOverlay
	hud.add_child(dlg)
	var roam := FieldRoamController.new()
	host.add_child(roam)
	await process_frame

	var height_fn := func(_x: float, _z: float) -> float: return 0.0
	var walkable_fn := func(x: float, z: float) -> bool: return absf(x) <= 5.0 and absf(z) <= 5.0
	roam.setup(player, cam, pins, targets, height_fn, walkable_fn, Rect2i(-10, -10, 20, 20), 0.5, ihud, dlg)
	_check(not ihud.show_aim_marker, "FieldRoamController disables duplicate Aim marker when WorldPins are active")
	_check(ihud.active, "FieldInteractionHUD starts active while roaming with dialogue closed")
	dlg.show_beat("记账员", "测试对话避让")
	await process_frame
	_check(not ihud.active, "FieldRoamController automatically suppresses FieldInteractionHUD when DialogueOverlay opens")
	roam.update_world_pins()
	_check(not pins.visible, "FieldRoamController hides WorldPins while DialogueOverlay is open")
	dlg.hide_dialogue()
	await process_frame
	_check(ihud.active, "FieldRoamController restores FieldInteractionHUD when DialogueOverlay closes during roam")
	roam.teleport(Vector2(0.0, 2.0), 0.0)
	roam.register_hotspot("desk", Vector3(0.0, 0.9, -1.0), Vector2(0.0, 0.4), "公账案", {
		"primary": true,
		"focus_eye": Vector3(0.0, 1.9, 1.6),
		"focus_look": Vector3(0.0, 0.8, -1.0),
		"focus_fov": 42.0,
	})
	roam.register_hotspot("gate", Vector3(2.0, 1.0, 0.0), Vector2(1.2, 0.0), "礼堂门")

	var arrived: Array[String] = []
	roam.hotspot_arrived.connect(func(hid: String) -> void: arrived.append(hid))

	_check(roam.plan_walk(Vector2(1.5, 1.0)), "FieldRoamController plans valid AStarGrid2D walk route")
	roam.invalidate_nav_grid()
	_check(roam.plan_walk(Vector2(1.0, 0.5)), "FieldRoamController replans cleanly after invalidate_nav_grid")
	_check(not roam.plan_walk(Vector2(99.0, 99.0)), "FieldRoamController rejects out-of-bounds walk target")

	# Narrow aspect ratio pulls camera back cleanly.
	root.size = Vector2i(1280, 800)
	await process_frame
	roam.update_camera(1.0)
	var wide_dist := cam.global_position.distance_to(player.global_position)
	root.size = Vector2i(960, 600)
	await process_frame
	roam.update_camera(1.0)
	var narrow_dist := cam.global_position.distance_to(player.global_position)
	_check(narrow_dist >= wide_dist - 0.05, "FieldRoamController preserves framing on narrow viewports")

	roam.open_focus_direct("desk")
	_check(not roam.roaming and roam.active_focus == "desk" and not player.visible and arrived == ["desk"],
		"FieldRoamController enters close-up focus, hides fieldworker, and emits hotspot_arrived")
	roam.exit_focus()
	_check(roam.roaming and roam.active_focus.is_empty() and player.visible,
		"FieldRoamController exits focus and restores roaming fieldworker")


func _test_audio_and_prop_kit(host: Node3D) -> void:
	_check(FieldAudio.is_headless(), "FieldAudio detects headless mode")
	var player := FieldAudio.make_player(host, FieldAudio.SFX_STAMP, FieldAudio.SFX_DB, "TestStamp")
	_check(player != null and player.stream != null and is_equal_approx(player.volume_db, FieldAudio.SFX_DB),
		"FieldAudio loads shared SFX stream at standard loudness")
	FieldAudio.play_sfx(player)
	_check(not player.playing, "FieldAudio stays silent in headless tests")

	var plaster := FieldPropKit.qingshan_pbr("plaster")
	_check(plaster != null and plaster.albedo_texture != null and plaster.normal_enabled,
		"FieldPropKit loads shared Qingshan plaster PBR with normal map")
	var paper := FieldPropKit.paper_mat(null)
	_check(paper.roughness >= 0.95 and is_zero_approx(paper.metallic_specular),
		"FieldPropKit paper_mat enforces matte non-gloss paper surface")
	var ring := FieldPropKit.ring_mesh(0.2, 0.3, paper)
	_check(ring.mesh != null and ring.mesh.get_surface_count() == 1, "FieldPropKit builds 3D indicator ring")
	FieldPropKit.update_progress_ring(ring, 0.0)
	_check(not ring.visible, "FieldPropKit hides progress ring at 0%")
	FieldPropKit.update_progress_ring(ring, 0.65)
	_check(ring.visible and ring.mesh.get_surface_count() == 1, "FieldPropKit draws partial progress ring")
	ring.free()


func _test_env_presets(host: Node3D) -> void:
	for path in ENV_SCENES:
		var env_root := (load(path) as PackedScene).instantiate() as Node3D
		host.add_child(env_root)
		var we := env_root.find_child("WorldEnvironment", true, false) as WorldEnvironment
		var lights := env_root.find_children("*", "DirectionalLight3D", true, false)
		_check(we != null and we.environment != null and we.environment.tonemap_mode == Environment.TONE_MAPPER_LINEAR,
			"%s has WorldEnvironment with linear tonemap (gl_compatibility safe)" % path.get_file())
		_check(not lights.is_empty(), "%s includes primary DirectionalLight3D" % path.get_file())
		env_root.queue_free()


func _test_npc_rig(host: Node3D) -> void:
	var chen := (load(CHEN_GLB) as PackedScene).instantiate() as Node3D
	host.add_child(chen)
	var rig := FieldNpcRig.new(chen, &"seated_worried")
	_check(rig.player() != null and rig.has_pose(&"seated_worried") and rig.has_pose(&"seated_relieved"),
		"FieldNpcRig binds Blender NLA clips on MakeHuman NPC")
	_check(rig.set_pose(&"seated_relieved") and rig.pose == &"seated_relieved" and is_zero_approx(rig.player().speed_scale),
		"FieldNpcRig switches pose and holds still frame under reduced_motion")
	chen.queue_free()

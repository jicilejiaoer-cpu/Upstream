extends SceneTree
## Regression test for the shared Chinese ink-wash FieldDialogueOverlay component.
## Run: godot --headless --path game --script res://tests/field_dialogue_test.gd

const OVERLAY_SCENE := preload("res://components/field_dialogue/dialogue_overlay.tscn")

var failures := PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)


func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		root.push_input(ev, true)
	await process_frame
	await process_frame


func _run() -> void:
	root.size = Vector2i(1280, 800)
	var prefs = root.get_node("EntryPreferences")
	var scratch := DirAccess.create_temp("upstream-field-dialogue-test")
	prefs.save_path = scratch.get_current_dir().path_join("prefs.json")

	var layer := CanvasLayer.new()
	root.add_child(layer)
	var overlay: FieldDialogueOverlay = OVERLAY_SCENE.instantiate()
	layer.add_child(overlay)
	await process_frame

	var picked: Array[String] = []
	var advanced := [0]
	overlay.choice_selected.connect(func(id: String) -> void: picked.append(id))
	overlay.advance_requested.connect(func() -> void: advanced[0] += 1)

	# 1. Typewriter reveal when reduced_motion is false; F completes typing before selecting
	prefs.reduced_motion = false
	overlay.show_beat(
		"人中龙",
		"山泉不骗人。上游竹林里洒了什么、留了什么，一口茶便能尝出清浊。",
		[
			{"id": "locked", "label": "暂不可选", "disabled": true},
			{"id": "hand", "label": "你的手"},
			{"id": "stream", "label": "顺着水声往上看？"},
		],
		{"hint": "按 W/S 切换选项，按 F 确认"}
	)
	await process_frame
	_check(overlay.is_open(), "show_beat opens the overlay")
	_check(overlay.speaker_text() == "人中龙", "Speaker nameplate displays speaker text")
	_check(overlay.is_typing(), "Typewriter starts revealing when reduced_motion is false")
	_check(overlay.active_choice_id() == "hand", "First enabled choice is selected while skipping disabled choice")

	await _key(KEY_F)
	_check(not overlay.is_typing() and picked.is_empty(), "First F press completes typing without prematurely selecting choice")

	# 2. Keyboard navigation skips disabled items and wraps smoothly
	await _key(KEY_S)
	_check(overlay.active_choice_id() == "stream", "S moves active choice down")
	await _key(KEY_S)
	_check(overlay.active_choice_id() == "hand", "S wraps back to first enabled choice, skipping disabled item")
	await _key(KEY_UP)
	_check(overlay.active_choice_id() == "stream", "Up arrow wraps backward to last enabled choice")
	await _key(KEY_F)
	_check(picked == ["stream"], "F triggers the active floating choice")
	_check(not overlay.trigger_choice("locked"), "Disabled choice cannot be triggered")

	# 3. Minimal mode (黑神话式) hides speaker plate; instant reveal under reduced_motion
	prefs.reduced_motion = true
	overlay.show_beat("老陈", "茶刚滚，趁热喝罢。", [], {"minimal": true, "show_continue": true})
	await process_frame
	_check(not overlay.is_typing(), "reduced_motion displays full text immediately")
	_check(not overlay.speaker_plate.visible, "Minimal mode hides speaker nameplate")
	_check(overlay.continue_cue.visible, "Continue cue appears when no choices block advancement")

	await _key(KEY_F)
	_check(advanced[0] == 1, "F emits advance_requested when no choices are present")

	overlay.set_minimal_mode(false)
	_check(overlay.speaker_plate.visible, "Restoring 燕云式 brings back speaker nameplate")

	# 4. Passive subtitle mode (no choices, show_continue=false) must NOT swallow Enter/Space
	overlay.show_beat("老陈", "两笔账分清了再落印。", [], {"show_continue": false, "instant": true})
	await process_frame
	_check(not overlay.continue_cue.visible and overlay.is_open(), "Passive subtitle hides continue cue")
	await _key(KEY_ENTER)
	_check(advanced[0] == 1, "Passive subtitle ignores Enter instead of emitting advance_requested")

	# 5. capture_confirm_keys=false releases Space/Enter for HoldSealDock while keeping [F] working for choices
	picked.clear()
	overlay.show_beat(
		"镇长",
		"长按空格落印，或按 F 返回看图。",
		[{"id": "look", "label": "再看沙盘"}, {"id": "back", "label": "退一步"}],
		{"capture_confirm_keys": false, "instant": true}
	)
	await process_frame
	await _key(KEY_SPACE)
	await _key(KEY_ENTER)
	_check(picked.is_empty(), "capture_confirm_keys=false leaves Space/Enter free for HoldSealDock")
	await _key(KEY_F)
	_check(picked == ["look"], "KEY_F still triggers the active choice when capture_confirm_keys=false")

	# 6. Responsive subtitle width fits cleanly inside 960x600 narrow viewport
	root.size = Vector2i(960, 600)
	await process_frame
	_check(overlay.subtitle_label.custom_minimum_size.x <= 864.0 and root.get_visible_rect().encloses(overlay.subtitle_label.get_global_rect()),
		"SubtitleText adapts cleanly to 960x600 width")
	root.size = Vector2i(1280, 800)

	overlay.hide_dialogue()
	_check(not overlay.is_open(), "hide_dialogue closes overlay cleanly")

	layer.queue_free()
	await process_frame
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS: shared FieldDialogueOverlay typewriter, ink choices, keyboard navigation, minimal mode and continue cue")
	quit(0 if failures.is_empty() else 1)

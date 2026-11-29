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


func _touch(point: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = root.get_final_transform() * point
		event.pressed = down
		root.push_input(event)
	await process_frame


func _swipe_up(area: Rect2) -> void:
	var start := Vector2(area.get_center().x, area.end.y - 10.0)
	var end := Vector2(start.x, area.position.y + 10.0)
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.position = root.get_final_transform() * start
	touch.pressed = true
	root.push_input(touch)
	var previous := touch.position
	for i in range(1, 7):
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = root.get_final_transform() * start.lerp(end, i / 6.0)
		drag.relative = drag.position - previous
		previous = drag.position
		root.push_input(drag)
		await process_frame
	var release := InputEventScreenTouch.new()
	release.index = 0
	release.position = previous
	release.pressed = false
	root.push_input(release)
	await process_frame


func _six_choices(overlay: FieldDialogueOverlay, picked: Array[String]) -> void:
	var choices := []
	for i in 6:
		choices.append({"id": str(i), "label": "复核第 %d 项分账" % (i + 1)})
	overlay.show_beat("丽萍", "十份收入都记在木牌上，分好了再签。", choices, {"instant": true, "hint": "选一项查看"})
	for frame in 3:
		await process_frame
	var scroll := overlay.get_node_or_null("%ChoiceScroll") as ScrollContainer
	if scroll == null:
		_check(false, "The choice list needs a bounded scrolling viewport")
		return
	var visible_rows := root.get_visible_rect().intersection(scroll.get_global_rect())
	var previous := Rect2()
	# Resizing a native window can place the OS cursor over any choice.
	# Move to the first row before exercising both keyboard wrap directions.
	var hover := InputEventMouseMotion.new()
	hover.position = root.get_final_transform() * overlay.choice_item("0").get_global_rect().get_center()
	root.push_input(hover)
	await process_frame
	await _key(KEY_UP)
	_check(overlay.active_choice_id() == "5", "Keyboard can focus the last row from the first")
	await _key(KEY_S)
	_check(overlay.active_choice_id() == "0", "Keyboard wraps forward from the last row")
	picked.clear()
	for i in choices.size():
		var row := overlay.choice_item(str(i))
		var rect := row.get_global_rect()
		_check(visible_rows.grow(1.0).encloses(rect), "All six ordinary rows fit, including option " + str(i))
		_check(not previous.intersects(rect) and not overlay.subtitle_label.get_global_rect().intersects(rect),
				"Option %d stays separate from its neighbors and the subtitle" % i)
		previous = rect
		await _touch(rect.get_center())
		_check(picked.size() == i + 1 and picked.back() == str(i), "One tap selects exactly option " + str(i))


func _overflow_choices(overlay: FieldDialogueOverlay, picked: Array[String]) -> void:
	var long_option := "把手艺人的工时和铜丝的成本分别记清，再给护林员留一份。".repeat(3)
	var full_text := "从旧账本里逐笔核对，最后一笔也要让大家看见。".repeat(18)
	var choices := []
	for i in 12:
		choices.append({"id": str(i), "label": "回到账本" if i == 0 else long_option})
	overlay.show_beat("阿芬", full_text, choices, {"instant": true})
	for frame in 3:
		await process_frame
	var scroll := overlay.get_node_or_null("%ChoiceScroll") as ScrollContainer
	if scroll == null:
		return
	var bar := scroll.get_v_scroll_bar()
	_check(bar.max_value > bar.page and overlay.choice_item("1").size.y > overlay.choice_item("0").size.y,
			"Long option text wraps and a list taller than its viewport provides scrolling")
	var subtitle := overlay.get_node("%SubtitleScroll") as ScrollContainer
	var text_bar := subtitle.get_v_scroll_bar()
	_check(text_bar.max_value > text_bar.page and not subtitle.get_global_rect().intersects(scroll.get_global_rect()),
			"Long subtitles have their own reading area outside the choices")
	var previous_offset := -1
	while subtitle.scroll_vertical > previous_offset and subtitle.scroll_vertical < text_bar.max_value - text_bar.page - 1.0:
		previous_offset = subtitle.scroll_vertical
		var wheel := InputEventMouseButton.new()
		wheel.position = root.get_final_transform() * subtitle.get_global_rect().get_center()
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		wheel.pressed = true
		root.push_input(wheel)
		await process_frame
	_check(subtitle.scroll_vertical > 0 and overlay.subtitle_label.get_global_rect().end.y <= subtitle.get_global_rect().end.y + 1.0,
			"Scrolling the subtitle reveals the final line without leaving the conversation at %s" % root.get_visible_rect().size)
	picked.clear()
	await _swipe_up(scroll.get_global_rect())
	_check(scroll.scroll_vertical > 0 and picked.is_empty(), "Swiping the overflowing choices scrolls without selecting the row under the finger")
	for i in range(1, choices.size()):
		await _key(KEY_S)
		var row := overlay.choice_item(str(i))
		_check(overlay.active_choice_id() == str(i) and scroll.get_global_rect().grow(1.0).encloses(row.get_global_rect()),
				"Keyboard scrolling keeps the entire active option readable at row " + str(i))
	picked.clear()
	await _touch(overlay.choice_item("11").get_global_rect().get_center())
	_check(picked == ["11"], "The final long option is touchable after scrolling")
	await _key(KEY_H)
	var history := overlay.get_history()
	_check(overlay.is_history_open() and history.any(func(line: Dictionary) -> bool: return line.text == full_text),
			"The player's dialogue history includes the complete long subtitle")
	await _key(KEY_ESCAPE)


func _responsive_options(overlay: FieldDialogueOverlay, picked: Array[String]) -> void:
	var original_scale := root.content_scale_size
	# The standard desktop stretches 1280 logical units into a physical 960 px window.
	# Also exercise a distinct logical 960 px layout as used by smaller canvases.
	for pair in [[960, 1280], [960, 960], [1280, 1280]]:
		var physical := Vector2i(pair[0], pair[0] * 5 / 8)
		var logical := Vector2i(pair[1], pair[1] * 5 / 8)
		root.content_scale_size = logical
		root.size = physical
		for frame in 3:
			await process_frame
		_check(root.get_visible_rect().size.is_equal_approx(Vector2(logical)), "Exercise the requested logical canvas")
		if DisplayServer.get_name() != "headless":
			_check(DisplayServer.window_get_size() == physical, "Exercise the requested physical window size")
		await _six_choices(overlay, picked)
		await _overflow_choices(overlay, picked)
	root.content_scale_size = original_scale
	root.size = Vector2i(1280, 800)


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

	await _responsive_options(overlay, picked)

	overlay.hide_dialogue()
	_check(not overlay.is_open(), "hide_dialogue closes overlay cleanly")

	if DisplayServer.get_name() != "headless":
		# Let the final confirmation chime finish before tearing the window down.
		await create_timer(0.6).timeout
	layer.queue_free()
	await process_frame
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS: shared FieldDialogueOverlay typewriter, ink choices, keyboard navigation, minimal mode and continue cue")
	quit(0 if failures.is_empty() else 1)

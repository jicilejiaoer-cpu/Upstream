extends SceneTree
## Regression test for the shared A1 FieldTopRightActions HUD component.
## Run: godot --headless --path game --script res://tests/top_right_actions_test.gd

const TOP_ACTIONS_SCENE := preload("res://components/field_visit/top_right_actions.tscn")

var failures := PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)


func _run() -> void:
	root.size = Vector2i(1280, 800)
	var prefs = root.get_node("EntryPreferences")
	var scratch := DirAccess.create_temp("upstream-top-right-actions-test")
	prefs.save_path = scratch.get_current_dir().path_join("prefs.json")
	prefs.reduced_motion = true

	var layer := CanvasLayer.new()
	root.add_child(layer)
	var bar: FieldTopRightActions = TOP_ACTIONS_SCENE.instantiate()
	layer.add_child(bar)
	await process_frame

	var toggled_events: Array[bool] = []
	var map_clicks := [0]
	bar.journal_toggled.connect(func(open: bool) -> void: toggled_events.append(open))
	bar.map_requested.connect(func() -> void: map_clicks[0] += 1)

	# 1. Default icons, captions, and tooltips
	_check(bar.journal_button.icon_texture != null, "Journal button loads miniature Upstream hardcover icon")
	_check(bar.map_button.icon_texture != null, "Map button loads folded Jiangnan village map icon")
	_check(bar.journal_button.display_caption() == "手记", "Default journal caption is 手记")
	_check(bar.map_button.display_caption() == "村图", "Default map caption is 村图")
	_check(bar.journal_button.toggle_mode and not bar.is_journal_open(), "Journal button starts toggled off")

	# 2. Toggling journal emits journal_toggled and flips caption/tooltip
	bar.set_journal_open(true)
	await process_frame
	_check(bar.is_journal_open() and toggled_events == [true], "Opening journal updates state and emits journal_toggled(true)")
	_check(bar.journal_button.display_caption() == "收起", "Active journal caption switches to 收起")
	_check("收起" in bar.journal_button.tooltip_text, "Active journal tooltip reflects open state")

	bar.set_journal_open(false)
	await process_frame
	_check(not bar.is_journal_open() and toggled_events == [true, false], "Closing journal emits journal_toggled(false)")
	_check(bar.journal_button.display_caption() == "手记", "Closed journal caption restores to 手记")

	# 3. Map return button keeps compact micro-caption while preserving full entry.back tooltip
	bar.set_map_back_text("回到村图")
	_check(bar.map_button.display_caption() == "村图" and bar.map_button.tooltip_text == "回到村图", "Long back label keeps compact 村图 caption and sets full tooltip")
	bar.set_map_back_text("返回")
	_check(bar.map_button.display_caption() == "返回" and bar.map_button.tooltip_text == "返回", "Short 2-char back label updates compact caption directly")
	bar.map_button.pressed.emit()
	_check(map_clicks[0] == 1, "Pressing map button emits map_requested")

	# 4. Visibility toggles allow scenes without a journal drawer to show only the map icon
	bar.show_journal = false
	_check(not bar.journal_button.visible and bar.map_button.visible, "show_journal=false hides journal button while keeping map button")
	bar.show_journal = true
	bar.show_map = false
	_check(bar.journal_button.visible and not bar.map_button.visible, "show_map=false hides map button independently")

	layer.queue_free()
	await process_frame
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS: shared FieldTopRightActions A1 book/map icons, toggle state, captions, tooltips and visibility")
	quit(0 if failures.is_empty() else 1)

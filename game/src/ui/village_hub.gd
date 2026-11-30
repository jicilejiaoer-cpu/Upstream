extends Control
## A fresh launch starts at the book. Returning from a visit opens the same map.

enum Page { COVER, TURNING, MAP }

const HUB := "res://scenes/ui/village_hub.tscn"
const WebStart = preload("res://src/ui/field_web_start.gd")
const VILLAGE_WORLD := "res://scenes/world/qingshan_village.tscn"
const SceneCurtain = preload("res://src/ui/scene_curtain.gd")
const ECHO_SECONDS := 1.5
static var _explore_launch_consumed := false
static var _returning_from_visit := false
static var _known_pin_ids: PackedStringArray = PackedStringArray()
static var _has_known_pins := false

var page := Page.COVER
var _explore_request := 0
var _explore_loading := false
var _crossing_to_village := false
var _reveal: Tween
var _echo: Tween
var _resume_after_turn := false
var _offer_first_visit := false
var _came_from_task := false
var _previous_aspect: Window.ContentScaleAspect
var _uses_full_window := false
var _volume_copy: Dictionary

var book: Control
@onready var panorama = $Panorama
@onready var records = $FieldRecords
@onready var task_card = $TaskCard
@onready var developer_panel = $DeveloperPanel
@onready var prompt = $RestartPrompt
@onready var volume_panel = $VolumePanel
@onready var volume_button: Button = $VolumeButton
@onready var menu = $FieldMenu
@onready var arrival = $Arrival


static func return_to_map(tree: SceneTree) -> void:
	_returning_from_visit = true
	if tree.change_scene_to_file(HUB) != OK:
		_returning_from_visit = false


func _ready() -> void:
	# Let the atlas use all of a wide or tall window. Legacy village scenes retain
	# their own viewport framing when the player leaves the atlas.
	_previous_aspect = get_window().content_scale_aspect
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	_uses_full_window = true
	var copy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/book_progress.json"))
	$SaveNotice.text = copy.unsaved
	if not (OS.has_feature("web") or WebStart.uses_light_desk):
		_mount_desktop_book(copy)
	OrientalSfxSuite.attach_scene(self)
	panorama.chosen.connect(activate_item)
	records.dismissed.connect(_leave_records)
	records.navigate.connect(activate_item)
	records.sample_updated.connect(_show_sample_step)
	task_card.enter_requested.connect(_enter_task)
	task_card.dismissed.connect(_leave_task_card)
	developer_panel.changed.connect(_show_developer_preview)
	developer_panel.dismissed.connect(_leave_developer)
	TaskLink.checkpoint_loaded.connect(_refresh_live_map)
	TaskLink.settled.connect(_play_feedback)
	menu.closed.connect(_return_to_archive)
	# A task scene that left through TaskLink lands on the open map, like an exhibit.
	var turn := WebStart.take_turn()
	if not TaskLink.take_return().is_empty() or turn == "return":
		_returning_from_visit = true
		_came_from_task = true
	if not _explore_launch_consumed and "--explore-village" in OS.get_cmdline_user_args():
		_explore_launch_consumed = true
		_display_map(false, false)
		_enter_exploration.call_deferred()
	elif not _returning_from_visit and WebStart.developer_requested():
		_display_map(false, false)
		activate_item("developer")
	elif _returning_from_visit or ProjectSettings.get_setting("field_records/start_on_map", false):
		_returning_from_visit = false
		_display_map(false)
	elif turn in ["open", "resume"]:
		_resume_after_turn = turn == "resume" and not OldVisit.last_site.is_empty()
		_display_map(false, not _resume_after_turn)
	else:
		_show_cover()

	if "--market-day" in OS.get_cmdline_user_args():
		_open_market_day.call_deferred()


func _mount_desktop_book(copy: Dictionary) -> void:
	# The Web desk is a separate scene. Its atlas never loads this 3D model.
	book = load("res://scenes/ui/field_book.tscn").instantiate()
	book.name = "Book"
	book.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(book)
	move_child(book, 0)
	book.open_requested.connect(activate_item.bind("book"))
	book.restart_requested.connect(activate_item.bind("restart"))
	book.registry_stamped.connect($Sound.stamp_paper)
	book.registry_leaf_turned.connect($Sound.turn_page)
	book.index_requested.connect(activate_item.bind("index"))
	book.opened.connect(func() -> void: _display_map(true, not _resume_after_turn))
	_volume_copy = copy.volumes
	volume_button.pressed.connect(activate_item.bind("volumes"))
	volume_panel.dismissed.connect(_leave_volumes)
	volume_panel.changed.connect(_volume_changed)
	prompt.configure(copy, book)
	prompt.cancelled.connect(_keep_journal)
	prompt.confirmed.connect(_restart_journal)


func _open_market_day() -> void:
	var ready := await TaskLink.prepare_village_resources()
	if not is_inside_tree():
		return
	if ready and get_tree().change_scene_to_file("res://scenes/main.tscn") == OK:
		return
	var retry := ConfirmationDialog.new()
	retry.dialog_text = "市集的村庄资料未能载入。"
	retry.ok_button_text = "重试"
	retry.cancel_button_text = "回到封面"
	add_child(retry)
	retry.confirmed.connect(_open_market_day)
	retry.visibility_changed.connect(func() -> void:
		if not retry.visible:
			retry.queue_free())
	retry.popup_centered()


func _show_cover() -> void:
	if book == null:
		page = Page.TURNING
		get_tree().change_scene_to_file.call_deferred(WebStart.DESK)
		return
	$Sound.set_cover_open(true)
	if _reveal:
		_reveal.kill()
	page = Page.COVER
	panorama.hide()
	$SaveNotice.hide()
	book.show()
	book.set_input_enabled(true)
	book.reset_cover()
	book.refresh_progress(OldVisit.has_opened, OldVisit.site_name(OldVisit.last_site), OldVisit.visited.size(), OldVisit.site_count(), OldVisit.last_site)
	book.link_cover_action(volume_button)
	_refresh_volume_button()
	volume_button.show()
	book.focus_default()
	var music := get_node_or_null("/root/FieldMusic")
	if music and music.has_method("set_context"):
		music.set_context("cover")


func _display_map(from_book: bool, mark_opened := true) -> void:
	$Sound.set_cover_open(false)
	volume_button.hide()
	# An automatic return to the village keeps the map inert throughout the turn.
	page = Page.TURNING if _resume_after_turn else Page.MAP
	# Read the bookmark before mark_opened records the first turn of the book.
	_offer_first_visit = (mark_opened and not OldVisit.has_opened and not _resume_after_turn
			and not _came_from_task and not EntryPreferences.first_visit_guide_dismissed
			and OldVisit.visited.is_empty() and OldVisit.last_site.is_empty() and panorama.has_fresh_campaign())
	$SaveNotice.visible = mark_opened and not OldVisit.mark_opened()
	panorama.modulate.a = 1.0
	panorama.show_map()
	if from_book and not EntryPreferences.reduced_motion:
		panorama.modulate.a = 0.0
		_reveal = create_tween().set_trans(Tween.TRANS_SINE)
		_reveal.tween_property(panorama, "modulate:a", 1.0, 0.25)
		_reveal.tween_callback(_finish_reveal)
	else:
		_finish_reveal()


func _finish_reveal() -> void:
	if book:
		book.hide()
	page = Page.MAP
	var music := get_node_or_null("/root/FieldMusic")
	if music and music.has_method("set_context"):
		music.set_context("map")
		music.sync_from_snapshot(TaskLink.display_snapshot())
	if not _came_from_task or not _has_known_pins:
		_known_pin_ids = panorama.visible_task_pin_ids()
		_has_known_pins = true
	if _resume_after_turn:
		_resume_after_turn = false
		var target: Dictionary = panorama.primary_entry()
		if String(target.get("mode", "")) == "next_task" and bool(target.get("last_task_completed", false)):
			_play_feedback()
			var next_id := String(target.get("task_id", ""))
			if not next_id.is_empty():
				panorama.focus_task_pin(next_id)
			panorama.focus_item("enter")
			WebStart.mark_drawn(panorama, "qingshan-map-ready")
		else:
			arrival.travel("", panorama.item_rect(OldVisit.last_site), _show_cover)
	else:
		_play_feedback()
		if _offer_first_visit:
			panorama.open_first_visit_guide()
		WebStart.mark_drawn(panorama, "qingshan-map-ready")
	_offer_first_visit = false


func _turn_book(resume: bool, from_register := false) -> void:
	volume_button.hide()
	page = Page.TURNING
	_resume_after_turn = resume
	if not from_register:
		$Sound.turn_page()
	book.play_open(EntryPreferences.reduced_motion)


func _refresh_volume_button() -> void:
	volume_button.text = _volume_copy.title
	for volume: Dictionary in TaskLink.volumes():
		if volume.active:
			volume_button.text = _volume_copy.cover % int(volume.id)
			break
	volume_button.accessibility_name = volume_button.text


func _turn_volume_page() -> void:
	if not FieldAudio.is_headless():
		$Sound.turn_page()


func _leave_volumes() -> void:
	_turn_volume_page()
	book.set_input_enabled(true)
	volume_button.show()
	volume_button.grab_focus()


func _volume_changed() -> void:
	if _echo:
		_echo.kill()
		_echo = null
	_has_known_pins = false
	_known_pin_ids.clear()
	_returning_from_visit = false
	_came_from_task = false
	_resume_after_turn = false
	panorama.reset_for_volume(TaskLink.display_snapshot())
	_turn_volume_page()
	_show_cover()
	volume_button.grab_focus()


func _keep_journal() -> void:
	volume_button.show()
	$Sound.turn_page()
	book.set_input_enabled(true)
	book.focus_restart()


func _restart_journal() -> void:
	if not prompt.visible:
		return
	if not OldVisit.start_new_journal():
		prompt.show_write_error()
		return
	prompt.finish()
	book.set_input_enabled(true)
	book.refresh_progress(OldVisit.has_opened, "", 0, OldVisit.site_count())
	_turn_book(false, true)


func activate_item(id: String) -> void:
	if _crossing_to_village or prompt.visible or volume_panel.visible or menu.visible or records.visible or task_card.visible or developer_panel.visible or arrival.busy:
		return
	if page == Page.COVER:
		if id == "book":
			_turn_book(not OldVisit.last_site.is_empty())
		elif id == "index" and OldVisit.has_opened:
			_turn_book(false)
		elif id == "volumes":
			_turn_volume_page()
			book.set_input_enabled(false)
			volume_button.hide()
			volume_panel.open()
		elif id == "restart" and OldVisit.has_opened:
			volume_button.hide()
			$Sound.turn_page()
			book.set_input_enabled(false)
			prompt.ask(OldVisit.site_name(OldVisit.last_site), OldVisit.visited.size(), OldVisit.site_count())
		return
	if page != Page.MAP:
		return
	if _explore_loading and id != "explore_village":
		_explore_request += 1
		_explore_loading = false
		panorama.show_exploration_progress(-1.0)
	if id == "first_visit_guide":
		panorama.open_first_visit_guide()
		return
	if panorama.first_visit_guide.visible:
		panorama.close_first_visit_guide()
	match id:
		"explore_village":
			_enter_exploration()
		"archive", "fund", "hearth", "water":
			$Sound.play_scroll_unfurl()
			records.open_page(id, TaskLink.snapshot())
			WebStart.mark_drawn(records, "qingshan-journal-open")
		"developer":
			$Sound.turn_page()
			panorama.set_sample_active(true)
			developer_panel.open_for(TaskLink.snapshot())
		"close":
			$Sound.turn_page()
			_show_cover()
		"journal":
			$Sound.turn_page()
			menu.open_journal()
		"settings":
			menu.open_settings()
		"enter":
			var target: Dictionary = panorama.primary_entry()
			var target_task := String(target.get("task_id", ""))
			if String(target.get("mode", "")) in ["next_task", "resume_task", "revisit_task"] and not target_task.is_empty():
				if SceneTransition.busy:
					return
				_known_pin_ids = panorama.visible_task_pin_ids()
				_has_known_pins = true
				$Sound.turn_page()
				SceneTransition.enter_task(target_task, HUB, "回到村图", func() -> void:
					var pin := TaskLink.map_pin(target_task)
					if not pin.is_empty():
						task_card.open_pin(pin)
						task_card.show_entry_error())
			else:
				$Sound.turn_page()
				arrival.travel("", panorama.item_rect(id))
		_:
			if id.begins_with("task:"):
				var task_id := id.trim_prefix("task:")
				var pin := TaskLink.map_pin(task_id)
				if not pin.is_empty():
					$Sound.play_jade_pin()
					task_card.open_pin(pin)
				return
			var origin: Rect2 = panorama.item_rect(id)
			if origin.has_area():
				$Sound.turn_page()
				arrival.travel(id, origin)


func _enter_exploration() -> void:
	if _explore_loading or _crossing_to_village or SceneTransition.busy:
		return
	_explore_loading = true
	_explore_request += 1
	var request := _explore_request
	$Sound.turn_page()
	_explore_progress(0.0, request)
	var ready := await TaskLink.prepare_exploration_resources(_explore_progress.bind(request))
	if request != _explore_request or not is_inside_tree():
		return
	_explore_loading = false
	if not ready or not ResourceLoader.exists(VILLAGE_WORLD):
		_explore_failed()
		return
	_crossing_to_village = true
	if EntryPreferences.reduced_motion or FieldAudio.is_headless():
		if get_tree().change_scene_to_file(VILLAGE_WORLD) != OK:
			_explore_failed()
		return
	var words: Dictionary = panorama.exploration_titles()
	SceneCurtain.transition_to_scene(get_tree(), VILLAGE_WORLD, words.place, words.title, words.subtitle,
			func() -> bool: return _crossing_to_village, _explore_failed)


func _explore_progress(progress: float, request: int) -> void:
	if request == _explore_request and _explore_loading and is_inside_tree():
		panorama.show_exploration_progress(progress)


func _explore_failed() -> void:
	_crossing_to_village = false
	panorama.show_exploration_progress(-1.0, true)
	panorama.focus_item("explore_village")


func _enter_task(task_id: String) -> void:
	if SceneTransition.busy or not task_card.start_entry():
		return
	_known_pin_ids = panorama.visible_task_pin_ids()
	_has_known_pins = true
	$Sound.turn_page()
	if not SceneTransition.enter_task(task_id, HUB, "回到村图", task_card.show_entry_error):
		task_card.show_entry_error()


func _leave_task_card(task_id: String) -> void:
	$Sound.turn_page()
	panorama.focus_item("task:" + task_id)
	_play_feedback()


func _refresh_live_map() -> void:
	_has_known_pins = false
	if page == Page.MAP and not developer_panel.visible and not records.sample_active:
		panorama.set_growth_snapshot(TaskLink.display_snapshot())
		_known_pin_ids = panorama.visible_task_pin_ids()
		_has_known_pins = true


## Show what tasks saved, one change at a time and in the order the rules wrote them.
func _play_feedback() -> void:
	if page != Page.MAP or _echo or developer_panel.visible or records.sample_active or task_card.visible:
		return
	var event := TaskLink.next_feedback()
	while not event.is_empty():
		if not TaskLink.acknowledge(event):
			return
		panorama.set_growth_snapshot(TaskLink.display_snapshot())
		if not EntryPreferences.reduced_motion and _react(event):
			$Sound.play_echo_chime()
			_echo = create_tween()
			_echo.tween_interval(ECHO_SECONDS)
			_echo.tween_callback(_end_echo)
			return
		event = TaskLink.next_feedback()
	_check_newly_unlocked_pins()


func _check_newly_unlocked_pins() -> void:
	if developer_panel.visible or records.sample_active:
		return
	var current: PackedStringArray = panorama.visible_task_pin_ids()
	if not _has_known_pins:
		_known_pin_ids = current
		_has_known_pins = true
		return
	var newly_unlocked: Array[String] = []
	for id: String in current:
		if id not in _known_pin_ids:
			newly_unlocked.append(id)
	_known_pin_ids = current
	_came_from_task = false
	if not newly_unlocked.is_empty():
		if DisplayServer.get_name() != "headless":
			$Sound.stamp_paper()
		panorama.celebrate_unlocked_pins(newly_unlocked)


func _end_echo() -> void:
	_echo = null
	panorama.clear_field_echo()
	_play_feedback()


## The map's reactions. A task reports what changed. Only this function decides
## what the paper shows for it. False means the change has no picture yet.
func _react(event: Dictionary) -> bool:
	match [event.group, event.key]:
		["progress", "clarity"], ["progress", "warmth"], ["progress", "tokens"]:
			panorama.show_field_echo(event.key, "")
		["progress", "nextRebate"]:
			var delta := int(event.after) - int(event.before)
			if delta == 0:
				return false
			panorama.show_field_echo("rebate", "回流 %+d" % delta)
		["node", "level"] when event.id == "bamboo":
			panorama.show_field_echo("level", "")
		["cue", "five_villages_signed"]:
			panorama.show_field_echo("river_pact", "")
		["cue", "fireflies_returned"]:
			panorama.show_field_echo("firefly_creek", "")
		["cue", "new_villagers_settled"]:
			panorama.show_field_echo("night_school", "")
		["cue", "ecological_veto_stamped"]:
			panorama.show_field_echo("veto_seal", "")
		["cue", "neighbor_pact_hung"]:
			var payout := int(event.after.get("tokens", 10)) if event.after is Dictionary else 10
			panorama.show_field_echo("fund_return", "+%d 枚" % payout)
		["cue", "craft_market_opened"]:
			panorama.show_field_echo("market_lantern", "")
		["cue", "nature_school_opened"]:
			panorama.show_field_echo("school_bell", "")
		["cue", "shanshui_funded"]:
			var amount := int(event.after.get("tokens", 33)) if event.after is Dictionary else 33
			panorama.show_field_echo("hall_fund", "+%d 枚" % amount)
		["cue", "chen_accounts_settled"]:
			panorama.show_field_echo("ledger_hearth", "")
		["cue", "sample_filed"]:
			panorama.show_field_echo("sample_mark", "")
		["cue", "charter_sealed"]:
			panorama.show_field_echo("camphor_seal", "")
		["cue", "pesticide_banned"]:
			panorama.show_field_echo("slope_ban", "")
		["cue", "library_beam_raised"]:
			panorama.show_field_echo("hall_beam", "")
		_:
			return false
	return true


func _show_developer_preview(snapshot: Dictionary) -> void:
	panorama.set_growth_snapshot(snapshot, true)
	var music := get_node_or_null("/root/FieldMusic")
	if music and music.has_method("sync_from_snapshot"):
		music.sync_from_snapshot(snapshot, true)


func _leave_developer() -> void:
	panorama.set_sample_active(false)
	panorama.clear_field_echo()
	panorama.set_growth_snapshot(TaskLink.display_snapshot())
	var music := get_node_or_null("/root/FieldMusic")
	if music and music.has_method("clear_preview"):
		music.clear_preview()
	panorama.focus_item("archive")
	_play_feedback()


func _leave_records(previous: String) -> void:
	if previous == "sample":
		panorama.set_sample_active(false)
		panorama.clear_field_echo()
		panorama.set_growth_snapshot(TaskLink.display_snapshot())
		var music := get_node_or_null("/root/FieldMusic")
		if music and music.has_method("clear_preview"):
			music.clear_preview()
	panorama.focus_item("archive" if previous == "sample" else previous)
	$Sound.turn_page()
	_play_feedback()


func _show_sample_step(snapshot: Dictionary, kind: String, note: String) -> void:
	panorama.set_sample_active(true)
	panorama.set_growth_snapshot(snapshot)
	var music := get_node_or_null("/root/FieldMusic")
	if music and music.has_method("sync_from_snapshot"):
		music.sync_from_snapshot(snapshot, true)
	if kind.is_empty():
		panorama.clear_field_echo()
	else:
		panorama.show_field_echo(kind, note)


func _return_to_archive() -> void:
	if page == Page.MAP and not arrival.busy:
		activate_item("archive")


func _input(event: InputEvent) -> void:
	if _crossing_to_village or page != Page.MAP or arrival.busy or menu.visible or prompt.visible or task_card.visible:
		return
	if not records.visible and not developer_panel.visible and event is InputEventKey and event.pressed and not event.echo:
		if (event.keycode == KEY_R or event.physical_keycode == KEY_R) and not (event.ctrl_pressed or event.meta_pressed or event.alt_pressed):
			get_viewport().set_input_as_handled()
			activate_item("explore_village")
			return
	if panorama.first_visit_guide.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		panorama.dismiss_first_visit_guide()
		return
	if not records.visible and panorama.handle_zoom_key(event):
		get_viewport().set_input_as_handled()
		return
	var toggle: bool = event is InputEventKey and event.keycode == KEY_F3 and event.pressed and not event.echo
	if developer_panel.visible and (toggle or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		developer_panel.close_panel()
	elif toggle and (not records.visible or records.active_page == "archive"):
		get_viewport().set_input_as_handled()
		if records.visible:
			records.open_developer()
		else:
			activate_item("developer")


func _unhandled_key_input(event: InputEvent) -> void:
	if page == Page.MAP and not menu.visible and not records.visible and not task_card.visible and not developer_panel.visible and not arrival.busy and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		activate_item("archive")


func screen_point(id: String) -> Vector2:
	if page == Page.COVER:
		if id == "volumes" and volume_button.is_visible_in_tree():
			return volume_button.get_global_rect().get_center()
		if id == "book":
			return book.screen_point()
		if id == "restart":
			return book.restart_point()
		if id == "index" and OldVisit.has_opened:
			return book.index_point()
	if page == Page.MAP:
		return panorama.screen_point(id)
	return Vector2(-1, -1)


func _exit_tree() -> void:
	if _uses_full_window:
		get_window().content_scale_aspect = _previous_aspect

extends Control
## A fresh launch starts at the book. Returning from a visit opens the same map.

enum Page { COVER, TURNING, MAP }

const HUB := "res://scenes/ui/village_hub.tscn"
static var _returning_from_visit := false

var page := Page.COVER
var _reveal: Tween
var _resume_after_turn := false
var _previous_aspect: Window.ContentScaleAspect
var _uses_full_window := false

@onready var book = $Book
@onready var panorama = $Panorama
@onready var prompt = $RestartPrompt
@onready var menu = $FieldMenu
@onready var arrival = $Arrival


static func return_to_map(tree: SceneTree) -> void:
	_returning_from_visit = true
	if tree.change_scene_to_file(HUB) != OK:
		_returning_from_visit = false


func _ready() -> void:
	if "--market-day" in OS.get_cmdline_user_args():
		get_tree().change_scene_to_file.call_deferred("res://scenes/main.tscn")
		return
	# Let the atlas use all of a wide or tall window. Legacy village scenes retain
	# their own viewport framing when the player leaves the atlas.
	_previous_aspect = get_window().content_scale_aspect
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	_uses_full_window = true
	book.open_requested.connect(activate_item.bind("book"))
	book.restart_requested.connect(activate_item.bind("restart"))
	book.registry_stamped.connect($Sound.stamp_paper)
	book.registry_leaf_turned.connect($Sound.turn_page)
	book.index_requested.connect(activate_item.bind("index"))
	book.opened.connect(_display_map.bind(true))
	var copy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/book_progress.json"))
	prompt.configure(copy, book)
	$SaveNotice.text = copy.unsaved
	prompt.cancelled.connect(_keep_journal)
	prompt.confirmed.connect(_restart_journal)
	panorama.chosen.connect(activate_item)
	if _returning_from_visit:
		_returning_from_visit = false
		_display_map(false)
	else:
		_show_cover()


func _show_cover() -> void:
	if _reveal:
		_reveal.kill()
	page = Page.COVER
	panorama.hide()
	$SaveNotice.hide()
	book.show()
	book.set_input_enabled(true)
	book.reset_cover()
	book.refresh_progress(OldVisit.has_opened, OldVisit.site_name(OldVisit.last_site), OldVisit.visited.size(), OldVisit.site_count(), OldVisit.last_site)
	book.focus_default()


func _display_map(from_book: bool) -> void:
	# An automatic return to the village keeps the map inert throughout the turn.
	page = Page.TURNING if _resume_after_turn else Page.MAP
	$SaveNotice.visible = not OldVisit.mark_opened()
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
	book.hide()
	page = Page.MAP
	if _resume_after_turn:
		_resume_after_turn = false
		arrival.travel("", panorama.item_rect(OldVisit.last_site))


func _turn_book(resume: bool, from_register := false) -> void:
	page = Page.TURNING
	_resume_after_turn = resume
	if not from_register:
		$Sound.turn_page()
	book.play_open(EntryPreferences.reduced_motion)


func _keep_journal() -> void:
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
	if prompt.visible or menu.visible or arrival.busy:
		return
	if page == Page.COVER:
		if id == "book":
			_turn_book(not OldVisit.last_site.is_empty())
		elif id == "index" and OldVisit.has_opened:
			_turn_book(false)
		elif id == "restart" and OldVisit.has_opened:
			$Sound.turn_page()
			book.set_input_enabled(false)
			prompt.ask(OldVisit.site_name(OldVisit.last_site), OldVisit.visited.size(), OldVisit.site_count())
		return
	if page != Page.MAP:
		return
	match id:
		"close":
			$Sound.turn_page()
			_show_cover()
		"journal":
			$Sound.turn_page()
			menu.open_journal()
		"settings":
			menu.open_settings()
		"enter":
			$Sound.turn_page()
			arrival.travel("", panorama.item_rect(id))
		_:
			var origin: Rect2 = panorama.item_rect(id)
			if origin.has_area():
				$Sound.turn_page()
				arrival.travel(id, origin)


func screen_point(id: String) -> Vector2:
	if page == Page.COVER:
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

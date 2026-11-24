extends Control
## A fresh launch starts at the book. Returning from a visit opens the same map.

enum Page { COVER, TURNING, MAP }

const HUB := "res://scenes/ui/village_hub.tscn"
static var _returning_from_visit := false

var page := Page.COVER
var _reveal: Tween
var _previous_aspect: Window.ContentScaleAspect
var _uses_full_window := false

@onready var book = $Book
@onready var panorama = $Panorama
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
	book.opened.connect(_display_map.bind(true))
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
	book.show()
	book.reset_cover()
	book.grab_focus()


func _display_map(from_book: bool) -> void:
	page = Page.MAP
	panorama.modulate.a = 1.0
	panorama.show_map()
	if from_book and not EntryPreferences.reduced_motion:
		panorama.modulate.a = 0.0
		_reveal = create_tween().set_trans(Tween.TRANS_SINE)
		_reveal.tween_property(panorama, "modulate:a", 1.0, 0.25)
		_reveal.tween_callback(book.hide)
	else:
		book.hide()


func activate_item(id: String) -> void:
	if menu.visible or arrival.busy:
		return
	if page == Page.COVER and id == "book":
		page = Page.TURNING
		$Sound.turn_page()
		book.play_open(EntryPreferences.reduced_motion)
		return
	if page != Page.MAP or id == "book":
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
	if page == Page.COVER and id == "book":
		return book.screen_point()
	if page == Page.MAP:
		return panorama.screen_point(id)
	return Vector2(-1, -1)


func _exit_tree() -> void:
	if _uses_full_window:
		get_window().content_scale_aspect = _previous_aspect

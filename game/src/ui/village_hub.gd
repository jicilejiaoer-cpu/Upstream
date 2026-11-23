extends Control
## The atlas opens destinations directly, without starting a simulation or chapter task.

const Pins = preload("res://src/ui/chapter_map_pins.gd")
const INK_ATLAS = preload("res://assets/chapter_map/atlas/ink.png")

@onready var map: Pins = %Map


func _ready() -> void:
	if "--market-day" in OS.get_cmdline_user_args():
		get_tree().change_scene_to_file.call_deferred("res://scenes/main.tscn")
		return

	var copy: Dictionary = GameStore.content.ui["villageHub"]
	%Season.text = copy["chapter"]
	%Title.text = copy["title"]
	%EnterVillage.text = copy["enter"]
	%AssetGallery.text = copy["gallery"]
	%StoryTheater.text = copy["theater"]
	%Close.text = copy["close"]
	map.tooltip_text = copy["zoom"]
	map.atlas = GameStore.content.chapter_atlas
	map.set_marks(INK_ATLAS, [])
	map.landmark_selected.connect(_inspect_landmark)
	%Close.pressed.connect(_close_landmark)
	%EnterVillage.pressed.connect(get_tree().change_scene_to_file.bind("res://scenes/world/old_qingshan.tscn"))
	%AssetGallery.pressed.connect(get_tree().change_scene_to_file.bind("res://scenes/ui/asset_gallery.tscn"))
	%StoryTheater.pressed.connect(get_tree().change_scene_to_file.bind("res://scenes/ui/story_theater.tscn"))
	%EnterVillage.grab_focus()


func _inspect_landmark(index: int) -> void:
	var place: Dictionary = map.atlas["landmarks"][index]
	%PlaceName.text = place["name"]
	%Brief.text = place["brief"]
	%Place.show()
	%Close.grab_focus()


func _close_landmark() -> void:
	%Place.hide()
	map.grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if %Place.visible and event.is_action_pressed("ui_cancel"):
		_close_landmark()
		get_viewport().set_input_as_handled()

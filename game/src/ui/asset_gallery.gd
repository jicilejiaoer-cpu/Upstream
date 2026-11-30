extends HBoxContainer

const FieldMenu = preload("res://src/ui/field_menu.gd")
const MODERN_VALLEY := "res://scenes/world/valley.tscn"

var _old_sites: Array
var _survey: Dictionary
var _from_journal := false
var _copy: Dictionary
var _historic := true
var _index := 0
var _photo_index := 0
const BGM_GALLERY := preload("res://assets/audio/bgm/bgm_exhibit_gallery.ogg")
var _valley: Node3D
var _bgm: AudioStreamPlayer

func _ready() -> void:
	var exhibits: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/village_exhibits.json"))
	_copy = exhibits.gallery
	_old_sites = JSON.parse_string(FileAccess.get_file_as_string("res://data/old_sites.json")).sites
	_survey = JSON.parse_string(FileAccess.get_file_as_string("res://data/qingshan_sites.json"))
	_from_journal = FieldMenu.take_journal_origin(scene_file_path)
	%Back.text = exhibits.backJournal if _from_journal else exhibits.back
	%Heading.text = _copy.title
	%Historic.text = _copy.historic
	%Modern.text = _copy.modern
	%Previous.text = _copy.previous
	%Next.text = _copy.next
	%Back.pressed.connect(_back)
	%Historic.pressed.connect(_set_era.bind(true))
	%Modern.pressed.connect(_set_era.bind(false))
	%PhotoButton.pressed.connect(func() -> void: _toggle_photos(not %Photos.visible))
	%Previous.pressed.connect(_show_photo.bind(-1))
	%Next.pressed.connect(_show_photo.bind(1))
	for i in _old_sites.size():
		var button := Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(_select.bind(i))
		%Sites.add_child(button)
	_set_era(true)
	OrientalSfxSuite.attach_scene(self)
	if DisplayServer.get_name() != "headless":
		_bgm = AudioStreamPlayer.new()
		_bgm.bus = OrientalSfxSuite.safe_bus("Music")
		_bgm.stream = BGM_GALLERY
		_bgm.volume_db = -36.0
		_bgm.finished.connect(_bgm.play.bind(0.0))
		add_child(_bgm)
		_bgm.add_to_group("field_task_score")
		_bgm.play()
		create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_property(_bgm, "volume_db", -13.5, 1.3)
	if _from_journal:
		%Back.grab_focus()

func _set_era(historic: bool) -> void:
	_historic = historic
	if not historic and not _valley:
		var scene: PackedScene = load(MODERN_VALLEY)
		_valley = scene.instantiate()
		_valley.exhibit_mode = true
		%VillageView.get_node("Viewport").add_child(_valley)
	if _valley:
		_valley.process_mode = Node.PROCESS_MODE_DISABLED if historic else Node.PROCESS_MODE_INHERIT
		_valley.rig.orbit_enabled = not historic
	%ModelView.visible = historic
	%VillageView.visible = not historic
	%Historic.theme_type_variation = &"MapAction" if historic else &""
	%Modern.theme_type_variation = &"" if historic else &"MapAction"
	%GestureHint.text = _copy.historicHint if historic else _copy.modernHint
	for i in _old_sites.size():
		var site: Dictionary = _old_sites[i]
		%Sites.get_child(i).text = site.name if historic else _survey.sites[_survey_index(site.id)].name
	_select(_index)

func _survey_index(id: String) -> int:
	for i in _survey.sites.size():
		if _survey.sites[i].id == id:
			return i
	return -1

func _select(index: int) -> void:
	_index = index
	_toggle_photos(false)
	for i in _old_sites.size():
		%Sites.get_child(i).theme_type_variation = &"MapAction" if i == index else &""
	var site: Dictionary = _old_sites[index]
	if _historic:
		%Display.show_model(load(site.model))
		%SiteName.text = site.name
		%Description.text = site.description
	else:
		var modern_index := _survey_index(site.id)
		_valley.rig.walking = false
		_valley.rig.show_site(modern_index)
		%SiteName.text = _survey.sites[modern_index].name
	%Description.visible = _historic
	%PhotoButton.visible = not _historic
	_photo_index = 0

func _toggle_photos(show_photos: bool) -> void:
	%Photos.visible = show_photos
	%PhotoButton.text = _copy.closePhoto if show_photos else _copy.photos
	if _valley:
		_valley.rig.modal_open = show_photos
	if show_photos:
		_show_photo(0)
		if not EntryPreferences.reduced_motion:
			%Photos.modulate.a = 0.0
			create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(%Photos, "modulate:a", 1.0, 0.20)
		else:
			%Photos.modulate.a = 1.0
	else:
		%Photo.texture = null

func _show_photo(step: int) -> void:
	var modern_site: Dictionary = _survey.sites[_survey_index(_old_sites[_index].id)]
	var images: Array = modern_site.photos
	_photo_index = posmod(_photo_index + step, images.size())
	var id: String = images[_photo_index]
	var source: Dictionary = _survey.references[id]
	%Photo.texture = load("res://assets/textures/qingshan/ref-%s.webp" % id)
	%Caption.text = "%s  ·  %s" % [source.title, source.by]
	%Count.text = "%d / %d" % [_photo_index + 1, images.size()]

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if %Photos.visible:
			_toggle_photos(false)
		else:
			_back()

func _back() -> void:
	FieldMenu.leave_exhibit(get_tree(), scene_file_path, _from_journal)

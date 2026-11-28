extends Control
## A field notebook shared by the entry desk and its two reference exhibits.

signal closed

const VillageHub = preload("res://src/ui/village_hub.gd")
const GALLERY := "res://scenes/ui/asset_gallery.tscn"
const THEATER := "res://scenes/ui/story_theater.tscn"

# An exhibit consumes its origin on entry. Direct launches have no return bookmark.
static var _journal_destination := ""
static var _return_bookmark := ""

var _copy: Dictionary
var _opener: Control


static func take_journal_origin(scene_path: String) -> bool:
	var from_journal := _journal_destination == scene_path
	_journal_destination = ""
	return from_journal


static func leave_exhibit(tree: SceneTree, scene_path: String, from_journal: bool) -> void:
	_return_bookmark = scene_path if from_journal else ""
	VillageHub.return_to_map(tree)


func _ready() -> void:
	_copy = JSON.parse_string(FileAccess.get_file_as_string("res://data/field_menu.json"))
	%Locality.text = _copy.locality
	%Caption.text = _copy.mapCaption
	_setup_entry(%Gallery, _copy.gallery, _copy.galleryNote, GALLERY)
	_setup_entry(%Theater, _copy.theater, _copy.theaterNote, THEATER)
	%Keepsakes.text = _copy.keepsakes + "   ›"
	%Keepsakes.pressed.connect(_open_keepsakes)
	%KeepsakeList.item_selected.connect(_select_keepsake)
	%BackContents.text = _copy.backContents
	%BackContents.pressed.connect(func() -> void:
		open_journal()
		%Keepsakes.grab_focus()
	)
	%VolumeTitle.text = _copy.volume
	%Volume.accessibility_name = _copy.volume
	%SubtitleTitle.text = _copy.subtitles
	%MotionTitle.text = _copy.motion
	%Help.text = _copy.controls
	%Quit.text = _copy.quit
	%Quit.visible = OS.get_name() in ["Windows", "macOS", "Linux", "FreeBSD", "NetBSD", "OpenBSD"]
	%BackSettings.text = _copy.backSettings
	%Controls.text = _copy.controlsText
	%Close.pressed.connect(close)
	%Volume.value_changed.connect(_change_volume)
	%Subtitles.pressed.connect(func() -> void:
		EntryPreferences.set_subtitles_enabled(not EntryPreferences.subtitles_enabled)
		_refresh_settings()
	)
	%Motion.pressed.connect(func() -> void:
		EntryPreferences.set_reduced_motion(not EntryPreferences.reduced_motion)
		_refresh_settings()
	)
	%Help.pressed.connect(_show_controls)
	%BackSettings.pressed.connect(func() -> void:
		open_settings()
		%Help.grab_focus()
	)
	%Quit.pressed.connect(get_tree().quit)
	resized.connect(_fit_book)
	_fit_book()
	if not _return_bookmark.is_empty():
		_resume_journal.call_deferred(_return_bookmark)
		_return_bookmark = ""


func _setup_entry(button: Button, title: String, note: String, path: String) -> void:
	button.get_node("Title").text = title + "   ›"
	button.get_node("Note").text = note
	button.accessibility_name = title
	button.accessibility_description = note
	button.pressed.connect(_open_exhibit.bind(path))


func _fit_book() -> void:
	$Book.size = (size - Vector2(40, 40)).min(Vector2(846, 458))
	$Book.position = ((size - $Book.size) * 0.5).round()


func _open_exhibit(path: String) -> void:
	_journal_destination = path
	if get_tree().change_scene_to_file(path) != OK:
		_journal_destination = ""


func _resume_journal(path: String) -> void:
	open_journal()
	var opener := get_tree().get_first_node_in_group("village_journal_opener") as Control
	if opener:
		_opener = opener
	if path == THEATER:
		%Theater.grab_focus()


func _open() -> void:
	if not visible:
		_opener = get_viewport().gui_get_focus_owner()
		show()
	_fit_book()


func open_journal() -> void:
	_open()
	%Title.text = _copy.journal
	%Heading.text = _copy.contents
	%Close.text = _copy.closeJournal
	%Journal.show()
	%Settings.hide()
	%Guide.hide()
	%KeepsakePage.hide()
	%KeepsakeList.clear()
	var manifests := TaskLink.tasks()
	var tasks := manifests.keys()
	tasks.sort_custom(func(a: String, b: String) -> bool:
		return int(manifests[a].get("order", 100)) < int(manifests[b].get("order", 100))
	)
	var records: Dictionary = TaskLink.snapshot().tasks
	for id: String in tasks:
		var item: Dictionary = manifests[id].get("keepsake", {})
		if item.is_empty() or not records.get(id, {}).get(item.get("unlock_key", "done"), false):
			continue
		%KeepsakeList.add_item(item.title)
		%KeepsakeList.set_item_metadata(%KeepsakeList.item_count - 1, item)
	%Keepsakes.visible = %KeepsakeList.item_count > 0
	var controls := [%Gallery, %Theater]
	if %Keepsakes.visible:
		controls.append(%Keepsakes)
	controls.append(%Close)
	_focus_controls(controls)


func _open_keepsakes() -> void:
	%Heading.text = _copy.keepsakes
	%Journal.hide()
	%KeepsakePage.show()
	var last: int = %KeepsakeList.item_count - 1
	%KeepsakeList.select(last)
	_select_keepsake(last)
	_focus_controls([%KeepsakeList, %BackContents, %Close])


func _select_keepsake(index: int) -> void:
	var item: Dictionary = %KeepsakeList.get_item_metadata(index)
	%KeepsakeDate.text = item.get("subtitle", "")
	%KeepsakeText.text = item.get("summary", "")


func open_settings() -> void:
	_open()
	%Title.text = _copy.settings
	%Heading.text = _copy.preferences
	%Close.text = _copy.closeSettings
	%Journal.hide()
	%KeepsakePage.hide()
	%Settings.show()
	%Guide.hide()
	_refresh_settings()
	var controls: Array = [%Volume, %Subtitles, %Motion, %Help]
	if %Quit.visible:
		controls.append(%Quit)
	controls.append(%Close)
	_focus_controls(controls)


func _refresh_settings() -> void:
	%Volume.set_value_no_signal(roundi(EntryPreferences.master_volume * 100.0))
	%Level.text = "%d%%" % roundi(%Volume.value)
	%Subtitles.text = _copy.on if EntryPreferences.subtitles_enabled else _copy.off
	%Subtitles.accessibility_name = "%s · %s" % [_copy.subtitles, %Subtitles.text]
	%Motion.text = _copy.on if EntryPreferences.reduced_motion else _copy.off
	%Motion.accessibility_name = "%s · %s" % [_copy.motion, %Motion.text]


func _change_volume(percent: float) -> void:
	EntryPreferences.set_master_volume(percent / 100.0)
	%Level.text = "%d%%" % roundi(percent)


func _show_controls() -> void:
	%Heading.text = _copy.controlsHeading
	%Settings.hide()
	%Guide.show()
	_focus_controls([%BackSettings, %Close])


func _focus_controls(controls: Array) -> void:
	for i in controls.size():
		var item: Control = controls[i]
		var next := item.get_path_to(controls[(i + 1) % controls.size()])
		var previous := item.get_path_to(controls[posmod(i - 1, controls.size())])
		item.focus_next = next
		item.focus_previous = previous
		item.focus_neighbor_bottom = next
		item.focus_neighbor_top = previous
		item.focus_neighbor_right = next
		item.focus_neighbor_left = previous
	controls[0].grab_focus()


func close() -> void:
	hide()
	if is_instance_valid(_opener) and _opener.is_visible_in_tree():
		_opener.grab_focus()
	_opener = null
	closed.emit()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var close_book := event.is_action_pressed("ui_cancel")
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close_book = not $Book.get_global_rect().has_point(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		close_book = not $Book.get_global_rect().has_point(event.position)
	if close_book:
		get_viewport().set_input_as_handled()
		close()

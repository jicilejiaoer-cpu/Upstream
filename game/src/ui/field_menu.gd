extends Control
## A field notebook shared by the entry desk and its two reference exhibits.

signal closed

const VillageHub = preload("res://src/ui/village_hub.gd")
const SceneCurtain = preload("res://src/ui/scene_curtain.gd")
const GALLERY := "res://scenes/ui/asset_gallery.tscn"
const THEATER := "res://scenes/ui/story_theater.tscn"
const BOOK_DEFAULT_SIZE := Vector2(846, 458)
const BOOK_WALL_SIZE := Vector2(1000, 580)

# An exhibit consumes its origin on entry. Direct launches have no return bookmark.
static var _journal_destination := ""
static var _return_bookmark := ""

var _copy: Dictionary
var _exhibit_request := 0
var _open_tween: Tween
var _opener: Control
var _keepsake_mode := false
var _gallery_data: Dictionary = {}
var _wall_pane: VBoxContainer
var _wall_progress_label: Label
var _wall_progress_bar: ProgressBar
var _wall_grid: GridContainer
var _wall_slots: Array[Button] = []
var _ending_btn: Button
var _selected_slot := -1
var _showing_ending := false

var _detail_scroll: ScrollContainer
var _detail_header: HBoxContainer
var _detail_avatar: TextureRect
var _detail_title: Label
var _choice_box: PanelContainer
var _choice_label: Label
var _ending_box: VBoxContainer
var _ending_title: Label
var _ending_readings: Label
var _ending_opening: Label
var _ending_history: VBoxContainer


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
	%Credits.pressed.connect(func() -> void:
		$Book.hide()
		%CreditsPage.open()
	)
	%CreditsPage.back_requested.connect(func() -> void:
		$Book.show()
		%Credits.grab_focus()
	)
	%BackSettings.pressed.connect(func() -> void:
		open_settings()
		%Help.grab_focus()
	)
	%Quit.pressed.connect(get_tree().quit)
	_build_keepsake_wall_ui()
	resized.connect(_fit_book)
	_fit_book()
	if not _return_bookmark.is_empty():
		_resume_journal.call_deferred(_return_bookmark)
		_return_bookmark = ""


func _build_keepsake_wall_ui() -> void:
	# Left page: 13-slot illustrated keepsake album wall + ending archive seal bar.
	var left: VBoxContainer = $Book/Left
	_wall_pane = VBoxContainer.new()
	_wall_pane.name = "KeepsakeWallPane"
	_wall_pane.visible = false
	_wall_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_wall_pane.add_theme_constant_override("separation", 8)
	left.add_child(_wall_pane)
	left.move_child(_wall_pane, left.get_child_count() - 2)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	_wall_pane.add_child(top_row)

	var wall_heading := Label.new()
	wall_heading.text = String(_copy.get("keepsakesWallTitle", "十三件走访信物"))
	wall_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wall_heading.add_theme_font_size_override("font_size", 15)
	wall_heading.add_theme_color_override("font_color", Color("5c4832"))
	top_row.add_child(wall_heading)

	_wall_progress_label = Label.new()
	_wall_progress_label.name = "KeepsakeProgress"
	_wall_progress_label.add_theme_font_size_override("font_size", 15)
	_wall_progress_label.add_theme_color_override("font_color", Color("963222"))
	top_row.add_child(_wall_progress_label)

	_wall_progress_bar = ProgressBar.new()
	_wall_progress_bar.name = "KeepsakeProgressBar"
	_wall_progress_bar.custom_minimum_size = Vector2(0, 5)
	_wall_progress_bar.max_value = 13.0
	_wall_progress_bar.value = 0.0
	_wall_progress_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color("d8cfb6")
	bar_bg.set_corner_radius_all(2)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color("9c3b28")
	bar_fill.set_corner_radius_all(2)
	_wall_progress_bar.add_theme_stylebox_override("background", bar_bg)
	_wall_progress_bar.add_theme_stylebox_override("fill", bar_fill)
	_wall_pane.add_child(_wall_progress_bar)

	var wall_scroll := ScrollContainer.new()
	wall_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wall_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_wall_pane.add_child(wall_scroll)

	_wall_grid = GridContainer.new()
	_wall_grid.name = "KeepsakeWallGrid"
	_wall_grid.columns = 4
	_wall_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wall_grid.add_theme_constant_override("h_separation", 6)
	_wall_grid.add_theme_constant_override("v_separation", 6)
	wall_scroll.add_child(_wall_grid)

	_ending_btn = Button.new()
	_ending_btn.name = "EndingArchiveButton"
	_ending_btn.custom_minimum_size = Vector2(0, 36)
	_ending_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_ending_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_ending_btn.add_theme_font_size_override("font_size", 13)
	_ending_btn.pressed.connect(_open_ending_archive)
	_wall_pane.add_child(_ending_btn)

	# Right page: keep %KeepsakeList, %KeepsakeDate, %KeepsakeText, %BackContents intact while
	# adding structured detail header, player-decision callout, and ending archive view.
	var ks_page: VBoxContainer = %KeepsakePage
	ks_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ks_page.add_theme_constant_override("separation", 10)

	_detail_scroll = ScrollContainer.new()
	_detail_scroll.name = "KeepsakeDetailScroll"
	_detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ks_page.add_child(_detail_scroll)
	ks_page.move_child(_detail_scroll, 1)

	var detail_col := VBoxContainer.new()
	detail_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_col.add_theme_constant_override("separation", 10)
	_detail_scroll.add_child(detail_col)

	_detail_header = HBoxContainer.new()
	_detail_header.add_theme_constant_override("separation", 12)
	detail_col.add_child(_detail_header)

	_detail_avatar = TextureRect.new()
	_detail_avatar.name = "KeepsakeAvatar"
	_detail_avatar.custom_minimum_size = Vector2(54, 54)
	_detail_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_header.add_child(_detail_avatar)

	var head_col := VBoxContainer.new()
	head_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_col.add_theme_constant_override("separation", 3)
	_detail_header.add_child(head_col)

	_detail_title = Label.new()
	_detail_title.name = "KeepsakeItemTitle"
	_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_title.add_theme_font_size_override("font_size", 20)
	_detail_title.add_theme_color_override("font_color", Color("242018"))
	head_col.add_child(_detail_title)

	# Re-parent %KeepsakeDate and %KeepsakeText into the scroll detail area while keeping owner unique names.
	%KeepsakeDate.reparent(head_col, false)
	%KeepsakeDate.add_theme_color_override("font_color", Color("7a3c29"))
	%KeepsakeText.reparent(detail_col, false)
	%KeepsakeText.add_theme_font_size_override("font_size", 15)
	%KeepsakeText.add_theme_color_override("font_color", Color("2b261d"))

	_choice_box = PanelContainer.new()
	_choice_box.name = "KeepsakeChoiceBox"
	_choice_box.visible = false
	var choice_style := StyleBoxFlat.new()
	choice_style.bg_color = Color("eadec2")
	choice_style.border_color = Color("a13b27")
	choice_style.border_width_left = 3
	choice_style.border_width_top = 1
	choice_style.border_width_right = 1
	choice_style.border_width_bottom = 1
	choice_style.set_corner_radius_all(3)
	choice_style.content_margin_left = 11
	choice_style.content_margin_right = 11
	choice_style.content_margin_top = 8
	choice_style.content_margin_bottom = 8
	_choice_box.add_theme_stylebox_override("panel", choice_style)
	detail_col.add_child(_choice_box)

	var choice_col := VBoxContainer.new()
	choice_col.add_theme_constant_override("separation", 4)
	_choice_box.add_child(choice_col)

	var choice_heading := Label.new()
	choice_heading.text = String(_copy.get("keepsakesChoiceHeading", "你的关键抉择"))
	choice_heading.add_theme_font_size_override("font_size", 12)
	choice_heading.add_theme_color_override("font_color", Color("8b3322"))
	choice_col.add_child(choice_heading)

	_choice_label = Label.new()
	_choice_label.name = "KeepsakeChoice"
	_choice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_choice_label.add_theme_font_size_override("font_size", 14)
	_choice_label.add_theme_color_override("font_color", Color("33291d"))
	choice_col.add_child(_choice_label)

	# Ending archive detail view (shares the right page scroll area).
	_ending_box = VBoxContainer.new()
	_ending_box.name = "EndingArchiveView"
	_ending_box.visible = false
	_ending_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ending_box.add_theme_constant_override("separation", 10)
	detail_col.add_child(_ending_box)

	_ending_title = Label.new()
	_ending_title.name = "EndingArchiveTitle"
	_ending_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ending_title.add_theme_font_size_override("font_size", 21)
	_ending_title.add_theme_color_override("font_color", Color("8b3221"))
	_ending_box.add_child(_ending_title)

	_ending_readings = Label.new()
	_ending_readings.name = "EndingArchiveReadings"
	_ending_readings.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ending_readings.add_theme_font_size_override("font_size", 13)
	_ending_readings.add_theme_color_override("font_color", Color("3e5b48"))
	_ending_box.add_child(_ending_readings)

	_ending_opening = Label.new()
	_ending_opening.name = "EndingArchiveOpening"
	_ending_opening.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ending_opening.add_theme_font_size_override("font_size", 14)
	_ending_opening.add_theme_constant_override("line_spacing", 5)
	_ending_opening.add_theme_color_override("font_color", Color("2b261d"))
	_ending_box.add_child(_ending_opening)

	var hist_heading := Label.new()
	hist_heading.text = String(_copy.get("keepsakesEndingDecisions", "十年关键抉择回响"))
	hist_heading.add_theme_font_size_override("font_size", 13)
	hist_heading.add_theme_color_override("font_color", Color("7a3c29"))
	_ending_box.add_child(hist_heading)

	_ending_history = VBoxContainer.new()
	_ending_history.name = "EndingArchiveHistory"
	_ending_history.add_theme_constant_override("separation", 5)
	_ending_box.add_child(_ending_history)


func _setup_entry(button: Button, title: String, note: String, path: String) -> void:
	button.get_node("Title").text = title + "   ›"
	button.get_node("Note").text = note
	button.accessibility_name = title
	button.accessibility_description = note
	button.pressed.connect(_open_exhibit.bind(path))


func _fit_book() -> void:
	var target := BOOK_WALL_SIZE if _keepsake_mode else BOOK_DEFAULT_SIZE
	$Book.size = (size - Vector2(40, 40)).min(target)
	$Book.position = ((size - $Book.size) * 0.5).round()


func _set_keepsake_mode(enabled: bool) -> void:
	_keepsake_mode = enabled
	if _wall_pane != null:
		_wall_pane.visible = enabled
	$Book/Left/Drawing.visible = not enabled
	%Caption.visible = not enabled
	%Title.add_theme_font_size_override("font_size", 24 if enabled else 39)
	_fit_book()


func _open_exhibit(path: String) -> void:
	_exhibit_request += 1
	var request := _exhibit_request
	var entry: Button = %Theater if path == THEATER else %Gallery
	%Gallery.get_node("Note").text = _copy.galleryNote
	%Theater.get_node("Note").text = _copy.theaterNote
	var progress := func(ratio: float) -> void:
		if request == _exhibit_request:
			entry.get_node("Note").text = String(_copy.exhibitLoading) % roundi(100 * ratio)
	var ready := await TaskLink.prepare_village_resources(progress)
	if request != _exhibit_request or not is_inside_tree():
		return
	if not ready:
		entry.get_node("Note").text = _copy.exhibitRetry
		entry.grab_focus()
		return
	_journal_destination = path
	var tree := get_tree()
	if tree.change_scene_to_file(path) != OK:
		_journal_destination = ""
		entry.get_node("Note").text = _copy.exhibitRetry
	else:
		SceneCurtain.unveil_over_scene(tree, Color(0.065, 0.125, 0.115, 0.85), 0.34)


func _resume_journal(path: String) -> void:
	open_journal()
	var opener := get_tree().get_first_node_in_group("village_journal_opener") as Control
	if opener:
		_opener = opener
	if path == THEATER:
		%Theater.grab_focus()


func _open() -> void:
	%CreditsPage.hide()
	$Book.show()
	if not visible:
		_opener = get_viewport().gui_get_focus_owner()
		show()
		if not EntryPreferences.reduced_motion and not FieldAudio.is_headless():
			modulate.a = 0.0
			_open_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_open_tween.tween_property(self, "modulate:a", 1.0, 0.18)
	_fit_book()


func open_journal() -> void:
	_exhibit_request += 1
	%Gallery.get_node("Note").text = _copy.galleryNote
	%Theater.get_node("Note").text = _copy.theaterNote
	_set_keepsake_mode(false)
	_open()
	%Title.text = _copy.journal
	%Heading.text = _copy.contents
	%Close.text = _copy.closeJournal
	%Journal.show()
	%Settings.hide()
	%Guide.hide()
	%KeepsakePage.hide()
	_gallery_data = TaskLink.keepsake_gallery()
	var unlocked := int(_gallery_data.get("unlocked_count", 0))
	var total := int(_gallery_data.get("total_count", 13))
	%KeepsakeList.clear()
	for raw_item: Variant in _gallery_data.get("items", []):
		if not (raw_item is Dictionary):
			continue
		var item: Dictionary = raw_item
		if not bool(item.get("unlocked", false)):
			continue
		%KeepsakeList.add_item(String(item.get("title", "")))
		%KeepsakeList.set_item_metadata(%KeepsakeList.item_count - 1, item)
	%Keepsakes.text = "%s · %d/%d   ›" % [_copy.keepsakes, unlocked, total]
	%Keepsakes.visible = total > 0
	var controls := [%Gallery, %Theater]
	if %Keepsakes.visible:
		controls.append(%Keepsakes)
	controls.append(%Close)
	_focus_controls(controls)


func _open_keepsakes() -> void:
	_exhibit_request += 1
	_gallery_data = TaskLink.keepsake_gallery()
	_set_keepsake_mode(true)
	%Heading.text = _copy.keepsakes
	%Journal.hide()
	%KeepsakePage.show()
	_rebuild_wall_slots()

	var unlocked_count: int = %KeepsakeList.item_count
	%KeepsakeList.visible = unlocked_count > 0
	if unlocked_count > 0:
		var last: int = unlocked_count - 1
		%KeepsakeList.select(last)
		_select_keepsake(last)
		_focus_controls([%KeepsakeList, %BackContents, %Close])
	else:
		_select_wall_slot(0)
		_focus_controls([%BackContents, %Close])


func _rebuild_wall_slots() -> void:
	for child in _wall_grid.get_children():
		child.queue_free()
	_wall_slots.clear()

	var items: Array = _gallery_data.get("items", [])
	var unlocked := int(_gallery_data.get("unlocked_count", 0))
	var total := maxi(1, int(_gallery_data.get("total_count", items.size())))
	_wall_progress_label.text = "%d / %d" % [unlocked, total]
	_wall_progress_bar.max_value = float(total)
	_wall_progress_bar.value = float(unlocked)

	for i in items.size():
		var item: Dictionary = items[i]
		var slot := _make_wall_slot(i, item)
		_wall_grid.add_child(slot)
		_wall_slots.append(slot)

	var ending: Dictionary = _gallery_data.get("ending", {})
	var ending_unlocked := bool(ending.get("unlocked", false))
	_ending_btn.text = (String(_copy.get("keepsakesEndingReady", "结局档案 · 重翻「%s」 ›")) % String(ending.get("title", ""))) if ending_unlocked else String(_copy.get("keepsakesEndingLocked", "终局档案 · 完成全部十三段走访后启封"))
	_apply_ending_button_style(ending_unlocked, false)


func _make_wall_slot(slot_index: int, item: Dictionary) -> Button:
	var unlocked := bool(item.get("unlocked", false))
	var btn := Button.new()
	btn.name = "KeepsakeSlot_%02d" % [slot_index + 1]
	btn.custom_minimum_size = Vector2(0, 66)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.clip_text = true
	btn.text = ""
	btn.accessibility_name = "%02d %s" % [slot_index + 1, String(item.get("title", "")) if unlocked else String(_copy.get("keepsakesLockedSeal", "未录"))]

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 5
	vbox.offset_top = 4
	vbox.offset_right = -5
	vbox.offset_bottom = -4
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 1)
	btn.add_child(vbox)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(top)

	var num := Label.new()
	num.text = "%02d" % [slot_index + 1]
	num.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	num.add_theme_font_size_override("font_size", 10)
	num.add_theme_color_override("font_color", Color("8f3a27") if unlocked else Color("8b8575"))
	top.add_child(num)

	var yr := Label.new()
	yr.text = String(item.get("year", "")) if unlocked else String(_copy.get("keepsakesLockedTag", "待访"))
	yr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	yr.add_theme_font_size_override("font_size", 9)
	yr.add_theme_color_override("font_color", Color("6f5b42") if unlocked else Color("989283"))
	top.add_child(yr)

	var name_lbl := Label.new()
	name_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	name_lbl.clip_text = true
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.text = String(item.get("title", "")) if unlocked else String(_copy.get("keepsakesLockedSeal", "未录"))
	name_lbl.add_theme_font_size_override("font_size", 11 if unlocked else 12)
	name_lbl.add_theme_constant_override("line_spacing", 1)
	name_lbl.add_theme_color_override("font_color", Color("262119") if unlocked else Color("8f887a"))
	vbox.add_child(name_lbl)

	_apply_slot_style(btn, unlocked, false)
	btn.pressed.connect(_select_wall_slot.bind(slot_index))
	return btn


func _apply_slot_style(btn: Button, unlocked: bool, selected: bool) -> void:
	var sb := StyleBoxFlat.new()
	if selected:
		sb.bg_color = Color("fbf5e5") if unlocked else Color("ece5d2")
		sb.border_color = Color("a83825")
		sb.set_border_width_all(2)
	elif unlocked:
		sb.bg_color = Color("f4ecd6")
		sb.border_color = Color("8f7354")
		sb.set_border_width_all(1)
	else:
		sb.bg_color = Color("e3dcc89e")
		sb.border_color = Color("a69f8c85")
		sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	var hover := sb.duplicate() as StyleBoxFlat
	hover.border_color = Color("a83825")
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", hover)


func _apply_ending_button_style(unlocked: bool, selected: bool) -> void:
	var sb := StyleBoxFlat.new()
	if unlocked:
		sb.bg_color = Color("f6e7cc") if selected else Color("efe0c3")
		sb.border_color = Color("a83825") if selected else Color("9c4d32")
		sb.set_border_width_all(2 if selected else 1)
		_ending_btn.add_theme_color_override("font_color", Color("7c2719"))
	else:
		sb.bg_color = Color("e4decb9a")
		sb.border_color = Color("9c958488")
		sb.set_border_width_all(1)
		_ending_btn.add_theme_color_override("font_color", Color("7b7567"))
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	var hover := sb.duplicate() as StyleBoxFlat
	hover.border_color = Color("a83825")
	_ending_btn.add_theme_stylebox_override("normal", sb)
	_ending_btn.add_theme_stylebox_override("hover", hover)
	_ending_btn.add_theme_stylebox_override("pressed", hover)
	_ending_btn.add_theme_stylebox_override("focus", hover)


func _refresh_wall_highlights() -> void:
	var items: Array = _gallery_data.get("items", [])
	for i in mini(items.size(), _wall_slots.size()):
		var unlocked := bool((items[i] as Dictionary).get("unlocked", false))
		_apply_slot_style(_wall_slots[i], unlocked, (not _showing_ending) and i == _selected_slot)
	var ending_unlocked := bool(_gallery_data.get("ending", {}).get("unlocked", false))
	_apply_ending_button_style(ending_unlocked, _showing_ending)


func _select_wall_slot(slot_index: int) -> void:
	var items: Array = _gallery_data.get("items", [])
	if slot_index < 0 or slot_index >= items.size():
		return
	_selected_slot = slot_index
	_showing_ending = false
	var item: Dictionary = items[slot_index]
	if bool(item.get("unlocked", false)):
		for i in %KeepsakeList.item_count:
			var meta: Variant = %KeepsakeList.get_item_metadata(i)
			if meta is Dictionary and String(meta.get("id", "")) == String(item.get("id", "")):
				%KeepsakeList.select(i)
				break
	_present_keepsake_item(item)
	_refresh_wall_highlights()


func _select_keepsake(index: int) -> void:
	if index < 0 or index >= %KeepsakeList.item_count:
		return
	var item: Dictionary = %KeepsakeList.get_item_metadata(index)
	_showing_ending = false
	var items: Array = _gallery_data.get("items", [])
	for i in items.size():
		if String((items[i] as Dictionary).get("id", "")) == String(item.get("id", "")):
			_selected_slot = i
			break
	_present_keepsake_item(item)
	_refresh_wall_highlights()


func _present_keepsake_item(item: Dictionary) -> void:
	var unlocked := bool(item.get("unlocked", false))
	%Heading.text = _copy.keepsakes
	%KeepsakeList.visible = %KeepsakeList.item_count > 0
	_ending_box.visible = false
	_detail_header.visible = true
	%KeepsakeText.visible = true
	if unlocked:
		var avatar_path := String(item.get("avatar", ""))
		_detail_avatar.texture = load(avatar_path) as Texture2D if not avatar_path.is_empty() and ResourceLoader.exists(avatar_path) else null
		_detail_avatar.visible = _detail_avatar.texture != null
		_detail_title.text = String(item.get("title", ""))
		%KeepsakeDate.text = String(item.get("subtitle", ""))
		%KeepsakeText.text = String(item.get("summary", ""))
		var choice_txt := String(item.get("choice_summary", ""))
		_choice_box.visible = not choice_txt.is_empty()
		_choice_label.text = choice_txt
	else:
		_detail_avatar.texture = null
		_detail_avatar.visible = false
		_detail_title.text = "第 %02d 枚 · %s" % [int(item.get("index", 1)), String(_copy.get("keepsakesLockedSeal", "未录"))]
		%KeepsakeDate.text = String(item.get("task_title", ""))
		%KeepsakeText.text = String(_copy.get("keepsakesEmpty", "尚未收录此件信物。"))
		_choice_box.visible = false


func _open_ending_archive() -> void:
	_showing_ending = true
	%Heading.text = String(_copy.get("keepsakesEndingHeading", "青山十年 · 结局档案"))
	%KeepsakeList.visible = false
	_detail_header.visible = false
	%KeepsakeText.visible = false
	_choice_box.visible = false
	_ending_box.visible = true
	var ending: Dictionary = _gallery_data.get("ending", {})
	var unlocked := bool(ending.get("unlocked", false))
	for child in _ending_history.get_children():
		child.queue_free()
	if unlocked:
		_ending_title.text = "「%s」" % String(ending.get("title", ""))
		_ending_readings.text = "封卷读数　水质 %d · 烟火 %d · 善水筹码 %d · 否决印余 %d 次 · 季回流 %d" % [
			int(ending.get("clarity", 0)), int(ending.get("warmth", 0)), int(ending.get("tokens", 0)),
			int(ending.get("vetoes", 0)), int(ending.get("rebate", 0))
		]
		_ending_readings.visible = true
		_ending_opening.text = String(ending.get("opening", ""))
		for line: Variant in ending.get("history_lines", []):
			var row := Label.new()
			row.text = "•  " + String(line)
			row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.add_theme_font_size_override("font_size", 13)
			row.add_theme_color_override("font_color", Color("3c3224"))
			_ending_history.add_child(row)
	else:
		_ending_title.text = "尚待启封"
		_ending_readings.visible = false
		_ending_opening.text = String(_copy.get("keepsakesEndingLockedBody", ""))
	_refresh_wall_highlights()


func wall_slot_count() -> int:
	return _wall_slots.size()


func wall_slot_button(index: int) -> Button:
	return _wall_slots[index] if index >= 0 and index < _wall_slots.size() else null


func ending_archive_button() -> Button:
	return _ending_btn


func open_settings() -> void:
	_exhibit_request += 1
	_set_keepsake_mode(false)
	_open()
	%Title.text = _copy.settings
	%Heading.text = _copy.preferences
	%Close.text = _copy.closeSettings
	%Journal.hide()
	%KeepsakePage.hide()
	%Settings.show()
	%Guide.hide()
	_refresh_settings()
	var controls: Array = [%Volume, %Subtitles, %Motion, %Credits, %Help]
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
	if _open_tween:
		_open_tween.kill()
	modulate.a = 1.0
	_exhibit_request += 1
	_set_keepsake_mode(false)
	hide()
	if is_instance_valid(_opener) and _opener.is_visible_in_tree():
		_opener.grab_focus()
	_opener = null
	closed.emit()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or %CreditsPage.visible:
		return
	var close_book := event.is_action_pressed("ui_cancel")
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close_book = not $Book.get_global_rect().has_point(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		close_book = not $Book.get_global_rect().has_point(event.position)
	if close_book:
		get_viewport().set_input_as_handled()
		close()

extends Node
## The archive drives the prologue director locally and never advances a campaign phase.

const FieldMenu = preload("res://src/ui/field_menu.gd")

@onready var _director = $Valley.prologue_director
var _from_journal := false
var _copy: Dictionary
var _clips: Array
var _beat_by_id: Dictionary = {}
var _current := 0
var _paused := false

func _ready() -> void:
	var exhibits: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/village_exhibits.json"))
	_copy = exhibits.theater
	_clips = _copy.clips
	var prologue: Dictionary = GameStore.content.prologue
	for beat: Dictionary in prologue.beats:
		_beat_by_id[beat.id] = beat
	%Title.text = _copy.title
	%Year.text = _copy.setting % prologue.year
	_from_journal = FieldMenu.take_journal_origin(scene_file_path)
	%Back.text = exhibits.backJournal if _from_journal else exhibits.back
	%Replay.text = _copy.replay
	$Screen/Subtitles.visible = EntryPreferences.subtitles_enabled
	EntryPreferences.subtitles_changed.connect($Screen/Subtitles.set_visible)
	%Back.pressed.connect(_back)
	%Replay.pressed.connect(func() -> void: _play(_current))
	%Playback.pressed.connect(_toggle_pause)
	for i in _clips.size():
		var button := Button.new()
		button.text = _clips[i].title
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(_play.bind(i))
		%Clips.add_child(button)
	_director.subtitle_changed.connect(func(speaker: String, subtitle: String) -> void:
		%Speaker.text = speaker
		%Subtitle.text = subtitle
	)
	_director.ink_splash_changed.connect(func(amount: float) -> void: %Ink.color.a = amount)
	_director.mist_cut_changed.connect(func(amount: float) -> void: %Mist.color.a = amount)
	_director.prologue_ready_to_continue.connect(_on_finished)
	_play(0)
	if _from_journal:
		%Back.grab_focus()

func _play(index: int) -> void:
	_current = index
	var beats: Array = []
	for id: String in _clips[index].beats:
		beats.append(_beat_by_id[id])
	for i in _clips.size():
		%Clips.get_child(i).theme_type_variation = &"MapAction" if i == index else &""
	_paused = false
	$Valley.process_mode = Node.PROCESS_MODE_INHERIT
	_director.start_prologue({"beats": beats})
	%Playback.visible = true
	%Playback.text = _copy.pause

func _on_finished() -> void:
	$Valley.process_mode = Node.PROCESS_MODE_DISABLED
	%Playback.hide()

func _toggle_pause() -> void:
	_paused = not _paused
	$Valley.process_mode = Node.PROCESS_MODE_DISABLED if _paused else Node.PROCESS_MODE_INHERIT
	%Playback.text = _copy.resume if _paused else _copy.pause

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()

func _back() -> void:
	FieldMenu.leave_exhibit(get_tree(), scene_file_path, _from_journal)

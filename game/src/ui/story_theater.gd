extends Node
## The archive drives the prologue director locally and never advances a campaign phase.

const FieldMenu = preload("res://src/ui/field_menu.gd")
const BGM_THEATER := preload("res://assets/audio/bgm/bgm_camphor_covenant.ogg")

@onready var _director = $Valley.prologue_director
var _from_journal := false
var _copy: Dictionary
var _clips: Array
var _beat_by_id: Dictionary = {}
var _current := 0
var _paused := false
var _bgm: AudioStreamPlayer
var _clip_idle_style: StyleBoxFlat
var _clip_active_style: StyleBoxFlat
var _clip_hover_style: StyleBoxFlat


func _ready() -> void:
	_build_clip_styles()
	var exhibits: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/village_exhibits.json"))
	_copy = exhibits.theater
	_clips = _copy.clips
	var prologue: Dictionary = GameStore.content.prologue
	for beat: Dictionary in prologue.beats:
		_beat_by_id[beat.id] = beat
	%Title.text = _copy.title
	%Year.text = "·  " + (_copy.setting % prologue.year)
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
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_size_override("font_size", 14)
		button.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.04, 0.90))
		button.add_theme_constant_override("outline_size", 3)
		button.add_theme_stylebox_override("hover", _clip_hover_style)
		button.add_theme_stylebox_override("pressed", _clip_active_style)
		button.add_theme_stylebox_override("focus", _clip_active_style)
		button.pressed.connect(_play.bind(i))
		%Clips.add_child(button)
	_director.subtitle_changed.connect(func(speaker: String, subtitle: String) -> void:
		%Speaker.text = ("·  %s  ·" % speaker) if not speaker.is_empty() else ""
		%Subtitle.text = subtitle
	)
	_director.ink_splash_changed.connect(func(amount: float) -> void: %Ink.color.a = amount)
	_director.mist_cut_changed.connect(func(amount: float) -> void: %Mist.color.a = amount)
	_director.prologue_ready_to_continue.connect(_on_finished)
	_play(0)
	OrientalSfxSuite.attach_scene(self)
	if DisplayServer.get_name() != "headless":
		_bgm = AudioStreamPlayer.new()
		_bgm.bus = OrientalSfxSuite.safe_bus("Music")
		_bgm.stream = BGM_THEATER
		_bgm.volume_db = -36.0
		_bgm.finished.connect(_bgm.play.bind(0.0))
		add_child(_bgm)
		_bgm.add_to_group("field_task_score")
		_bgm.play()
		create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_property(_bgm, "volume_db", -13.0, 1.4)
	if _from_journal:
		%Back.grab_focus()


func _build_clip_styles() -> void:
	_clip_idle_style = StyleBoxFlat.new()
	_clip_idle_style.draw_center = false
	_clip_idle_style.content_margin_left = 8.0
	_clip_idle_style.content_margin_right = 8.0
	_clip_idle_style.content_margin_top = 4.0
	_clip_idle_style.content_margin_bottom = 4.0

	_clip_active_style = StyleBoxFlat.new()
	_clip_active_style.draw_center = false
	_clip_active_style.border_width_bottom = 1
	_clip_active_style.border_color = Color(0.847, 0.729, 0.494, 0.88)
	_clip_active_style.content_margin_left = 8.0
	_clip_active_style.content_margin_right = 8.0
	_clip_active_style.content_margin_top = 4.0
	_clip_active_style.content_margin_bottom = 4.0

	_clip_hover_style = StyleBoxFlat.new()
	_clip_hover_style.bg_color = Color(0.06, 0.12, 0.11, 0.34)
	_clip_hover_style.border_width_bottom = 1
	_clip_hover_style.border_color = Color(0.92, 0.80, 0.54, 0.92)
	_clip_hover_style.content_margin_left = 8.0
	_clip_hover_style.content_margin_right = 8.0
	_clip_hover_style.content_margin_top = 4.0
	_clip_hover_style.content_margin_bottom = 4.0


func _play(index: int) -> void:
	_current = index
	var beats: Array = []
	for id: String in _clips[index].beats:
		beats.append(_beat_by_id[id])
	for i in _clips.size():
		var btn := %Clips.get_child(i) as Button
		var active := (i == index)
		btn.text = ("%s %s" % ["◆" if active else "◇", String(_clips[i].title)])
		btn.add_theme_stylebox_override("normal", _clip_active_style if active else _clip_idle_style)
		btn.add_theme_color_override("font_color", Color(0.88, 0.77, 0.54, 0.96) if active else Color(0.84, 0.82, 0.76, 0.58))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.72, 1.0))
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

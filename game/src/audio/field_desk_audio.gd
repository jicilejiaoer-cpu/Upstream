extends Node
## Desk music gives way to the seasonal village soundscape when the book opens.

const AMBIENCE = preload("res://assets/field_desk/sound/winter_bamboo.wav")
const BGM = preload("res://assets/audio/bgm/bgm_desk_scroll.ogg")
const STAMP = preload("res://assets/field_desk/sound/registry_stamp.wav")
const TURN = preload("res://assets/field_desk/sound/turn_sheet.wav")
var _wind := AudioStreamPlayer.new()
var _bgm := AudioStreamPlayer.new()
var _fade: Tween
var _paper := AudioStreamPlayer.new()
var _stamp := AudioStreamPlayer.new()


func _ready() -> void:
	_bgm.stream = BGM
	_bgm.volume_db = -40.0
	_bgm.bus = OrientalSfxSuite.safe_bus("Music")
	_bgm.finished.connect(_bgm.play.bind(0.0))
	add_child(_bgm)
	_bgm.add_to_group("field_task_score")
	_wind.bus = OrientalSfxSuite.safe_bus("Ambience")
	_paper.bus = OrientalSfxSuite.safe_bus("SFX")
	_stamp.bus = OrientalSfxSuite.safe_bus("SFX")
	_wind.stream = AMBIENCE
	_wind.volume_db = -17.0
	_paper.stream = TURN
	_paper.volume_db = -15.0
	add_child(_wind)
	add_child(_paper)
	_stamp.stream = STAMP
	_stamp.volume_db = -9.0
	add_child(_stamp)
	# Global seasonal pentatonic soundscape replaces the static winter wind loop when available.
	var soundscape := get_node_or_null("/root/FieldMusic")
	if soundscape == null and not FieldAudio.is_headless():
		_wind.finished.connect(_wind.play.bind(0.0))
		_wind.play()


func set_cover_open(open: bool) -> void:
	if FieldAudio.is_headless():
		return
	if _fade:
		_fade.kill()
	if open:
		if not _bgm.playing:
			_bgm.play()
		_fade = create_tween().set_trans(Tween.TRANS_SINE)
		_fade.tween_property(_bgm, "volume_db", -12.5, 1.1)
	elif _bgm.playing:
		_fade = create_tween().set_trans(Tween.TRANS_SINE)
		_fade.tween_property(_bgm, "volume_db", -40.0, 0.28)
		_fade.tween_callback(_bgm.stop)


func _exit_tree() -> void:
	_bgm.stop()
	_wind.stop()
	_paper.stop()
	_stamp.stop()


func turn_page() -> void:
	_paper.play()


func stamp_paper() -> void:
	_stamp.play()


func play_jade_pin() -> void:
	OrientalSfxSuite.play(get_parent(), "jade_pin", -10.5, 1.0, "UI")


func play_scroll_unfurl() -> void:
	OrientalSfxSuite.play(get_parent(), "scroll_unfurl", -10.0, 1.0, "UI")


func play_echo_chime() -> void:
	OrientalSfxSuite.play(get_parent(), "echo_chime", -11.0, 1.0, "UI")

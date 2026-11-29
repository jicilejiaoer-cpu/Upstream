extends Node
## The loop and page Foley use the Master bus and follow the player's volume setting.

const AMBIENCE = preload("res://assets/field_desk/sound/winter_bamboo.wav")
const STAMP = preload("res://assets/field_desk/sound/registry_stamp.wav")
const TURN = preload("res://assets/field_desk/sound/turn_sheet.wav")
var _wind := AudioStreamPlayer.new()
var _paper := AudioStreamPlayer.new()
var _stamp := AudioStreamPlayer.new()


func _ready() -> void:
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
	if soundscape == null:
		_wind.finished.connect(_wind.play.bind(0.0))
		_wind.play()


func _exit_tree() -> void:
	_wind.stop()
	_paper.stop()
	_stamp.stop()


func turn_page() -> void:
	_paper.play()


func stamp_paper() -> void:
	_stamp.play()

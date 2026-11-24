extends Node
## The loop and page Foley use the Master bus and follow the player's volume setting.

const AMBIENCE = preload("res://assets/field_desk/sound/winter_bamboo.wav")
const TURN = preload("res://assets/field_desk/sound/turn_sheet.wav")
var _wind := AudioStreamPlayer.new()
var _paper := AudioStreamPlayer.new()


func _ready() -> void:
	_wind.stream = AMBIENCE
	_wind.volume_db = -17.0
	_paper.stream = TURN
	_paper.volume_db = -15.0
	add_child(_wind)
	add_child(_paper)
	_wind.finished.connect(_wind.play.bind(0.0))
	_wind.play()


func _exit_tree() -> void:
	_wind.stop()
	_paper.stop()


func turn_page() -> void:
	_paper.play()

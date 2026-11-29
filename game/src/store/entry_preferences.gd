extends Node
## Device preferences belong to the player and apply across campaigns.

signal subtitles_changed(enabled: bool)
signal reduced_motion_changed(enabled: bool)

const CheckpointFile = preload("res://src/store/checkpoint_file.gd")

var save_path := "user://entry_preferences.json"

var master_volume := 1.0
var subtitles_enabled := true
var reduced_motion := false
var first_visit_guide_dismissed := false


func _ready() -> void:
	if FileAccess.file_exists(save_path):
		var file := JSON.new()
		if file.parse(FileAccess.get_file_as_string(save_path)) == OK and file.data is Dictionary:
			var record: Dictionary = file.data
			var volume: Variant = record.get("master_volume")
			if volume is float or volume is int:
				master_volume = clampf(float(volume), 0.0, 1.0)
			if record.get("subtitles_enabled") is bool:
				subtitles_enabled = record.subtitles_enabled
			if record.get("reduced_motion") is bool:
				reduced_motion = record.reduced_motion
			if record.get("first_visit_guide_dismissed") is bool:
				first_visit_guide_dismissed = record.first_visit_guide_dismissed
	_apply_volume()


func set_master_volume(linear: float) -> void:
	master_volume = clampf(linear, 0.0, 1.0)
	_apply_volume()
	_save()


func set_subtitles_enabled(enabled: bool) -> void:
	subtitles_enabled = enabled
	subtitles_changed.emit(enabled)
	_save()


func set_reduced_motion(enabled: bool) -> void:
	reduced_motion = enabled
	reduced_motion_changed.emit(enabled)
	_save()


func set_first_visit_guide_dismissed(dismissed: bool) -> void:
	first_visit_guide_dismissed = dismissed
	_save()


func _apply_volume() -> void:
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(&"Master"), master_volume)


func _save() -> void:
	CheckpointFile.write(save_path, {
		"master_volume": master_volume,
		"subtitles_enabled": subtitles_enabled,
		"reduced_motion": reduced_motion,
		"first_visit_guide_dismissed": first_visit_guide_dismissed
	})

extends Control
## Set task_id on the inherited scene. Subclasses can render record() and submit semantic actions.

signal return_requested

@export var task_id := ""
var entry: Dictionary


func _ready() -> void:
	entry = GameStore.read_map_task(task_id)


func record() -> Dictionary:
	return GameStore.read_map_task(task_id).get("record", {})


func submit(op: String) -> bool:
	return GameStore.submit_map_task(task_id, op)


func leave() -> void:
	if return_requested.has_connections():
		return_requested.emit()
	else:
		get_tree().change_scene_to_file("res://scenes/ui/chapter_map.tscn")

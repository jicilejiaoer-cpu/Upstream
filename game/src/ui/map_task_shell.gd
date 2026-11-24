extends Control
## Set task_id on the inherited scene. Subclasses can render record() and submit semantic actions.

signal return_requested

@export var task_id := ""
var entry: Dictionary


func _ready() -> void:
	# A map that mounts this scene inside itself listens to return_requested.
	if TaskLink.active() != task_id:
		TaskLink.begin(task_id, {"home": "" if return_requested.has_connections() else "res://scenes/ui/chapter_map.tscn"})
	entry = TaskLink.entry()


func record() -> Dictionary:
	return TaskLink.entry().get("record", {})


func submit(op: String, args: Dictionary = {}) -> bool:
	return TaskLink.submit(op, args)


func leave() -> void:
	if return_requested.has_connections():
		return_requested.emit()
	else:
		TaskLink.leave()


func _exit_tree() -> void:
	if TaskLink.active() == task_id:
		TaskLink.end()

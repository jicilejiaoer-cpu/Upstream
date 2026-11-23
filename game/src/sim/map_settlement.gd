extends RefCounted
## One speculative map action. Calls record actual changes in program order.

var state: Dictionary
var id: String
var events: Array[Dictionary] = []
var valid := true


func _init(previous: Dictionary, source: String) -> void:
	state = previous.duplicate(true)
	id = source


func mark(key: String) -> void:
	if not state["tasks"].has(id) or not state["tasks"][id].has(key):
		valid = false
		return
	_write("task", key, state["tasks"][id][key], true)


func set_progress(key: String, value: int) -> void:
	match key:
		"clarity", "warmth":
			value = clampi(value, 0, 100)
		"tokens", "nextRebate":
			if value < 0:
				valid = false
				return
		"vetoes":
			if value < 0 or value > 2:
				valid = false
				return
		_:
			valid = false
			return
	_write("progress", key, state[key], value)


func add_progress(key: String, delta: int) -> void:
	if key not in ["clarity", "warmth", "tokens", "vetoes", "nextRebate"] or int(state[key]) < 0:
		valid = false
		return
	set_progress(key, int(state[key]) + delta)


func open_spring() -> void:
	_write("progress", "spring", state["spring"], true)


func set_node_level(level: int) -> void:
	if not state["nodes"].has(id):
		valid = false
		return
	_write("node", "level", state["nodes"][id], level)


func _write(group: String, key: String, old: Variant, value: Variant) -> void:
	if old == value:
		return
	var event := {"id": id, "group": group, "key": key, "before": old, "after": value}
	project(state, event)
	events.append(event)


static func project(target: Dictionary, event: Dictionary) -> void:
	match event["group"]:
		"task":
			target["tasks"][event["id"]][event["key"]] = event["after"]
		"node":
			target["nodes"][event["id"]] = event["after"]
		"progress":
			target[event["key"]] = event["after"]

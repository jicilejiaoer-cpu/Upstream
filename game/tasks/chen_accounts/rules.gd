extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const INITIAL_RECORD := {"compensation": false, "work_note": false, "done": false}


static func available(state: Dictionary) -> Array:
	var task: Dictionary = state["tasks"]["chen_accounts"]
	var ops := []
	for key in ["compensation", "work_note"]:
		if not task["done"] and not task[key]:
			ops.append(key)
	return ops


static func apply(tx: Settlement, op: String) -> void:
	tx.mark(op)
	var task: Dictionary = tx.state["tasks"][tx.id]
	if task["compensation"] and task["work_note"]:
		tx.set_progress("warmth", 35)
		tx.mark("done")
		tx.cue("chen_accounts_settled")

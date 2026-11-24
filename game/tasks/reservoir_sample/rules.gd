extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const INITIAL_RECORD := {"sampled": false, "done": false}


static func available(state: Dictionary) -> Array:
	var task: Dictionary = state["tasks"]["reservoir_sample"]
	if task["done"]:
		return []
	return ["file_record"] if task["sampled"] else ["sample"]


static func apply(tx: Settlement, op: String) -> void:
	tx.mark("sampled" if op == "sample" else "done")

extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const INITIAL_RECORD := {"sampled": false, "spot": "", "done": false}
const DEFAULT_SPOT := "LW-N1"


static func available(state: Dictionary) -> Array:
	var task: Dictionary = state["tasks"]["reservoir_sample"]
	if task["done"]:
		return []
	return ["file_record"] if task["sampled"] else ["sample"]


static func apply(tx: Settlement, op: String) -> void:
	if op == "sample":
		var spot := String(tx.args.get("spot", DEFAULT_SPOT)).strip_edges()
		if spot.is_empty():
			spot = DEFAULT_SPOT
		tx.mark("sampled")
		tx.note("spot", spot)
		return
	var current_spot := String(tx.state["tasks"]["reservoir_sample"].get("spot", ""))
	if current_spot.is_empty():
		current_spot = DEFAULT_SPOT
		tx.note("spot", current_spot)
	tx.mark("done")
	tx.cue("sample_filed", {"spot": current_spot})

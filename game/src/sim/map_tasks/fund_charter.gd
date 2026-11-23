extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const INITIAL_RECORD := {"pledged": false, "done": false}


static func available(state: Dictionary) -> Array:
	var task: Dictionary = state["tasks"]["fund_charter"]
	if task["done"]:
		return []
	if not task["pledged"]:
		return ["pledge"]
	return ["seal"] if state["tasks"]["chen_accounts"]["done"] else []


static func apply(tx: Settlement, op: String) -> void:
	if op == "pledge":
		tx.mark("pledged")
		return
	tx.mark("done")
	tx.set_progress("tokens", 6)
	tx.set_progress("vetoes", 2)
	tx.open_spring()

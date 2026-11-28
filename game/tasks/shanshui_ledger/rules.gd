extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const INITIAL_RECORD := {
	"evidence_placed": false,
	"items_checked": 0,
	"done": false,
}


static func available(state: Dictionary) -> Array:
	var task: Dictionary = state["tasks"]["shanshui_ledger"]
	if task["done"]:
		return []
	if task["evidence_placed"]:
		return ["seal_ledger"]
	return ["place_evidence"]


static func apply(tx: Settlement, op: String) -> void:
	if op == "place_evidence":
		tx.mark("evidence_placed")
		tx.note("items_checked", 3)
		return
	if op == "seal_ledger":
		tx.mark("done")
		tx.add_progress("tokens", 33)
		tx.cue("shanshui_funded", {"tokens": 33})

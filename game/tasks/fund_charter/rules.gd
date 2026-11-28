extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const INITIAL_RECORD := {"pledged": false, "done": false, "empathy": 0, "stance": "", "refusals": 0}


static func available(state: Dictionary) -> Array:
	var task: Dictionary = state["tasks"]["fund_charter"]
	if task["done"]:
		return []
	if not task["pledged"]:
		return ["pledge", "refuse"]
	return ["seal"]


static func apply(tx: Settlement, op: String) -> void:
	if op == "refuse":
		var count := int(tx.state["tasks"]["fund_charter"]["refusals"])
		tx.note("stance", "refused")
		tx.note("refusals", count + 1)
		return
	if op == "pledge":
		tx.mark("pledged")
		var empathy := clampi(int(tx.args.get("empathy", 0)), 0, 3)
		if empathy > 0:
			tx.note("empathy", empathy)
		var stance := String(tx.args.get("stance", ""))
		if not stance.is_empty():
			tx.note("stance", stance)
		return
	var saved_empathy := int(tx.state["tasks"]["fund_charter"]["empathy"])
	var final_empathy := clampi(int(tx.args.get("empathy", saved_empathy)), 0, 3)
	if final_empathy > saved_empathy:
		tx.note("empathy", final_empathy)
	tx.mark("done")
	tx.set_progress("vetoes", 2)
	tx.open_spring()
	if final_empathy >= 2 and int(tx.state["warmth"]) >= 0:
		tx.add_progress("warmth", 6)
	tx.cue("charter_sealed", {"empathy": final_empathy})

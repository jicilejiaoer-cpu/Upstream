extends RefCounted
## Per-level costs, requirements, immediate gains and total recurring yield in upstream.md IV.2.

const Settlement = preload("res://src/sim/map_settlement.gd")
const COST := 2
const LEVELS := {
	"bamboo": [
		{"waterMin": 0, "hearthMin": 0, "water": 25, "hearth": 10, "rebate": 0},
		{"waterMin": 31, "hearthMin": 0, "water": 15, "hearth": 15, "rebate": 2}],
	"school": [{"waterMin": 0, "hearthMin": 0, "water": 10, "hearth": 10, "rebate": 2}],
	"workshop": [{"waterMin": 0, "hearthMin": 31, "water": 5, "hearth": 20, "rebate": 2}],
	"tea_house": [
		{"waterMin": 61, "hearthMin": 0, "water": 10, "hearth": 15, "rebate": 2},
		{"waterMin": 0, "hearthMin": 61, "water": 15, "hearth": 15, "rebate": 3}],
}


static func offer(state: Dictionary, id: String) -> Dictionary:
	var level: int = state["nodes"][id]
	if level >= LEVELS[id].size():
		return {}
	return LEVELS[id][level]


static func available(state: Dictionary, id: String) -> Array:
	var next := offer(state, id)
	if next.is_empty() or not state["spring"] or state["tokens"] < COST:
		return []
	if state["clarity"] < next["waterMin"] or state["warmth"] < next["hearthMin"]:
		return []
	return ["level_%d" % (int(state["nodes"][id]) + 1)]


static func apply(tx: Settlement) -> void:
	var level: int = tx.state["nodes"][tx.id]
	var current_rebate: int = 0 if level == 0 else LEVELS[tx.id][level - 1]["rebate"]
	var next := offer(tx.state, tx.id)
	tx.add_progress("tokens", -COST)
	tx.set_node_level(level + 1)
	tx.add_progress("clarity", next["water"])
	tx.add_progress("warmth", next["hearth"])
	tx.add_progress("nextRebate", int(next["rebate"]) - current_rebate)

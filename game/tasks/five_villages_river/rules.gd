extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const VILLAGES := ["wangweishan", "hushan", "cibi", "qingbo"]
const TEAMS := ["chen_wang_lin", "jiang_zhang_principal", "afen_zhou_ajie", "kang_liping_manager"]
const RELICS := ["cleaver", "slope_deed", "ruler", "water_bottles", "cedar_plaque", "veto_seal", "copper_basket", "cohabit_pact"]
const ALL_RELICS := 255
const CLASS_I_WATER := 86
const THRIVING_WARMTH := 85
const INITIAL_RECORD := {
	"relic_mask": 0,
	"villages_convened": false,
	"ending_tier": "",
	"ending_clarity": 0,
	"ending_warmth": 0,
	"ending_tokens": 0,
	"ending_vetoes": 0,
	"ending_rebate": 0,
	"done": false,
}


static func available(state: Dictionary) -> Array:
	var record: Dictionary = state["tasks"]["five_villages_river"]
	if record["done"]:
		return []
	if record["villages_convened"] and record["relic_mask"] == ALL_RELICS:
		return ["seal_shanshui_v2"]
	return ["convene_villages"]


static func apply(tx: Settlement, op: String) -> void:
	var record: Dictionary = tx.state["tasks"][tx.id]
	match op:
		"convene_villages":
			var village := VILLAGES.find(tx.args.get("village"))
			var relic := RELICS.find(tx.args.get("relic"))
			if village < 0 or relic < 0 or tx.args.get("team") != TEAMS[village]:
				return
			var mask := int(record["relic_mask"])
			var previous_villages := (1 << (2 * village)) - 1
			if (mask & previous_villages) != previous_villages or (relic >> 1) != village:
				return
			var next_mask := mask | (1 << relic)
			tx.note("relic_mask", next_mask)
			if next_mask == ALL_RELICS:
				tx.mark("villages_convened")
		"seal_shanshui_v2":
			if not tx.args.is_empty():
				return
			var clarity := int(tx.state["clarity"])
			var warmth := int(tx.state["warmth"])
			var ending := "lesson_in_waves"
			if clarity >= CLASS_I_WATER:
				ending = "true_upstream" if warmth >= THRIVING_WARMTH else "clear_guardian"
			tx.note("ending_clarity", clarity)
			tx.note("ending_warmth", warmth)
			tx.note("ending_tokens", int(tx.state["tokens"]))
			tx.note("ending_vetoes", int(tx.state["vetoes"]))
			tx.note("ending_rebate", int(tx.state["nextRebate"]))
			tx.note("ending_tier", ending)
			tx.mark("done")
			tx.cue("five_villages_signed", {"ending": ending})

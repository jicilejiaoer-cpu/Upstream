extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")

const INITIAL_RECORD := {
	"motion_algae": "", "seed_grant": false, "motion_camping": "", "motion_firefly": "",
	"built_bamboo": 0, "built_school": 0, "built_workshop": 0, "built_teahouse": 0,
	"ending": "", "done": false,
}

const ALGAE := {
	"monitor_pilot": {"clarity": 8, "warmth": 6},
	"strict_ban": {"clarity": 10, "warmth": 2},
	"buffer_negotiate": {"clarity": 5, "warmth": 8},
}
const CAMPING := {
	"veto": {"vetoes": -1, "clarity": 16, "tokens": 2},
	"pact": {"clarity": 10, "warmth": 10, "tokens": 2},
	"commercial": {"tokens": 4, "warmth": 6, "clarity": -12},
}
const FIREFLY := {
	"darksky": {"clarity": 14, "warmth": 14, "nextRebate": 3},
	"lightshow": {"tokens": 4, "clarity": -10},
}
const BUILDINGS := {
	"bamboo": {"tokens": -2, "clarity": 18, "warmth": 8, "nextRebate": 2},
	"school": {"tokens": -2, "clarity": 10, "warmth": 12, "nextRebate": 2},
	"workshop": {"tokens": -2, "clarity": 6, "warmth": 18, "nextRebate": 2},
	"teahouse": {"tokens": -2, "clarity": 12, "warmth": 14, "nextRebate": 3},
}


## Rebuild the tabletop ledger from persisted votes and wooden buildings. Older
## records have exactly these fields, so reopening or retrying cannot add a grant.
static func projection(record: Dictionary) -> Dictionary:
	var seeded := bool(record.get("seed_grant", false))
	var figures := {"tokens": 33 if seeded else 0, "vetoes": 2 if seeded else 0, "clarity": 20, "warmth": 35, "nextRebate": 0}
	var effects := [
		ALGAE.get(record.get("motion_algae", ""), {}),
		CAMPING.get(record.get("motion_camping", ""), {}),
		FIREFLY.get(record.get("motion_firefly", ""), {}),
	]
	for building: String in BUILDINGS:
		if int(record.get("built_" + building, 0)) > 0:
			effects.append(BUILDINGS[building])
	for effect: Dictionary in effects:
		for key: String in effect:
			figures[key] += int(effect[key])
	figures.clarity = clampi(figures.clarity, 0, 100)
	figures.warmth = clampi(figures.warmth, 0, 100)
	return figures


static func available(state: Dictionary) -> Array:
	var record: Dictionary = state.tasks.watershed_council
	if record.done:
		return []
	if record.motion_algae == "":
		return ["deliberate_algae"]
	if not record.seed_grant:
		return ["seed_grant"]
	var figures := projection(record)
	var ops := []
	if record.motion_camping == "":
		if figures.vetoes > 0:
			ops.append("veto_camping")
		ops.append_array(["pact_camping", "commercial_camping"])
	if record.motion_firefly == "":
		ops.append_array(["darksky_firefly", "lightshow_firefly"])
	if figures.tokens >= 2:
		if not record.built_bamboo:
			ops.append("build_bamboo")
		if not record.built_school:
			ops.append("build_school")
		if not record.built_workshop and figures.warmth >= 31:
			ops.append("build_workshop")
		if not record.built_teahouse and figures.clarity >= 50:
			ops.append("build_teahouse")
	if record.motion_camping != "" and record.motion_firefly != "":
		ops.append("conclude_council")
	return ops


static func ending_for(figures: Dictionary) -> String:
	if figures.clarity >= 85 and figures.warmth >= 75:
		return "mirror_harmony"
	return "emerald_steward" if figures.clarity >= 65 else "fragile_balance"


static func apply(tx: Settlement, op: String) -> void:
	match op:
		"deliberate_algae":
			var stance := String(tx.args.get("stance", "monitor_pilot"))
			tx.note("motion_algae", stance if ALGAE.has(stance) else "monitor_pilot")
		"seed_grant":
			tx.mark("seed_grant")
		"veto_camping", "pact_camping", "commercial_camping":
			tx.note("motion_camping", op.trim_suffix("_camping"))
		"darksky_firefly", "lightshow_firefly":
			tx.note("motion_firefly", op.trim_suffix("_firefly"))
		"build_bamboo", "build_school", "build_workshop", "build_teahouse":
			tx.note("built_" + op.trim_prefix("build_"), 1)
		"conclude_council":
			tx.note("ending", ending_for(projection(tx.state.tasks[tx.id])))
			tx.mark("done")

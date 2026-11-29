extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const CONCERNS := {"cost": 1, "accounts": 2, "free_rider": 4}
const CLAUSES := [
	{"id": "rebate", "approved": "tiered_voluntary", "objections": ["fixed_levy", "no_ledger"]},
	{"id": "green", "approved": "green_checks", "objections": ["unverified"]},
	{"id": "access", "approved": "map_and_accounts", "objections": ["unlisted"]},
]
const INITIAL_RECORD := {
	"concern_mask": 0,
	"merchants_surveyed": false,
	"clause_count": 0,
	"objection_mask": 0,
	"pact_drafted": false,
	"branded": false,
	"sealed": false,
	"wall_hung": false,
	"door_hung": false,
	"done": false,
}


static func available(state: Dictionary) -> Array:
	var record: Dictionary = state["tasks"]["good_neighbor_pact"]
	if record["done"]:
		return []
	if not record["merchants_surveyed"]:
		return ["survey_merchants"]
	if not record["pact_drafted"]:
		return ["draft_pact"]
	if record["wall_hung"] and int(state["warmth"]) < 0:
		return []
	return ["hang_plaque"]


static func apply(tx: Settlement, op: String) -> void:
	var record: Dictionary = tx.state["tasks"][tx.id]
	match op:
		"survey_merchants":
			var concern: Variant = tx.args.get("concern")
			if CONCERNS.has(concern):
				var mask := int(record["concern_mask"]) | int(CONCERNS[concern])
				tx.note("concern_mask", mask)
				if mask == 7:
					tx.mark("merchants_surveyed")
		"draft_pact":
			var count: int = record["clause_count"]
			if count < 0 or count >= CLAUSES.size():
				return
			var clause: Dictionary = CLAUSES[count]
			if tx.args.get("clause") != clause.id:
				return
			var choice: Variant = tx.args.get("choice")
			if choice in clause.objections:
				tx.note("objection_mask", int(record["objection_mask"]) | (1 << count))
			elif choice == clause.approved:
				tx.note("clause_count", count + 1)
				if count + 1 == CLAUSES.size():
					tx.mark("pact_drafted")
		"hang_plaque":
			match tx.args.get("step"):
				"brand":
					tx.mark("branded")
				"seal":
					if record["branded"]:
						tx.mark("sealed")
				"wall":
					if record["sealed"]:
						tx.mark("wall_hung")
				"door":
					if record["wall_hung"]:
						var payout := 7 + int(tx.state["nextRebate"])
						tx.mark("door_hung")
						tx.mark("done")
						tx.add_progress("tokens", payout)
						tx.add_progress("nextRebate", 5)
						tx.add_progress("clarity", 10)
						tx.add_progress("warmth", 6)
						tx.cue("neighbor_pact_hung", {"merchants": 60, "tokens": payout})

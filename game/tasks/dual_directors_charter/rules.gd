extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const COST := 5
const DIRECTORS := {"environment": 1, "aesthetics": 2}
const INITIAL_RECORD := {
	"map_inspected": false,
	"phase_two_expanded": false,
	"seal_mask": 0,
	"directors_signed": false,
	"bus_boarded": false,
	"creek_arrived": false,
	"done": false,
}


static func available(state: Dictionary) -> Array:
	var record: Dictionary = state["tasks"]["dual_directors_charter"]
	if record["done"]:
		return []
	if not record["phase_two_expanded"]:
		return [] if record["map_inspected"] and int(state["tokens"]) < COST else ["expand_phase_two"]
	if not record["directors_signed"]:
		return ["sign_directors"]
	return ["watch_fireflies"]


static func apply(tx: Settlement, op: String) -> void:
	var record: Dictionary = tx.state["tasks"][tx.id]
	match op:
		"expand_phase_two":
			match tx.args.get("step"):
				"inspect":
					tx.mark("map_inspected")
				"fund":
					if record["map_inspected"] and int(tx.state["tokens"]) >= COST:
						tx.add_progress("tokens", -COST)
						tx.mark("phase_two_expanded")
		"sign_directors":
			var director: Variant = tx.args.get("director")
			if DIRECTORS.has(director):
				var mask := int(record["seal_mask"]) | int(DIRECTORS[director])
				tx.note("seal_mask", mask)
				if mask == 3:
					tx.mark("directors_signed")
		"watch_fireflies":
			match tx.args.get("step"):
				"board":
					tx.mark("bus_boarded")
				"arrive":
					if record["bus_boarded"]:
						tx.mark("creek_arrived")
				"observe":
					if record["creek_arrived"]:
						var rebate := int(tx.state["nextRebate"])
						tx.add_progress("clarity", 8)
						if int(tx.state["warmth"]) >= 0:
							tx.add_progress("warmth", 2)
						if rebate > 0:
							tx.add_progress("tokens", rebate)
						tx.mark("done")
						tx.cue("fireflies_returned")

extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const EVIDENCE := {"litter": 1, "sample": 2, "habitat": 4}
const CLEANUP_COST := 12
const STORM_WATER_PENALTY := 6
const STORM_REBATE_PENALTY := 3
const RECTIFY_WATER_RECOVERY := 4
const INITIAL_RECORD := {
	"evidence_mask": 0,
	"crisis_inspected": false,
	"ajie_guided": false,
	"ajie_mode": "",
	"compromise_accepted": false,
	"storm_applied": false,
	"veto_stamped": false,
	"resolution": "",
	"done": false,
}


static func available(state: Dictionary) -> Array:
	var record: Dictionary = state["tasks"]["viral_weekend"]
	if record["done"]:
		return []
	if not record["crisis_inspected"]:
		return ["inspect_crisis"]
	if not record["ajie_guided"]:
		return ["guide_ajie"] if int(state["warmth"]) >= 0 else []
	if record["compromise_accepted"] and int(state["tokens"]) < CLEANUP_COST:
		return []
	return ["veto_camp"]


static func apply(tx: Settlement, op: String) -> void:
	var record: Dictionary = tx.state["tasks"][tx.id]
	match op:
		"inspect_crisis":
			var evidence: Variant = tx.args.get("evidence")
			if EVIDENCE.has(evidence):
				var mask := int(record["evidence_mask"]) | int(EVIDENCE[evidence])
				tx.note("evidence_mask", mask)
				if mask == 7:
					tx.mark("crisis_inspected")
		"guide_ajie":
			var choice: Variant = tx.args.get("choice")
			if choice in ["appointment_guide", "ban_filming"]:
				tx.note("ajie_mode", choice)
				tx.mark("ajie_guided")
				tx.add_progress("warmth", 5 if choice == "appointment_guide" else -4)
		"veto_camp":
			match tx.args.get("choice"):
				"cast_veto":
					if record["compromise_accepted"] or int(tx.state["vetoes"]) <= 0:
						return
					tx.add_progress("vetoes", -1)
					tx.add_progress("clarity", 10)
					tx.mark("veto_stamped")
					tx.note("resolution", "cast_veto")
					tx.mark("done")
					tx.cue("ecological_veto_stamped", {"vetoes_left": int(tx.state["vetoes"])})
				"compromise":
					if record["compromise_accepted"]:
						return
					tx.mark("compromise_accepted")
					tx.mark("storm_applied")
					tx.add_progress("clarity", -STORM_WATER_PENALTY)
					var rebate_loss := mini(STORM_REBATE_PENALTY, int(tx.state["nextRebate"]))
					if rebate_loss > 0:
						tx.add_progress("nextRebate", -rebate_loss)
				"compromise_rectify":
					if record["compromise_accepted"] and int(tx.state["tokens"]) >= CLEANUP_COST:
						tx.add_progress("tokens", -CLEANUP_COST)
						if record["storm_applied"]:
							tx.add_progress("clarity", RECTIFY_WATER_RECOVERY)
						else:
							# Legacy saves recorded compromise before storm penalties existed; apply net delta.
							tx.add_progress("clarity", RECTIFY_WATER_RECOVERY - STORM_WATER_PENALTY)
							var rebate_loss := mini(STORM_REBATE_PENALTY, int(tx.state["nextRebate"]))
							if rebate_loss > 0:
								tx.add_progress("nextRebate", -rebate_loss)
							tx.mark("storm_applied")
						tx.note("resolution", "compromise_rectify")
						tx.mark("done")

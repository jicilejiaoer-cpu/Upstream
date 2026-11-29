extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const ISSUES := {"noise": 1, "poster": 2, "operations": 4}
const DISHES := {"bamboo_pork": 1, "honey_cake": 2, "sourdough": 4, "spring_tea": 8}
const TERMS := {"quiet": 1, "elder_seats": 2, "volunteer": 4}
const INITIAL_RECORD := {
	"friction_mask": 0,
	"frictions_resolved": false,
	"dish_mask": 0,
	"history_heard": false,
	"term_mask": 0,
	"dinner_shared": false,
	"course_mask": 0,
	"done": false,
}


static func available(state: Dictionary) -> Array:
	var record: Dictionary = state["tasks"]["longwuli_home"]
	if record["done"]:
		return []
	if not record["frictions_resolved"]:
		return ["resolve_frictions"]
	if int(state["warmth"]) < 0:
		return []
	return ["hire_manager"] if record["dinner_shared"] else ["share_dinner"]


static func apply(tx: Settlement, op: String) -> void:
	var record: Dictionary = tx.state["tasks"][tx.id]
	match op:
		"resolve_frictions":
			var issue: Variant = tx.args.get("issue")
			if ISSUES.has(issue):
				var mask := int(record["friction_mask"]) | int(ISSUES[issue])
				tx.note("friction_mask", mask)
				if mask == 7:
					tx.mark("frictions_resolved")
		"share_dinner":
			match tx.args.get("step"):
				"serve":
					var dish: Variant = tx.args.get("dish")
					if DISHES.has(dish):
						tx.note("dish_mask", int(record["dish_mask"]) | int(DISHES[dish]))
				"listen":
					if record["dish_mask"] == 15:
						tx.mark("history_heard")
				"term":
					var term: Variant = tx.args.get("term")
					if record["history_heard"] and TERMS.has(term):
						tx.note("term_mask", int(record["term_mask"]) | int(TERMS[term]))
				"sign":
					if record["history_heard"] and record["term_mask"] == 7:
						tx.mark("dinner_shared")
						tx.add_progress("warmth", 5)
		"hire_manager":
			match tx.args.get("step"):
				"course":
					match [tx.args.get("night"), tx.args.get("lesson")]:
						["wednesday", "craft"]:
							tx.note("course_mask", int(record["course_mask"]) | 1)
						["friday", "digital"]:
							tx.note("course_mask", int(record["course_mask"]) | 2)
				"hire":
					if record["course_mask"] == 3:
						tx.add_progress("warmth", 3)
						tx.add_progress("tokens", 12)
						tx.mark("done")
						tx.cue("new_villagers_settled")

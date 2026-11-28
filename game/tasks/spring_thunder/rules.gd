extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const INITIAL_RECORD := {
	"xiaolin_choice": "",
	"chen_settled": false,
	"chen_choice": "",
	"liping_hired": false,
	"done": false,
}
const PAYMENT := 2


static func available(state: Dictionary) -> Array:
	var record: Dictionary = state["tasks"]["spring_thunder"]
	if record["done"]:
		return []
	if record["liping_hired"]:
		return ["retest_water"]
	if int(state["warmth"]) < 0:
		return []
	if record["xiaolin_choice"] == "":
		# Reporting the unopened bag remains possible without an advance.
		return ["patrol_xiaolin"]
	if int(state["tokens"]) < PAYMENT:
		return []
	if not record["chen_settled"]:
		return ["settle_chen_loan"]
	return ["hire_liping"]


static func apply(tx: Settlement, op: String) -> void:
	match op:
		"patrol_xiaolin":
			match tx.args.get("choice"):
				"advance":
					if int(tx.state["tokens"]) < PAYMENT:
						return
					tx.add_progress("tokens", -PAYMENT)
					tx.add_progress("warmth", 5)
				"report":
					tx.add_progress("warmth", -4)
				_:
					return
			tx.note("xiaolin_choice", tx.args["choice"])
		"settle_chen_loan":
			var choice: Variant = tx.args.get("choice", "charter_fleet")
			if choice not in ["charter_fleet", "buyout_force"]:
				return
			tx.add_progress("tokens", -PAYMENT)
			tx.add_progress("warmth", 2 if choice == "charter_fleet" else -2)
			tx.note("chen_choice", choice)
			tx.mark("chen_settled")
		"hire_liping":
			tx.add_progress("tokens", -PAYMENT)
			tx.add_progress("warmth", 1)
			tx.mark("liping_hired")
		"retest_water":
			tx.add_progress("clarity", 32)
			tx.mark("done")
			tx.cue("pesticide_banned", {"households": 43})

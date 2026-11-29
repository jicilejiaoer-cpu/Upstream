extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const COST := 4
const MATERIALS := ["bamboo", "clay", "tile"]
const INITIAL_RECORD := {
	"beam_inspected": false,
	"craft_agreed": false,
	"approach": "",
	"joints_aligned": 0,
	"beam_repaired": false,
	"bamboo_shelved": false,
	"clay_shelved": false,
	"tile_shelved": false,
	"done": false,
}


static func available(state: Dictionary) -> Array:
	var record: Dictionary = state["tasks"]["east_hall_beam"]
	if record["done"]:
		return []
	if not record["beam_inspected"]:
		return ["inspect_beam"]
	if int(state["warmth"]) < 0:
		return []
	if not record["craft_agreed"]:
		return ["negotiate_craft"]
	if _shelf_full(record) and int(state["tokens"]) < COST:
		return []
	return ["raise_beam"]


static func apply(tx: Settlement, op: String) -> void:
	match op:
		"inspect_beam":
			tx.mark("beam_inspected")
		"negotiate_craft":
			var choice: Variant = tx.args.get("choice")
			if choice not in ["respect_craft", "contract_push"]:
				return
			tx.note("approach", choice)
			tx.mark("craft_agreed")
			tx.add_progress("warmth", 8 if choice == "respect_craft" else 2)
		"raise_beam":
			_restore_hall(tx)


static func _restore_hall(tx: Settlement) -> void:
	var record: Dictionary = tx.state["tasks"][tx.id]
	match tx.args.get("step"):
		"align":
			var index: Variant = tx.args.get("index")
			if index is int and index == record["joints_aligned"] + 1 and index <= 3:
				tx.note("joints_aligned", index)
		"repair":
			if record["joints_aligned"] == 3 and tx.args.get("method") == "dovetail":
				tx.mark("beam_repaired")
		"shelve":
			var material: Variant = tx.args.get("material")
			if record["beam_repaired"] and material in MATERIALS:
				tx.mark("%s_shelved" % material)
		"seal":
			if not _shelf_full(record) or int(tx.state["tokens"]) < COST:
				return
			tx.add_progress("tokens", -COST)
			tx.add_progress("warmth", 4)
			tx.mark("done")
			tx.cue("library_beam_raised")


static func _shelf_full(record: Dictionary) -> bool:
	return record["bamboo_shelved"] and record["clay_shelved"] and record["tile_shelved"]

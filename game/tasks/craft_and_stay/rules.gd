extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const MAKER_WARMTH := {6: 3, 7: 5, 8: 6}
const INITIAL_RECORD := {
	"wire_count": 0,
	"maker_share": 0,
	"workshop_share": 0,
	"forest_share": 0,
	"basket_created": false,
	"concrete_reviewed": false,
	"eco_selected": false,
	"filter_count": 0,
	"homestay_eco": false,
	"done": false,
}


static func available(state: Dictionary) -> Array:
	var record: Dictionary = state["tasks"]["craft_and_stay"]
	if record["done"] or int(state["warmth"]) < 0:
		return []
	if not record["basket_created"]:
		return ["co_create_basket"]
	if not record["homestay_eco"]:
		return ["upgrade_homestay"]
	return ["open_market"]


static func apply(tx: Settlement, op: String) -> void:
	var record: Dictionary = tx.state["tasks"][tx.id]
	match op:
		"co_create_basket":
			match tx.args.get("step"):
				"thread":
					_install_next(tx, "wire_count")
				"split":
					if record["wire_count"] == 3:
						_sign_split(tx)
		"upgrade_homestay":
			match tx.args.get("step"):
				"proposal":
					if record["eco_selected"]:
						return
					match tx.args.get("choice"):
						"concrete_lot":
							tx.mark("concrete_reviewed")
						"eco_septic":
							tx.mark("eco_selected")
				"connect":
					if record["eco_selected"]:
						_install_next(tx, "filter_count")
				"plaque":
					if record["eco_selected"] and record["filter_count"] == 3:
						tx.mark("homestay_eco")
						tx.add_progress("warmth", 3)
						tx.add_progress("tokens", 4)
		"open_market":
			if tx.args.get("step") == "light":
				tx.add_progress("warmth", 2)
				tx.mark("done")
				tx.cue("craft_market_opened")


static func _install_next(tx: Settlement, field: String) -> void:
	var index: Variant = tx.args.get("index")
	var count: int = tx.state["tasks"][tx.id][field]
	if index is int and count >= 0 and count < 3 and index == count + 1:
		tx.note(field, index)


static func split_rewards(maker: int, workshop: int, forest: int) -> Dictionary:
	# Each ticket represents ten shares. The makers keep a majority, with a share for each fund.
	if maker < 6 or maker > 8 or workshop < 1 or workshop > 3 or forest < 1 or forest > 3:
		return {}
	if maker + workshop + forest != 10:
		return {}
	return {
		"warmth": int(MAKER_WARMTH[maker]),
		"tokens": 2 + workshop,
		"rebate": forest - 1,
	}


static func _sign_split(tx: Settlement) -> void:
	var maker: Variant = tx.args.get("maker")
	var workshop: Variant = tx.args.get("workshop")
	var forest: Variant = tx.args.get("forest")
	if not (maker is int and workshop is int and forest is int):
		return
	var rewards := split_rewards(maker, workshop, forest)
	if rewards.is_empty():
		return
	tx.note("maker_share", maker)
	tx.note("workshop_share", workshop)
	tx.note("forest_share", forest)
	tx.mark("basket_created")
	tx.add_progress("warmth", int(rewards["warmth"]))
	tx.add_progress("tokens", int(rewards["tokens"]))
	if int(rewards["rebate"]) > 0:
		tx.add_progress("nextRebate", int(rewards["rebate"]))

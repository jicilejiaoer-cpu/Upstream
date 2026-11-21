class_name SimEffects
extends RefCounted
## Event card scheduling and Effect interpreter per docs/spec.md.

const Config = preload("res://src/sim/config.gd")

const DEFAULT_CARD_EFFECTS: Dictionary = {
	"E01": {
		"a": [
			{"op": "loadMultNext", "value": 0.7},
			{"op": "horizonAll", "value": -0.5},
		],
		"b": [
			{"op": "fund", "value": -3.0},
			{"op": "priceMod", "mul": 0.95},
		],
		"c": [
			{"op": "fund", "value": -1.0},
			{"op": "flag", "name": "monitoring"},
		],
	},
	"E02": {
		"a": [
			{"op": "contractMode", "value": "buyout"},
		],
		"b": [
			{"op": "contractMode", "value": "trust"},
			{"op": "horizonAll", "value": 0.5},
		],
		"c": [
			{"op": "contractMode", "value": "lease"},
		],
	},
	"E04": {
		"a": [
			{"op": "guardSlots", "value": 2},
			{"op": "flag", "name": "monitoring"},
		],
		"b": [
			{"op": "fixedPerRound", "value": -1.5},
			{"op": "defectMult", "mul": 0.5},
			{"op": "flag", "name": "monitoring"},
			{"op": "horizonAll", "value": -0.25},
		],
		"c": [
			{"op": "fixedPerRound", "value": -0.5},
			{"op": "defectMult", "mul": 0.8},
			{"op": "flag", "name": "monitoring"},
			{"op": "horizonAll", "value": 0.25},
		],
	},
	"E06": {
		"a": [
			{"op": "horizonTarget", "value": -1.0},
			{"op": "skipTargetPayment"},
			{"op": "defectMult", "mul": 0.8},
		],
		"b": [
			{"op": "horizonTarget", "value": -2.0},
			{"op": "evictTarget"},
			{"op": "horizonNeighborsOfTarget", "value": -0.5},
		],
		"c": [
			{"op": "fund", "value": -3.0},
			{"op": "horizonTarget", "value": 1.5},
			{"op": "hireTargetIfSlot"},
			{"op": "horizonId", "id": "h03", "value": -0.5},
		],
	},
	"E05": {
		"a": [
			{"op": "flag", "name": "dataPublic"},
			{"op": "horizonAll", "value": 0.5},
			{"op": "horizonAllIfFlag", "flag": "monitoring", "value": 0.5},
		],
		"b": [
			{"op": "horizonAll", "value": -0.25},
		],
		"c": [
			{"op": "flag", "name": "dataPublicDelayed"},
		],
	},
}


static func card_for_round(state: Dictionary) -> String:
	var r: int = int(state["round"])
	var drawn: Array = state.get("cardsDrawn", [])
	var has_detected: bool = state.get("lastDetected") != null and not String(state.get("lastDetected")).is_empty()
	match r:
		1:
			return "" if "E01" in drawn else "E01"
		2:
			return "" if "E02" in drawn else "E02"
		3:
			return "" if "E04" in drawn else "E04"
		4:
			if has_detected and not ("E06" in drawn):
				return "E06"
			return "" if "E05" in drawn else "E05"
		5:
			if not ("E05" in drawn):
				return "E05"
			if has_detected and not ("E06" in drawn):
				return "E06"
			return ""
		_:
			return ""


static func effects_for_option(card_id: String, option_key: String, cards_catalog: Dictionary = {}) -> Array:
	if cards_catalog.has(card_id):
		var card: Dictionary = cards_catalog[card_id]
		for opt: Dictionary in card.get("options", []):
			if String(opt.get("key", "")) == option_key:
				return opt.get("effects", [])
	if DEFAULT_CARD_EFFECTS.has(card_id) and DEFAULT_CARD_EFFECTS[card_id].has(option_key):
		return DEFAULT_CARD_EFFECTS[card_id][option_key]
	return []


static func apply_card_choice(state: Dictionary, card_id: String, option_key: String, cards_catalog: Dictionary = {}) -> void:
	var effects: Array = effects_for_option(card_id, option_key, cards_catalog)
	apply_effects(state, effects)
	var drawn: Array = state["cardsDrawn"]
	if not (card_id in drawn):
		drawn.append(card_id)


static func apply_effects(state: Dictionary, effects: Array) -> void:
	var target_variant: Variant = state.get("lastDetected")
	var target_id: String = "" if target_variant == null else String(target_variant)
	var households: Dictionary = state["households"]
	for effect: Dictionary in effects:
		var op: String = String(effect.get("op", ""))
		match op:
			"fund":
				state["fund"] = maxf(0.0, float(state["fund"]) + float(effect["value"]))
			"fixedPerRound":
				state["fixedPerRound"] = float(state["fixedPerRound"]) + float(effect["value"])
			"horizonAll":
				var delta: float = float(effect["value"])
				for id: String in Config.HOUSEHOLD_IDS:
					households[id]["horizon"] = Config.clamp_horizon(float(households[id]["horizon"]) + delta)
			"horizonAllIfFlag":
				var flag_name: String = String(effect["flag"])
				if bool(state["flags"].get(flag_name, false)):
					var delta_flag: float = float(effect["value"])
					for id: String in Config.HOUSEHOLD_IDS:
						households[id]["horizon"] = Config.clamp_horizon(float(households[id]["horizon"]) + delta_flag)
			"horizonId":
				var id_key: String = String(effect["id"])
				if households.has(id_key):
					households[id_key]["horizon"] = Config.clamp_horizon(float(households[id_key]["horizon"]) + float(effect["value"]))
			"horizonTarget":
				if not target_id.is_empty() and households.has(target_id):
					households[target_id]["horizon"] = Config.clamp_horizon(float(households[target_id]["horizon"]) + float(effect["value"]))
			"horizonNeighborsOfTarget":
				if not target_id.is_empty() and Config.NEIGHBORS.has(target_id):
					var n_delta: float = float(effect["value"])
					for n_id: String in Config.NEIGHBORS[target_id]:
						households[n_id]["horizon"] = Config.clamp_horizon(float(households[n_id]["horizon"]) + n_delta)
			"loadMultNext":
				state["loadMultNext"] = float(effect["value"])
			"priceMod":
				state["priceMod"] = float(state["priceMod"]) * float(effect["mul"])
			"defectMult":
				state["defectMult"] = float(state["defectMult"]) * float(effect["mul"])
			"contractMode":
				state["contractMode"] = String(effect["value"])
			"guardSlots":
				state["guardSlots"] = int(state["guardSlots"]) + int(effect["value"])
			"flag":
				var f_name: String = String(effect["name"])
				state["flags"][f_name] = true
			"skipTargetPayment":
				if not target_id.is_empty():
					var skips: Array = state["skipPaymentIds"]
					if not (target_id in skips):
						skips.append(target_id)
			"evictTarget":
				if not target_id.is_empty() and households.has(target_id):
					var th: Dictionary = households[target_id]
					th["evicted"] = true
					th["signed"] = null
					th["guard"] = false
			"hireTargetIfSlot":
				if not target_id.is_empty() and households.has(target_id):
					var th2: Dictionary = households[target_id]
					if int(state["guardSlots"]) > 0 and not bool(th2["guard"]) and not bool(th2["evicted"]):
						th2["guard"] = true
						state["guardSlots"] = int(state["guardSlots"]) - 1
						var t_cfg: Dictionary = Config.household_config(target_id)
						if String(t_cfg["need"]["kind"]) == "job" and not bool(th2["needResolved"]):
							th2["needResolved"] = true
							th2["horizon"] = Config.clamp_horizon(float(th2["horizon"]) + float(Config.HORIZON["helpNeed"]))
			_:
				push_error("Unknown effect op: %s" % op)

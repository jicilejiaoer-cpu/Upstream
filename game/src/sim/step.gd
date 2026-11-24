class_name SimStep
extends RefCounted
## Pure state-transition entry point for Upstream simulation per docs/spec.md.

const Config = preload("res://src/sim/config.gd")
const Types = preload("res://src/sim/types.gd")
const Rng = preload("res://src/sim/rng.gd")
const Negotiate = preload("res://src/sim/negotiate.gd")
const Effects = preload("res://src/sim/effects.gd")
const Settle = preload("res://src/sim/settle.gd")
const Selectors = preload("res://src/sim/selectors.gd")
const Endings = preload("res://src/sim/endings.gd")
const Roundtable = preload("res://src/sim/roundtable.gd")
const MarketDay = preload("res://src/sim/market_day.gd")
const ChapterMap = preload("res://src/sim/chapter_map.gd")


static func initial_state(seed_value: int) -> Dictionary:
	return Types.initial_state(seed_value)


static func card_for_round(state: Dictionary) -> String:
	return Effects.card_for_round(state)


static func avg_horizon(state: Dictionary) -> float:
	return Selectors.avg_horizon(state)


static func water_class_of(c: float) -> int:
	return Selectors.water_class_of(c)


static func ending_of(state: Dictionary) -> String:
	return Endings.ending_of(state)


static func ledger_lines(state: Dictionary, ledger_entries: Array) -> Array[Dictionary]:
	return Endings.ledger_lines(state, ledger_entries)


static func world_view(state: Dictionary, night_override: bool = false) -> Dictionary:
	return Selectors.world_view(state, night_override)


static func step(state: Dictionary, action: Dictionary, rng: Rng = null, cards_catalog: Dictionary = {}) -> Dictionary:
	var next: Dictionary = Types.clone_state(state)
	var use_rng: Rng = rng if rng != null else Rng.new(int(next.get("rngState", next.get("seed", 1))))
	var action_type: String = String(action.get("type", ""))
	var offer_result: Variant = null
	var report: Variant = null
	var result_action: Variant = null
	var map_events: Array[Dictionary] = []

	match action_type:
		"mapTask":
			map_events = ChapterMap.settle(next, String(action.get("id", "")), String(action.get("op", "")), action.get("args", {}))
			result_action = not map_events.is_empty()
		"knock":
			var k_id: String = String(action.get("id", ""))
			if next["households"].has(k_id) and int(next["walkLeft"]) > 0:
				next["walkLeft"] = int(next["walkLeft"]) - 1
		"visit":
			var v_id: String = String(action.get("id", ""))
			var option: String = String(action.get("option", "ask"))
			if next["households"].has(v_id):
				var h: Dictionary = next["households"][v_id]
				if option == "ask":
					h["knowledge"] = mini(2, int(h["knowledge"]) + 1)
				elif option == "family":
					var cfg: Dictionary = Config.household_config(v_id)
					if String(cfg["need"]["kind"]) == "listen" and not bool(h["needResolved"]):
						h["needResolved"] = true
						h["horizon"] = Config.clamp_horizon(float(h["horizon"]) + float(Config.HORIZON["helpNeed"]))
		"offer":
			var o_id: String = String(action.get("id", ""))
			if next["households"].has(o_id):
				offer_result = Negotiate.apply_offer(
					next,
					o_id,
					float(action.get("tier", 1.0)),
					bool(action.get("helpNeed", false)),
					bool(action.get("guard", false))
				)
		"acceptCounter":
			var c_id: String = String(action.get("id", ""))
			if next["households"].has(c_id):
				offer_result = Negotiate.apply_accept_counter(next, c_id, float(action.get("tier", 1.0)))
		"chooseCard":
			var card_id: String = String(action.get("cardId", ""))
			var opt_key: String = String(action.get("option", "a"))
			Effects.apply_card_choice(next, card_id, opt_key, cards_catalog)
		"interlude":
			var choice: String = String(action.get("choice", "go"))
			var h02: Dictionary = next["households"]["h02"]
			next["interludeChoice"] = choice
			next["interludeDone"] = true
			if h02["signed"] != null:
				if choice == "go":
					h02["forcedNextRound"] = "defect"
				elif choice == "stay":
					h02["forcedNextRound"] = "comply"
					h02["horizon"] = Config.clamp_horizon(float(h02["horizon"]) + float(Config.HORIZON["interludeStay"]))
			else:
				if choice == "knock":
					h02["horizon"] = Config.clamp_horizon(float(h02["horizon"]) + float(Config.HORIZON["interludeKnock"]))
					Negotiate.sign_forced_knock(next, "h02")
					next["pendingKnock"] = true
		"endWalk":
			next["walkLeft"] = 0
		"settle":
			if not next["finished"]:
				report = Settle.settle_round(next, use_rng)
		"investigate":
			result_action = Roundtable.investigate(next, String(action.get("chapter", "")), String(action.get("note", "")))
		"adoptMotion":
			result_action = Roundtable.adopt(next, String(action.get("chapter", "")), String(action.get("motion", "")))
		"followUp":
			result_action = Roundtable.follow_up(next, String(action.get("chapter", "")), int(action.get("season", -1)), use_rng, bool(action.get("closeGate", false)))
		"openMarket":
			result_action = MarketDay.open(next, String(action.get("chapter", "")), int(action.get("season", -1)))
		"routeParty":
			result_action = MarketDay.direct(next, int(action.get("party", -1)), String(action.get("route", "")))
		"guestLimit":
			var limit := int(action.get("limit", -1))
			if limit in Config.GUEST_LIMITS:
				next["guestLimit"] = limit
		_:
			push_error("Unknown simulation action type: %s" % action_type)

	next["rngState"] = use_rng.state
	var result: Dictionary = {"state": next}
	if not map_events.is_empty():
		result["mapEvents"] = map_events
	if result_action != null:
		result["applied"] = result_action
	if offer_result != null:
		result["offer"] = offer_result
	if report != null:
		result["report"] = report
	return result

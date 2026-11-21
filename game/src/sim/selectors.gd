class_name SimSelectors
extends RefCounted
## Pure derived selectors: average horizon, water class, world view, projected outflow.

const Config = preload("res://src/sim/config.gd")
const Types = preload("res://src/sim/types.gd")


static func water_class_of(c: float) -> int:
	return Types.water_class_of(c)


static func avg_horizon(state: Dictionary) -> float:
	var households: Dictionary = state["households"]
	var total: float = 0.0
	var count: int = 0
	for id: String in Config.HOUSEHOLD_IDS:
		if households.has(id):
			total += float(households[id]["horizon"])
			count += 1
	return total / float(maxi(count, 1))


static func has_monitoring(state: Dictionary) -> bool:
	if bool(state["flags"].get("monitoring", false)):
		return true
	var households: Dictionary = state["households"]
	for id: String in Config.HOUSEHOLD_IDS:
		if households.has(id) and bool(households[id]["guard"]):
			return true
	return false


static func signed_count(state: Dictionary) -> int:
	var count: int = 0
	var households: Dictionary = state["households"]
	for id: String in Config.HOUSEHOLD_IDS:
		if households.has(id) and households[id]["signed"] != null:
			count += 1
	return count


static func season_booking(state: Dictionary) -> Dictionary:
	return booking_for(state, int(state["guestLimit"]))


static func booking_for(state: Dictionary, places: int, extra_money: float = 0.0, extra_load: float = 0.0) -> Dictionary:
	var capacity := Config.BASE_CAPACITY + int(state["extraCapacity"]) + int(state["newResidents"])
	for h: Dictionary in state["households"].values():
		if h["guard"]:
			capacity += Config.GUARD_CAPACITY
	var demand: int = Config.DEMAND_BY_CLASS[int(state["waterClass"]) - 1]
	var guests := clampi(places, 0, demand)
	var overflow := maxi(guests - capacity, 0)
	var occupancy := minf(1.0, guests / Config.FULL_HOUSE)
	var guest_money := guests * Config.GUEST_RETURN + float(state["guestShare"]) * occupancy + extra_money
	var load := maxf(0.0, guests * Config.GUEST_LOAD + overflow * Config.OVERFLOW_LOAD + float(state["guestLoad"]) * occupancy + extra_load)
	return {"guests": guests, "demand": demand, "capacity": capacity, "overflow": overflow,
		"load": load, "guestMoney": guest_money,
		"localMoney": guest_money + int(state["newResidents"]) * Config.RESIDENT_RETURN}


static func household_compensation(h_state: Dictionary) -> float:
	if h_state["signed"] == null or bool(h_state["evicted"]):
		return 0.0
	var signed: Dictionary = h_state["signed"]
	var mode: String = String(signed["mode"])
	if mode == "buyout":
		return 0.0
	var cfg: Dictionary = Config.household_config(String(h_state["id"]))
	var area: float = float(cfg["area"])
	var tier: float = 0.8 if mode == "lease" else float(signed["tier"])
	return tier * area * Config.YIELD_PER_AREA


static func estimated_round_outflow(state: Dictionary) -> float:
	var outflow: float = float(state.get("policyUpkeep", 0.0))
	var fixed: float = float(state.get("fixedPerRound", 0.0))
	if fixed < 0.0:
		outflow += -fixed
	var skip_ids: Array = state.get("skipPaymentIds", [])
	var households: Dictionary = state["households"]
	for id: String in Config.HOUSEHOLD_IDS:
		var h: Dictionary = households[id]
		if bool(h["guard"]):
			outflow += Config.GUARD_WAGE
		if not (id in skip_ids):
			outflow += household_compensation(h)
	return outflow


static func offer_cost_preview(state: Dictionary, id: String, tier: float) -> float:
	var cfg: Dictionary = Config.household_config(id)
	var area: float = float(cfg["area"])
	var mode: String = String(state["contractMode"])
	if mode == "buyout":
		return tier * area * Config.YIELD_PER_AREA * float(Config.BUYOUT_ROUNDS)
	if mode == "lease":
		return 0.8 * area * Config.YIELD_PER_AREA
	return tier * area * Config.YIELD_PER_AREA


static func frog_layers_for_class(water_class: int) -> int:
	match water_class:
		1:
			return 3
		2:
			return 2
		3:
			return 1
		_:
			return 0


static func plot_id(household_id: String) -> String:
	return "plot_" + household_id.substr(1)


static func world_view(state: Dictionary, night_override: bool = false) -> Dictionary:
	var reports: Array = state.get("reports", [])
	var fertilized_plots: Array[String] = []
	var detected_plots: Array[String] = []
	var gold_flow: float = 0.0
	var river_load := Config.LOAD_PER_AREA * Config.total_area()
	if reports.is_empty():
		var households: Dictionary = state["households"]
		for id: String in Config.HOUSEHOLD_IDS:
			if households[id]["signed"] == null and not bool(households[id]["evicted"]):
				fertilized_plots.append(plot_id(id))
	else:
		var last_report: Dictionary = reports[reports.size() - 1]
		for id: String in last_report.get("fertilized", []):
			fertilized_plots.append(plot_id(id))
		for id: String in last_report.get("detected", []):
			detected_plots.append(plot_id(id))
		gold_flow = float(last_report.get("localMoney", 0.0)) + float(state.get("policyIncome", 0.0))
		river_load = float(last_report.get("load", river_load))
	var w_class: int = int(state["waterClass"])
	return {
		"c": float(state["c"]),
		"waterClass": w_class,
		"avgHorizon": avg_horizon(state),
		"fertilizedPlots": fertilized_plots,
		"detectedPlots": detected_plots,
		"goldFlow": gold_flow,
		"riverLoad": river_load,
		"frogLayers": frog_layers_for_class(w_class),
		"night": night_override,
	}

extends RefCounted
## One market day is a playable sample of a half-year. Only closing posts the takings.

const Config = preload("res://src/sim/config.gd")
const Selectors = preload("res://src/sim/selectors.gd")


static func open(state: Dictionary, chapter: String, season: int) -> bool:
	if not state["marketDay"].is_empty() or state["minutes"].is_empty():
		return false
	var minute: Dictionary = state["minutes"].back()
	if chapter != minute["chapter"] or season != int(minute["seasons"]) or season >= Config.FOLLOWUP_SEASONS:
		return false
	var booking := Selectors.season_booking(state)
	var remaining := int(booking["demand"])
	var safe_count := mini(remaining, int(booking["capacity"]))
	var safe_money := float(Selectors.booking_for(state, safe_count)["guestMoney"])
	var target := minf(Selectors.estimated_round_outflow(state), safe_money * Config.MARKET_TARGET_SHARE)
	var parties: Array = []
	var first := posmod(int(state["seed"]) + state["reports"].size(), Config.MARKET_PARTIES.size())
	while remaining > 0:
		var party: Dictionary = Config.MARKET_PARTIES[(first + parties.size()) % Config.MARKET_PARTIES.size()].duplicate()
		party["size"] = mini(remaining, int(party["size"]))
		remaining -= int(party["size"])
		parties.append(party)
	state["marketDay"] = {"chapter": chapter, "season": season, "parties": parties, "routes": [], "target": floorf(target * 10.0) / 10.0}
	return true


static func bamboo_used(day: Dictionary) -> int:
	var used := 0
	var routes: Array = day["routes"]
	for i in routes.size():
		if routes[i] == "bamboo":
			used += int(day["parties"][i]["size"])
	return used


static func can_route(day: Dictionary, index: int, route: String) -> bool:
	if day.is_empty() or index != day["routes"].size() or index >= day["parties"].size():
		return false
	match route:
		"bamboo": return bamboo_used(day) + int(day["parties"][index]["size"]) <= Config.MARKET_BENCHES
		"street", "bridge": return true
		_: return false


static func direct(state: Dictionary, index: int, route: String) -> bool:
	var day: Dictionary = state["marketDay"]
	if not can_route(day, index, route):
		return false
	day["routes"].append(route)
	return true


static func can_close_early(day: Dictionary, booking: Dictionary) -> bool:
	var routed: int = day["routes"].size()
	return routed > 0 and routed < day["parties"].size() and (int(booking["guests"]) >= int(booking["capacity"])
			or (float(day["target"]) > 0.0 and float(booking["guestMoney"]) + Config.EPSILON >= float(day["target"])))


static func tally(state: Dictionary, preview: String = "") -> Dictionary:
	var day: Dictionary = state["marketDay"]
	var routes: Array = day["routes"]
	var preview_valid := not preview.is_empty() and can_route(day, routes.size(), preview)
	var street := 0
	var bamboo := 0
	var bridge := 0
	var matched := 0
	for i in routes.size() + int(preview_valid):
		var party: Dictionary = day["parties"][i]
		var count := int(party["size"])
		var route: String = preview if i == routes.size() else routes[i]
		match route:
			"street": street += count
			"bamboo": bamboo += count
			"bridge": bridge += count
		if route == party["wish"]:
			matched += count
	var extra_money := street * Config.MARKET_STREET_RETURN + matched * Config.MARKET_PREFERENCE_RETURN
	var extra_load := street * Config.MARKET_STREET_LOAD + bamboo * Config.MARKET_BENCH_LOAD
	var booking := Selectors.booking_for(state, street + bamboo, extra_money, extra_load)
	booking["market"] = {"street": street, "bamboo": bamboo, "bridge": bridge, "target": day["target"],
		"takings": booking["guestMoney"], "stallBonus": extra_money,
		"keptWord": float(booking["guestMoney"]) + Config.EPSILON >= float(day["target"]) and int(booking["overflow"]) == 0}
	return booking

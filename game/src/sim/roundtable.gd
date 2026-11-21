extends RefCounted
## Chapter investigations, public votes and their sampled half-year accounts.

const Config = preload("res://src/sim/config.gd")
const Selectors = preload("res://src/sim/selectors.gd")
const Settle = preload("res://src/sim/settle.gd")
const Rng = preload("res://src/sim/rng.gd")
const Progress = preload("res://src/sim/progress.gd")
const MarketDay = preload("res://src/sim/market_day.gd")


static func current_chapter(state: Dictionary) -> String:
	var index: int = state["minutes"].size()
	if not state["finished"] or index >= Config.CHAPTERS.size():
		return ""
	if index > 0 and int(state["minutes"].back()["seasons"]) < Config.FOLLOWUP_SEASONS:
		return ""
	return Config.CHAPTERS[index]


static func needs_fieldwork(state: Dictionary, chapter: String) -> bool:
	return not Config.FIELD_NOTES[chapter].is_empty() and not state["fieldNotes"].has(chapter)


static func investigate(state: Dictionary, chapter: String, note: String) -> bool:
	if chapter.is_empty() or chapter != current_chapter(state) or not needs_fieldwork(state, chapter):
		return false
	if note not in Config.FIELD_NOTES[chapter]:
		return false
	state["fieldNotes"][chapter] = note
	return true


static func snapshot(state: Dictionary) -> Dictionary:
	return {
		"c": state["c"], "waterClass": state["waterClass"], "fund": state["fund"],
		"horizon": Selectors.avg_horizon(state), "due": Selectors.estimated_round_outflow(state),
		"income": state["policyIncome"], "load": state["policyLoad"],
		"residents": Config.BASE_RESIDENTS + int(state["newResidents"]),
	}


static func ballot(state: Dictionary, chapter: String, motion: String) -> Dictionary:
	if chapter.is_empty() or chapter != current_chapter(state) or not Config.MOTIONS[chapter].has(motion):
		return {}
	if needs_fieldwork(state, chapter):
		return {}
	var terms: Dictionary = Config.MOTIONS[chapter][motion]
	var cost := float(terms.get("cost", 0.0))
	var grant := minf(cost, Config.MATCHING_GRANT) if int(Progress.record(state)["rank"]) >= 3 else 0.0
	var charge := cost - grant
	var affordable := float(state["fund"]) + Config.EPSILON >= charge
	var votes: Array[bool] = []
	for rule: String in terms["votes"]:
		match rule:
			"yes": votes.append(true)
			"water": votes.append(int(state["waterClass"]) <= Config.WATER_VOTE_CLASS)
			"reserve": votes.append(float(state["fund"]) - charge + Config.EPSILON >= Selectors.estimated_round_outflow(state) + float(terms.get("upkeep", 0.0)))
			"horizon": votes.append(Selectors.avg_horizon(state) + Config.EPSILON >= float(Config.ENDINGS["goodHorizon"]))
			_: votes.append(rule.begins_with("field:") and rule.trim_prefix("field:") == state["fieldNotes"].get(chapter, ""))
	var support := votes.count(true)
	return {"votes": votes, "support": support, "cost": charge, "grant": grant,
		"affordable": affordable, "passes": affordable and support >= Config.VOTES_NEEDED}


static func adopt(state: Dictionary, chapter: String, motion: String) -> bool:
	var vote := ballot(state, chapter, motion)
	if vote.is_empty() or not vote["passes"]:
		return false
	var terms: Dictionary = Config.MOTIONS[chapter][motion]
	var minute := {
		"chapter": chapter, "motion": motion, "ballot": vote, "before": snapshot(state),
		"firstReport": state["reports"].size(), "xpBefore": Progress.record(state)["xp"], "seasons": 0,
	}
	state["fund"] = maxf(0.0, float(state["fund"]) - float(vote["cost"]))
	state["policyIncome"] += float(terms.get("income", 0.0))
	state["guestShare"] += float(terms.get("guestShare", 0.0))
	state["guestLoad"] += float(terms.get("guestLoad", 0.0))
	state["extraCapacity"] += int(terms.get("capacity", 0))
	state["policyUpkeep"] += float(terms.get("upkeep", 0.0))
	state["policyLoad"] += float(terms.get("load", 0.0))
	if float(terms.get("upkeep", 0.0)) > 0.0:
		state["maintainedLoadCut"] += maxf(0.0, -float(terms.get("load", 0.0)))
	for id: String in terms["horizon"]:
		var house: Dictionary = state["households"][id]
		house["horizon"] = Config.clamp_horizon(float(house["horizon"]) + float(terms["horizon"][id]))
	minute["after"] = snapshot(state)
	state["minutes"].append(minute)
	return true


static func follow_up(state: Dictionary, chapter: String, season: int, rng: Rng, close_gate: bool = false) -> bool:
	if state["minutes"].is_empty():
		return false
	var minute: Dictionary = state["minutes"].back()
	if chapter != minute["chapter"] or season != int(minute["seasons"]) or season >= Config.FOLLOWUP_SEASONS:
		return false
	var day: Dictionary = state["marketDay"]
	var booking: Dictionary = {}
	if not day.is_empty():
		if day["chapter"] != chapter or int(day["season"]) != season:
			return false
		booking = MarketDay.tally(state)
		if day["routes"].size() < day["parties"].size():
			if not close_gate or not MarketDay.can_close_early(day, booking):
				return false
			while day["routes"].size() < day["parties"].size():
				day["routes"].append("bridge")
			booking = MarketDay.tally(state)
		if booking["market"]["keptWord"] and float(day["target"]) > 0.0 and not minute.get("marketPledge", false):
			minute["marketPledge"] = true
			booking["market"]["earned"] = Config.EXPERIENCE["market"]
	Settle.settle_round(state, rng, booking)
	state["marketDay"] = {}
	minute["seasons"] = season + 1
	minute["after"] = snapshot(state)
	return true

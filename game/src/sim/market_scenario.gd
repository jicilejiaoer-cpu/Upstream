extends RefCounted
## Replays a legal six-round opening to start a short, independent market-season game.

const Sim = preload("res://src/sim/step.gd")
const Config = preload("res://src/sim/config.gd")

const VISITS := [
	[["h03", "ask", 1.2, true, false], ["h01", "family", 1.0, false, false], ["h02", "ask"]],
	[["h06", "family"], ["h04", "ask"], ["h07", "ask"]],
	[["h02", "ask", 1.2, true, false], ["h04", "ask", 1.0, false, false], ["h07", "ask", 1.2, false, false]],
	[["h05", "ask", 1.2, false, true]], [["h06", "ask", 1.2, false, false]], [],
]
const EVENTS := {"E01": "c", "E02": "a", "E04": "a", "E05": "a", "E06": "c"}


static func opening(seed_value: int, cards: Dictionary = {}) -> Dictionary:
	var state := Sim.initial_state(seed_value)
	for r in Config.ROUNDS:
		for plan: Array in VISITS[r]:
			var id: String = plan[0]
			state = Sim.step(state, {"type": "knock", "id": id})["state"]
			state = Sim.step(state, {"type": "visit", "id": id, "option": plan[1]})["state"]
			if plan.size() > 2:
				state = Sim.step(state, {"type": "offer", "id": id, "tier": plan[2], "helpNeed": plan[3], "guard": plan[4]})["state"]
		var card := Sim.card_for_round(state)
		if not card.is_empty():
			state = Sim.step(state, {"type": "chooseCard", "cardId": card, "option": EVENTS[card]}, null, cards)["state"]
		state = Sim.step(state, {"type": "settle"})["state"]
		if r == 2:
			state = Sim.step(state, {"type": "interlude", "choice": "stay" if state["households"]["h02"]["signed"] != null else "knock"})["state"]
	var adoption := Sim.step(state, {"type": "adoptMotion", "chapter": "water", "motion": "baskets"})
	if not adoption["applied"]:
		adoption = Sim.step(state, {"type": "adoptMotion", "chapter": "water", "motion": "rota"})
	state = adoption["state"]
	for i in Config.FOLLOWUP_SEASONS:
		state = Sim.step(state, {"type": "followUp", "chapter": "water", "season": i})["state"]
	return state


static func at_fork(seed_value: int, cards: Dictionary) -> Dictionary:
	var state := opening(seed_value, cards)
	state = Sim.step(state, {"type": "investigate", "chapter": "people", "note": "beam"})["state"]
	state = Sim.step(state, {"type": "adoptMotion", "chapter": "people", "motion": "market"})["state"]
	return Sim.step(state, {"type": "openMarket", "chapter": "people", "season": 0})["state"]

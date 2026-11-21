extends RefCounted
## Experience comes from distinct, verifiable entries in the field notebook.

const Config = preload("res://src/sim/config.gd")


static func record(state: Dictionary) -> Dictionary:
	var counts := {"household": 0, "need": 0, "field": state["fieldNotes"].size(), "motion": state["minutes"].size(), "market": 0}
	for minute: Dictionary in state["minutes"]:
		if minute.get("marketPledge", false):
			counts["market"] += 1
	for house: Dictionary in state["households"].values():
		if int(house["knowledge"]) > 0:
			counts["household"] += 1
		if bool(house["needResolved"]):
			counts["need"] += 1
	var xp := 0
	for kind: String in counts:
		xp += int(counts[kind]) * int(Config.EXPERIENCE[kind])
	var rank := 0
	for i in range(1, Config.RANK_THRESHOLDS.size()):
		if xp >= Config.RANK_THRESHOLDS[i]:
			rank = i
	return {"counts": counts, "xp": xp, "rank": rank}


static func walk_capacity(state: Dictionary) -> int:
	return Config.WALK_POINTS + (Config.EXTRA_WALK if int(record(state)["rank"]) >= 1 else 0)


static func water_forecast(state: Dictionary) -> Array[float]:
	var forecast: Array[float] = []
	var concentration := float(state["c"])
	for arrival: float in state["creekQueue"]:
		concentration = Config.RESERVOIR_DECAY * concentration + (1.0 - Config.RESERVOIR_DECAY) * arrival
		forecast.append(concentration)
	return forecast

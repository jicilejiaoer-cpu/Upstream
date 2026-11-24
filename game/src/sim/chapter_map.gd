extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const Growth = preload("res://src/sim/map_growth.gd")
const Tasks = preload("res://src/sim/task_registry.gd")
const THRESHOLDS := [0, 31, 61, 86]

static var RULES: Dictionary = Tasks.rules()


static func initial_state() -> Dictionary:
	var tasks := {}
	for id: String in RULES:
		tasks[id] = RULES[id].INITIAL_RECORD.duplicate()
	return {
		"revision": 0, "clarity": 20, "warmth": -1, "tokens": 0, "vetoes": 0,
		"spring": false, "nextRebate": 0, "nodes": {"bamboo": 0, "school": 0, "workshop": 0, "tea_house": 0},
		"tasks": tasks,
	}


static func restore(raw: Dictionary) -> Dictionary:
	var state := initial_state()
	for key: String in ["clarity", "warmth", "tokens", "vetoes", "revision", "nextRebate"]:
		var value: Variant = raw.get(key)
		if value is int or value is float:
			state[key] = int(value)
	state["clarity"] = clampi(int(state["clarity"]), 0, 100)
	state["warmth"] = clampi(int(state["warmth"]), -1, 100)
	state["tokens"] = maxi(0, int(state["tokens"]))
	state["vetoes"] = clampi(int(state["vetoes"]), 0, 2)
	state["revision"] = maxi(0, state["revision"])
	state["nextRebate"] = maxi(0, state["nextRebate"])
	state["spring"] = raw.get("spring") == true
	var nodes: Variant = raw.get("nodes")
	if nodes is Dictionary:
		for id: String in Growth.LEVELS:
			var level: Variant = nodes.get(id)
			if level is int or level is float:
				state["nodes"][id] = clampi(int(level), 0, Growth.LEVELS[id].size())
	var records: Variant = raw.get("tasks")
	if records is Dictionary:
		for id: String in RULES:
			var record: Variant = records.get(id)
			if record is Dictionary:
				for key: String in state["tasks"][id]:
					var saved: Variant = record.get(key)
					if saved is float and state["tasks"][id][key] is int:
						saved = int(saved)
					if typeof(saved) == typeof(state["tasks"][id][key]):
						state["tasks"][id][key] = saved
	return state


static func apply(sim: Dictionary, id: String, op: String, args: Dictionary = {}) -> bool:
	return not settle(sim, id, op, args).is_empty()


static func available(state: Dictionary, id: String) -> Array:
	if RULES.has(id):
		# A manifest may hold an action back until other tasks are done.
		var needs: Dictionary = Tasks.manifests().get(id, {}).get("requires", {})
		var ops := []
		for op: String in RULES[id].available(state):
			if needs.get(op, []).all(func(other: String) -> bool: return state["tasks"].get(other, {}).get("done", false)):
				ops.append(op)
		return ops
	if Growth.LEVELS.has(id):
		return Growth.available(state, id)
	return []


static func settle(sim: Dictionary, id: String, op: String, args: Dictionary = {}) -> Array[Dictionary]:
	var state: Dictionary = sim.get("chapterMap", {})
	if state.is_empty():
		state = initial_state()
	if op not in available(state, id):
		return []
	var tx := Settlement.new(state, id, args)
	if RULES.has(id):
		RULES[id].apply(tx, op)
	else:
		Growth.apply(tx)
	if not tx.valid or tx.events.is_empty():
		return []
	# Rules change values only through tx. Whatever they wrote straight into
	# tx.state has no event, so the map could never show it.
	var replayed := state.duplicate(true)
	for event in tx.events:
		Settlement.project(replayed, event)
	if replayed != tx.state:
		push_error("Rules for %s wrote to tx.state directly. Use tx.mark(), tx.note() and tx.add_progress(), which stay inside the task's own record" % id)
		return []
	tx.state["revision"] = int(state["revision"]) + 1
	sim["chapterMap"] = tx.state
	return tx.events


static func spring_preview() -> Dictionary:
	var sim := {"chapterMap": initial_state()}
	apply(sim, "chen_accounts", "compensation")
	apply(sim, "chen_accounts", "work_note")
	apply(sim, "fund_charter", "pledge")
	apply(sim, "fund_charter", "seal")
	# Startup donation is registered in Task 4; the read-only spring example still starts with 6 sample tokens.
	sim["chapterMap"]["tokens"] = 6
	return sim["chapterMap"]


static func tier(value: int) -> int:
	if value < 0:
		return -1
	for i in range(THRESHOLDS.size() - 1, -1, -1):
		if value >= THRESHOLDS[i]:
			return i
	return 0

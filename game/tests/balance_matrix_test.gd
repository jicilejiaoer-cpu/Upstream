extends SceneTree
## Exhaustive balance and rules regression matrix for quests 01-13.
## Run: godot --headless --path game --script res://tests/balance_matrix_test.gd

const Sim = preload("res://src/sim/chapter_map.gd")
const Tasks = preload("res://src/sim/task_registry.gd")
const HUB := "res://scenes/ui/village_hub.tscn"

const SPLITS := [
	[6, 3, 1], [6, 2, 2], [6, 1, 3],
	[7, 2, 1], [7, 1, 2], [8, 1, 1],
]
const ACT2_ORDERS := [
	["east_hall_beam", "nature_school_bell", "craft_and_stay"],
	["nature_school_bell", "east_hall_beam", "craft_and_stay"],
	["east_hall_beam", "craft_and_stay", "nature_school_bell"],
]
const ACT3_ORDERS := [
	["viral_weekend", "longwuli_home"],
	["longwuli_home", "viral_weekend"],
]
const DELEGATIONS := [
	["wangweishan", "chen_wang_lin", "cleaver", "slope_deed"],
	["hushan", "jiang_zhang_principal", "ruler", "water_bottles"],
	["cibi", "afen_zhou_ajie", "cedar_plaque", "veto_seal"],
	["qingbo", "kang_liping_manager", "copper_basket", "cohabit_pact"],
]

var failures := PackedStringArray()
var min_tokens_seen := 9999
var max_warmth_seen := -1
var max_clarity_seen := -1
var clamp_overflows := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)


func _step(sim: Dictionary, task_id: String, op: String, args: Dictionary = {}) -> Array[Dictionary]:
	var state: Dictionary = sim["chapterMap"]
	var avail := Sim.available(state, task_id)
	if op not in avail:
		_check(false, "%s.%s unavailable (available=%s, tokens=%d, warmth=%d)" % [
			task_id, op, str(avail), int(state["tokens"]), int(state["warmth"]),
		])
		return []
	var events := Sim.settle(sim, task_id, op, args)
	if events.is_empty():
		_check(false, "%s.%s(%s) failed to settle" % [task_id, op, str(args)])
		return []
	var after: Dictionary = sim["chapterMap"]
	if after["tasks"]["shanshui_ledger"]["done"]:
		min_tokens_seen = mini(min_tokens_seen, int(after["tokens"]))
	max_warmth_seen = maxi(max_warmth_seen, int(after["warmth"]))
	max_clarity_seen = maxi(max_clarity_seen, int(after["clarity"]))
	for ev: Dictionary in events:
		if ev.group == "progress" and ev.key in ["warmth", "clarity"] and int(ev.after) >= 100:
			clamp_overflows += 1
	return events


func _run_task(sim: Dictionary, task_id: String, profile: Dictionary) -> void:
	match task_id:
		"chen_accounts":
			_step(sim, task_id, "compensation")
			_step(sim, task_id, "work_note")
		"reservoir_sample":
			_step(sim, task_id, "sample", {"spot": "LW-N1"})
			_step(sim, task_id, "file_record")
		"fund_charter":
			var empathetic: bool = profile["empathy"]
			_step(sim, task_id, "pledge", {
				"empathy": 3 if empathetic else 0,
				"stance": "empathetic" if empathetic else "cautious",
			})
			_step(sim, task_id, "seal")
		"shanshui_ledger":
			_step(sim, task_id, "place_evidence")
			_step(sim, task_id, "seal_ledger")
		"spring_thunder":
			_step(sim, task_id, "patrol_xiaolin", {"choice": profile["xiaolin"]})
			_step(sim, task_id, "settle_chen_loan", {"choice": profile["chen"]})
			_step(sim, task_id, "hire_liping")
			_step(sim, task_id, "retest_water")
		"east_hall_beam":
			_step(sim, task_id, "inspect_beam")
			_step(sim, task_id, "negotiate_craft", {"choice": profile["beam"]})
			for i in [1, 2, 3]:
				_step(sim, task_id, "raise_beam", {"step": "align", "index": i})
			_step(sim, task_id, "raise_beam", {"step": "repair", "method": "dovetail"})
			for mat: String in ["bamboo", "clay", "tile"]:
				_step(sim, task_id, "raise_beam", {"step": "shelve", "material": mat})
			_step(sim, task_id, "raise_beam", {"step": "seal"})
		"nature_school_bell":
			_step(sim, task_id, "plan_school", {"choice": "rammed_earth_campus"})
			_step(sim, task_id, "build_wetland", {"step": "open_gate"})
			for unit: String in ["gravel", "roots", "pond"]:
				_step(sim, task_id, "build_wetland", {"step": "place", "unit": unit})
			_step(sim, task_id, "build_wetland", {"step": "flow"})
			_step(sim, task_id, "ring_bell", {"step": "mount", "sample": "baseline"})
			_step(sim, task_id, "ring_bell", {"step": "mount", "sample": "today"})
			_step(sim, task_id, "ring_bell", {"step": "ring"})
		"craft_and_stay":
			var split: Array = profile["split"]
			for i in [1, 2, 3]:
				_step(sim, task_id, "co_create_basket", {"step": "thread", "index": i})
			_step(sim, task_id, "co_create_basket", {
				"step": "split", "maker": split[0], "workshop": split[1], "forest": split[2],
			})
			_step(sim, task_id, "upgrade_homestay", {"step": "proposal", "choice": "eco_septic"})
			for i in [1, 2, 3]:
				_step(sim, task_id, "upgrade_homestay", {"step": "connect", "index": i})
			_step(sim, task_id, "upgrade_homestay", {"step": "plaque"})
			_step(sim, task_id, "open_market", {"step": "light"})
		"good_neighbor_pact":
			for concern: String in ["cost", "accounts", "free_rider"]:
				_step(sim, task_id, "survey_merchants", {"concern": concern})
			_step(sim, task_id, "draft_pact", {"clause": "rebate", "choice": "tiered_voluntary"})
			_step(sim, task_id, "draft_pact", {"clause": "green", "choice": "green_checks"})
			_step(sim, task_id, "draft_pact", {"clause": "access", "choice": "map_and_accounts"})
			for step_name: String in ["brand", "seal", "wall", "door"]:
				_step(sim, task_id, "hang_plaque", {"step": step_name})
		"viral_weekend":
			for ev: String in ["litter", "sample", "habitat"]:
				_step(sim, task_id, "inspect_crisis", {"evidence": ev})
			_step(sim, task_id, "guide_ajie", {"choice": profile["ajie"]})
			if profile["camp"] == "cast_veto":
				_step(sim, task_id, "veto_camp", {"choice": "cast_veto"})
			else:
				_step(sim, task_id, "veto_camp", {"choice": "compromise"})
				_step(sim, task_id, "veto_camp", {"choice": "compromise_rectify"})
		"longwuli_home":
			for issue: String in ["noise", "poster", "operations"]:
				_step(sim, task_id, "resolve_frictions", {"issue": issue})
			for dish: String in ["bamboo_pork", "honey_cake", "sourdough", "spring_tea"]:
				_step(sim, task_id, "share_dinner", {"step": "serve", "dish": dish})
			_step(sim, task_id, "share_dinner", {"step": "listen"})
			for term: String in ["quiet", "elder_seats", "volunteer"]:
				_step(sim, task_id, "share_dinner", {"step": "term", "term": term})
			_step(sim, task_id, "share_dinner", {"step": "sign"})
			_step(sim, task_id, "hire_manager", {"step": "course", "night": "wednesday", "lesson": "craft"})
			_step(sim, task_id, "hire_manager", {"step": "course", "night": "friday", "lesson": "digital"})
			_step(sim, task_id, "hire_manager", {"step": "hire"})
		"dual_directors_charter":
			_step(sim, task_id, "expand_phase_two", {"step": "inspect"})
			_step(sim, task_id, "expand_phase_two", {"step": "fund"})
			_step(sim, task_id, "sign_directors", {"director": "environment"})
			_step(sim, task_id, "sign_directors", {"director": "aesthetics"})
			_step(sim, task_id, "watch_fireflies", {"step": "board"})
			_step(sim, task_id, "watch_fireflies", {"step": "arrive"})
			_step(sim, task_id, "watch_fireflies", {"step": "observe"})
		"five_villages_river":
			for row: Array in DELEGATIONS:
				_step(sim, task_id, "convene_villages", {"village": row[0], "team": row[1], "relic": row[2]})
				_step(sim, task_id, "convene_villages", {"village": row[0], "team": row[1], "relic": row[3]})
			_step(sim, task_id, "seal_shanshui_v2")


func _run_campaign(profile: Dictionary, act2: Array, act3: Array) -> Dictionary:
	var sim := {"chapterMap": Sim.initial_state()}
	_run_task(sim, "chen_accounts", profile)
	_run_task(sim, "reservoir_sample", profile)
	_run_task(sim, "fund_charter", profile)
	_run_task(sim, "shanshui_ledger", profile)
	_run_task(sim, "spring_thunder", profile)
	for id: String in act2:
		_run_task(sim, id, profile)
	_run_task(sim, "good_neighbor_pact", profile)
	for id: String in act3:
		_run_task(sim, id, profile)
	_run_task(sim, "dual_directors_charter", profile)
	_run_task(sim, "five_villages_river", profile)
	return sim["chapterMap"]


func _summary(state: Dictionary) -> Array:
	var rec: Dictionary = state["tasks"]["five_villages_river"]
	return [
		int(state["clarity"]),
		int(state["warmth"]),
		int(state["tokens"]),
		int(state["vetoes"]),
		int(state["nextRebate"]),
		String(rec["ending_tier"]),
	]


func _test_full_matrix() -> void:
	var endings := {"true_upstream": 0, "clear_guardian": 0, "lesson_in_waves": 0}
	var ranges := {
		"clarity": [999, -999],
		"warmth": [999, -999],
		"tokens": [999, -999],
		"vetoes": [999, -999],
		"nextRebate": [999, -999],
	}
	var total_runs := 0
	var order_diffs := 0
	var compromise_breaks := 0

	for empathy: bool in [true, false]:
		for xiaolin: String in ["advance", "report"]:
			for chen: String in ["charter_fleet", "buyout_force"]:
				for beam: String in ["respect_craft", "contract_push"]:
					for split: Array in SPLITS:
						for ajie: String in ["appointment_guide", "ban_filming"]:
							for camp: String in ["cast_veto", "compromise_rectify"]:
								var profile := {
									"empathy": empathy, "xiaolin": xiaolin, "chen": chen,
									"beam": beam, "split": split, "ajie": ajie, "camp": camp,
								}
								var baseline: Array = []
								for act2: Array in ACT2_ORDERS:
									for act3: Array in ACT3_ORDERS:
										var end_state := _run_campaign(profile, act2, act3)
										var sig := _summary(end_state)
										total_runs += 1
										if baseline.is_empty():
											baseline = sig
										elif sig != baseline:
											order_diffs += 1
										var tier: String = sig[5]
										endings[tier] = int(endings.get(tier, 0)) + 1
										if camp == "compromise_rectify" and tier != "lesson_in_waves":
											compromise_breaks += 1
										for key: String in ranges:
											var v := int(end_state[key])
											ranges[key][0] = mini(ranges[key][0], v)
											ranges[key][1] = maxi(ranges[key][1], v)

	_check(total_runs == 2304, "Matrix must execute all 2,304 routes (got %d)" % total_runs)
	_check(order_diffs == 0, "Act2/Act3 parallel orders must produce 0 divergences (got %d)" % order_diffs)
	_check(compromise_breaks == 0, "Compromising at Shifuti must never reach true_upstream or clear_guardian (got %d)" % compromise_breaks)
	_check(endings["true_upstream"] == 258, "Expected 258 true_upstream routes (got %d)" % endings["true_upstream"])
	_check(endings["clear_guardian"] == 894, "Expected 894 clear_guardian routes (got %d)" % endings["clear_guardian"])
	_check(endings["lesson_in_waves"] == 1152, "Expected 1152 lesson_in_waves routes (got %d)" % endings["lesson_in_waves"])
	_check(ranges["clarity"] == [84, 96], "Expected clarity range [84, 96] (got %s)" % str(ranges["clarity"]))
	_check(ranges["warmth"] == [60, 97], "Expected warmth range [60, 97] (got %s)" % str(ranges["warmth"]))
	_check(ranges["tokens"] == [36, 57], "Expected tokens range [36, 57] (got %s)" % str(ranges["tokens"]))
	_check(ranges["vetoes"] == [1, 2], "Expected vetoes range [1, 2] (got %s)" % str(ranges["vetoes"]))
	_check(ranges["nextRebate"] == [5, 10], "Expected nextRebate range [5, 10] (got %s)" % str(ranges["nextRebate"]))
	_check(min_tokens_seen == 19, "Normal playthrough token trough must be 19 with 0 softlocks (got %d)" % min_tokens_seen)
	_check(max_warmth_seen == 97 and max_clarity_seen == 96 and clamp_overflows == 0,
		"Zero clamp overflow expected (max_warmth=%d, max_clarity=%d, overflows=%d)" % [max_warmth_seen, max_clarity_seen, clamp_overflows])


func _test_act1_order_invariance() -> void:
	var results := []
	# Order A: 01 -> 02 -> 03
	var sim_a := {"chapterMap": Sim.initial_state()}
	_step(sim_a, "chen_accounts", "compensation")
	_step(sim_a, "chen_accounts", "work_note")
	_step(sim_a, "reservoir_sample", "sample", {"spot": "LW-N1"})
	_step(sim_a, "reservoir_sample", "file_record")
	_step(sim_a, "fund_charter", "pledge", {"empathy": 3, "stance": "empathetic"})
	_step(sim_a, "fund_charter", "seal")
	results.append([sim_a.chapterMap.clarity, sim_a.chapterMap.warmth, sim_a.chapterMap.tokens, sim_a.chapterMap.vetoes, sim_a.chapterMap.spring])

	# Order B: 02 -> 03(pledge) -> 01 -> 03(seal)
	var sim_b := {"chapterMap": Sim.initial_state()}
	_step(sim_b, "reservoir_sample", "sample", {"spot": "LW-N1"})
	_step(sim_b, "reservoir_sample", "file_record")
	_step(sim_b, "fund_charter", "pledge", {"empathy": 3, "stance": "empathetic"})
	_check(Sim.available(sim_b.chapterMap, "fund_charter").is_empty(), "Task 3 seal waits for Task 1")
	_step(sim_b, "chen_accounts", "compensation")
	_step(sim_b, "chen_accounts", "work_note")
	_step(sim_b, "fund_charter", "seal")
	results.append([sim_b.chapterMap.clarity, sim_b.chapterMap.warmth, sim_b.chapterMap.tokens, sim_b.chapterMap.vetoes, sim_b.chapterMap.spring])

	# Order C: 03(pledge) -> 01 -> 02 -> 03(seal)
	var sim_c := {"chapterMap": Sim.initial_state()}
	_step(sim_c, "fund_charter", "pledge", {"empathy": 3, "stance": "empathetic"})
	_step(sim_c, "chen_accounts", "compensation")
	_step(sim_c, "chen_accounts", "work_note")
	_step(sim_c, "reservoir_sample", "sample", {"spot": "LW-N1"})
	_step(sim_c, "reservoir_sample", "file_record")
	_step(sim_c, "fund_charter", "seal")
	results.append([sim_c.chapterMap.clarity, sim_c.chapterMap.warmth, sim_c.chapterMap.tokens, sim_c.chapterMap.vetoes, sim_c.chapterMap.spring])

	_check(results[0] == [20, 41, 0, 2, true] and results[0] == results[1] and results[1] == results[2],
		"Act 1 orderings must converge identically: %s" % str(results))


func _test_canonical_routes_and_fixtures() -> void:
	var ideal := {"empathy": true, "xiaolin": "advance", "chen": "charter_fleet", "beam": "respect_craft", "split": [7, 2, 1], "ajie": "appointment_guide", "camp": "cast_veto"}
	var checks := [
		["1. ideal 7/2/1", ideal, [96, 96, 52, 1, 8, "true_upstream"]],
		["2. maker-heavy 8/1/1", _with(ideal, {"split": [8, 1, 1]}), [96, 97, 51, 1, 8, "true_upstream"]],
		["3. forest-heavy 6/1/3", _with(ideal, {"split": [6, 1, 3]}), [96, 94, 55, 1, 10, "true_upstream"]],
		["4a. single slip report", _with(ideal, {"xiaolin": "report"}), [96, 87, 54, 1, 8, "true_upstream"]],
		["4b. single slip ban", _with(ideal, {"ajie": "ban_filming"}), [96, 87, 52, 1, 8, "true_upstream"]],
		["5. two mild slips", _with(ideal, {"empathy": false, "chen": "buyout_force"}), [96, 86, 52, 1, 8, "true_upstream"]],
		["6. two moderate slips", _with(ideal, {"empathy": false, "beam": "contract_push"}), [96, 84, 52, 1, 8, "clear_guardian"]],
		["7. two heavy slips", _with(ideal, {"xiaolin": "report", "chen": "buyout_force"}), [96, 83, 54, 1, 8, "clear_guardian"]],
		["8. ideal + compromise", _with(ideal, {"camp": "compromise_rectify"}), [84, 96, 37, 2, 5, "lesson_in_waves"]],
		["9. worst + 6/3/1", {"empathy": false, "xiaolin": "report", "chen": "buyout_force", "beam": "contract_push", "split": [6, 3, 1], "ajie": "ban_filming", "camp": "compromise_rectify"}, [84, 60, 40, 2, 5, "lesson_in_waves"]],
	]
	for item: Array in checks:
		var got := _summary(_run_campaign(item[1], ACT2_ORDERS[0], ACT3_ORDERS[0]))
		_check(got == item[2], "Canonical route %s expected %s, got %s" % [item[0], str(item[2]), str(got)])

	# Verify Task 13 fixtures match real simulated end-to-end playthroughs.
	var t13_fixtures: Dictionary = Tasks.manifests()["five_villages_river"]["fixtures"]
	var guardian_profile := {"empathy": false, "xiaolin": "report", "chen": "buyout_force", "beam": "contract_push", "split": [6, 2, 2], "ajie": "ban_filming", "camp": "cast_veto"}
	var lesson_profile := _with(guardian_profile, {"camp": "compromise_rectify"})
	for pair: Array in [
		["ready_true", ideal],
		["ready_guardian", guardian_profile],
		["ready_lesson", lesson_profile],
	]:
		var fixture: Dictionary = t13_fixtures[pair[0]]
		var simulated := _run_campaign(pair[1], ACT2_ORDERS[0], ACT3_ORDERS[0])
		var actual := [int(simulated.clarity), int(simulated.warmth), int(simulated.tokens), int(simulated.vetoes), int(simulated.nextRebate)]
		var expected := [int(fixture.clarity), int(fixture.warmth), int(fixture.tokens), int(fixture.vetoes), int(fixture.nextRebate)]
		_check(actual == expected, "Task 13 fixture %s (%s) must match simulated route (%s)" % [pair[0], str(expected), str(actual)])


func _with(base: Dictionary, patch: Dictionary) -> Dictionary:
	var copy := base.duplicate(true)
	copy.merge(patch, true)
	return copy


func _test_legacy_spring_nodes_stress() -> void:
	# Tightest main-line spender (advance + charter_fleet + 8/1/1 + compromise_rectify)
	# while simultaneously buying all 6 legacy chapter_map spring node upgrades (-12 tokens total).
	var profile := {"empathy": true, "xiaolin": "advance", "chen": "charter_fleet", "beam": "respect_craft", "split": [8, 1, 1], "ajie": "appointment_guide", "camp": "compromise_rectify"}
	var sim := {"chapterMap": Sim.initial_state()}
	var stats := {"lowest": 9999, "bought": 0}
	var try_buy_nodes := func() -> void:
		var bought := true
		while bought:
			bought = false
			for node_id: String in ["bamboo", "school", "workshop", "tea_house"]:
				var ops := Sim.available(sim.chapterMap, node_id)
				if not ops.is_empty():
					_check(not Sim.settle(sim, node_id, ops[0]).is_empty(), "Legacy node %s.%s settles" % [node_id, ops[0]])
					stats["bought"] = int(stats["bought"]) + 1
					if sim.chapterMap.tasks.shanshui_ledger.done:
						stats["lowest"] = mini(int(stats["lowest"]), int(sim.chapterMap.tokens))
					bought = true
	for id: String in [
		"chen_accounts", "reservoir_sample", "fund_charter", "shanshui_ledger", "spring_thunder",
		"east_hall_beam", "nature_school_bell", "craft_and_stay", "good_neighbor_pact",
		"viral_weekend", "longwuli_home", "dual_directors_charter", "five_villages_river",
	]:
		_run_task(sim, id, profile)
		if sim.chapterMap.tasks.shanshui_ledger.done:
			stats["lowest"] = mini(int(stats["lowest"]), int(sim.chapterMap.tokens))
		try_buy_nodes.call()
	_check(int(stats["bought"]) == 6 and int(stats["lowest"]) >= 7,
		"Full legacy spring node overlay (-12 tokens) must buy all 6 levels with post-funding trough >= 7 (bought=%d, lowest=%d)" % [int(stats["bought"]), int(stats["lowest"])])


func _test_warmth_minus_one_probe() -> void:
	var all_done := {}
	for id: String in Sim.RULES:
		all_done[id] = {"done": true}

	# Probe every task's available actions at warmth == -1. None may silently fail settlement.
	var sample_args := {
		"chen_accounts": {"compensation": {}, "work_note": {}},
		"reservoir_sample": {"sample": {"spot": "LW-N1"}, "file_record": {}},
		"fund_charter": {"pledge": {"empathy": 3, "stance": "empathetic"}, "seal": {}},
		"shanshui_ledger": {"place_evidence": {}, "seal_ledger": {}},
		"spring_thunder": {"patrol_xiaolin": {"choice": "advance"}, "settle_chen_loan": {"choice": "charter_fleet"}, "hire_liping": {}, "retest_water": {}},
		"east_hall_beam": {"inspect_beam": {}, "negotiate_craft": {"choice": "respect_craft"}, "raise_beam": {"step": "align", "index": 1}},
		"nature_school_bell": {"plan_school": {"choice": "rammed_earth_campus"}, "build_wetland": {"step": "open_gate"}, "ring_bell": {"step": "ring"}},
		"craft_and_stay": {"co_create_basket": {"step": "thread", "index": 1}, "upgrade_homestay": {"step": "proposal", "choice": "eco_septic"}, "open_market": {"step": "light"}},
		"good_neighbor_pact": {"survey_merchants": {"concern": "cost"}, "draft_pact": {"clause": "rebate", "choice": "tiered_voluntary"}, "hang_plaque": {"step": "brand"}},
		"viral_weekend": {"inspect_crisis": {"evidence": "litter"}, "guide_ajie": {"choice": "appointment_guide"}, "veto_camp": {"choice": "cast_veto"}},
		"longwuli_home": {"resolve_frictions": {"issue": "noise"}, "share_dinner": {"step": "serve", "dish": "bamboo_pork"}, "hire_manager": {"step": "course", "night": "wednesday", "lesson": "craft"}},
		"dual_directors_charter": {"expand_phase_two": {"step": "inspect"}, "sign_directors": {"director": "environment"}, "watch_fireflies": {"step": "board"}},
		"five_villages_river": {"convene_villages": {"village": "wangweishan", "team": "chen_wang_lin", "relic": "cleaver"}, "seal_shanshui_v2": {}},
	}
	for id: String in Sim.RULES:
		var state := Sim.initial_state()
		state["warmth"] = -1
		state["tokens"] = 40
		state["vetoes"] = 2
		state["clarity"] = 78
		state["nextRebate"] = 8
		state["spring"] = true
		for other: String in all_done:
			if other != id:
				state["tasks"][other]["done"] = true
		var ops := Sim.available(state, id)
		for op: String in ops:
			var probe := {"chapterMap": state.duplicate(true)}
			var args: Dictionary = sample_args.get(id, {}).get(op, {})
			var events := Sim.settle(probe, id, op, args)
			_check(not events.is_empty(), "warmth == -1 probe: %s.%s must settle cleanly when offered" % [id, op])

	# Explicit regression test for Task 12 observe at warmth == -1 (previously softlocked).
	var t12 := Sim.initial_state()
	t12["warmth"] = -1
	t12["tokens"] = 44
	t12["clarity"] = 88
	t12["nextRebate"] = 8
	t12["spring"] = true
	t12["tasks"]["viral_weekend"]["done"] = true
	t12["tasks"]["longwuli_home"]["done"] = true
	t12["tasks"]["dual_directors_charter"] = {
		"map_inspected": true, "phase_two_expanded": true, "seal_mask": 3,
		"directors_signed": true, "bus_boarded": true, "creek_arrived": true, "done": false,
	}
	var sim12 := {"chapterMap": t12}
	var ev12 := Sim.settle(sim12, "dual_directors_charter", "watch_fireflies", {"step": "observe"})
	_check(not ev12.is_empty() and sim12.chapterMap.tasks.dual_directors_charter.done,
		"Task 12 watch_fireflies(observe) must not void settlement at warmth == -1")
	_check(sim12.chapterMap.clarity == 96 and sim12.chapterMap.warmth == -1 and sim12.chapterMap.tokens == 52,
		"Task 12 observe at warmth == -1 still applies clarity +8 and rebate +8 without crashing warmth")


func _test_legacy_save_compatibility() -> void:
	# 1. Pre-audit save missing nextRebate and storm_applied restores safely.
	var ancient := Sim.restore({
		"clarity": 52, "warmth": 49, "tokens": 27, "vetoes": 2, "spring": true,
		"tasks": {
			"chen_accounts": {"compensation": true, "work_note": true, "done": true},
			"spring_thunder": {"xiaolin_choice": "advance", "chen_settled": true, "chen_choice": "charter_fleet", "liping_hired": true, "done": true},
		},
	})
	_check(ancient.nextRebate == 0 and ancient.tasks.viral_weekend.storm_applied == false,
		"Pre-audit save defaults nextRebate=0 and storm_applied=false")

	# 2. Legacy mid-storm save (compromise_accepted=true, no storm_applied, clarity=78, nextRebate=8).
	var mid_storm_raw := {
		"clarity": 78, "warmth": 86, "tokens": 37, "vetoes": 2, "nextRebate": 8, "spring": true,
		"tasks": {
			"good_neighbor_pact": {"done": true},
			"viral_weekend": {
				"evidence_mask": 7, "crisis_inspected": true, "ajie_guided": true,
				"ajie_mode": "appointment_guide", "compromise_accepted": true, "done": false,
			},
		},
	}
	var sim := {"chapterMap": Sim.restore(JSON.parse_string(JSON.stringify(mid_storm_raw)))}
	_check(not sim.chapterMap.tasks.viral_weekend.storm_applied, "Legacy mid-storm save loads with storm_applied=false")
	_step(sim, "viral_weekend", "veto_camp", {"choice": "compromise_rectify"})
	_check([sim.chapterMap.clarity, sim.chapterMap.tokens, sim.chapterMap.nextRebate, sim.chapterMap.tasks.viral_weekend.storm_applied] == [76, 25, 5, true],
		"Legacy mid-storm rectify reconciles clarity=76, tokens=25, nextRebate=5, storm_applied=true")
	var profile := {"empathy": true, "xiaolin": "advance", "chen": "charter_fleet", "beam": "respect_craft", "split": [7, 2, 1], "ajie": "appointment_guide", "camp": "compromise_rectify"}
	_run_task(sim, "longwuli_home", profile)
	_run_task(sim, "dual_directors_charter", profile)
	_run_task(sim, "five_villages_river", profile)
	_check(_summary(sim.chapterMap) == [84, 96, 37, 2, 5, "lesson_in_waves"],
		"Legacy mid-storm save continues cleanly to lesson_in_waves: %s" % str(_summary(sim.chapterMap)))

	# 3. Completed legacy Task 13 save preserves frozen chronicle snapshot.
	var old_finished := Sim.restore({
		"clarity": 96, "warmth": 100, "tokens": 44, "vetoes": 1, "nextRebate": 8, "spring": true,
		"tasks": {
			"five_villages_river": {
				"relic_mask": 255, "villages_convened": true, "ending_tier": "true_upstream",
				"ending_clarity": 96, "ending_warmth": 100, "ending_tokens": 44, "ending_vetoes": 1, "ending_rebate": 8, "done": true,
			},
		},
	})
	var rec: Dictionary = old_finished.tasks.five_villages_river
	_check(rec.done and rec.ending_tier == "true_upstream" and rec.ending_tokens == 44 and rec.ending_warmth == 100,
		"Completed legacy finale save preserves frozen chronicle metrics verbatim")


func _test_map_rebate_linkage() -> void:
	var scratch := DirAccess.create_temp("upstream-balance-map")
	var dir := scratch.get_current_dir()
	var store := root.get_node("GameStore")
	var prefs := root.get_node("EntryPreferences")
	store.save_path = dir.path_join("campaign.json")
	store.map_save_path = dir.path_join("chapter.json")
	store.meta_path = dir.path_join("meta.json")
	root.get_node("OldVisit").save_path = dir.path_join("visits.json")
	prefs.save_path = dir.path_join("prefs.json")
	prefs.reduced_motion = true

	var seeded := Sim.initial_state()
	seeded.spring = true
	seeded.tokens = 52
	seeded.warmth = 96
	seeded.clarity = 96
	seeded.nextRebate = 8
	var f := FileAccess.open(store.map_save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "map": seeded}))
	f.close()
	store.begin_chapter_map()

	change_scene_to_file(HUB)
	await scene_changed
	await process_frame
	var hub := current_scene
	hub.activate_item("book")
	for _tick in 60:
		if hub.page == hub.Page.MAP:
			break
		await physics_frame
	var pano := hub.get_node("Panorama")
	var footer := pano.get_node("Footer")
	var fund_btn: Button = footer.actions["fund"]
	_check("下季反哺 +8" in fund_btn.tooltip_text, "Panorama fund tooltip displays active nextRebate (+8)")
	_check(hub._react({"id": "good_neighbor_pact", "group": "cue", "key": "neighbor_pact_hung", "before": null, "after": {"merchants": 60, "tokens": 12}})
		and footer._annotation == "+12 枚", "Panorama fund_return reads dynamic tokens=12 from cue payload")
	_check(hub._react({"id": "good_neighbor_pact", "group": "cue", "key": "neighbor_pact_hung", "before": null, "after": {"merchants": 60}})
		and footer._annotation == "+10 枚", "Panorama fund_return falls back to +10 枚 for legacy payload")
	_check(hub._react({"id": "good_neighbor_pact", "group": "progress", "key": "nextRebate", "before": 3, "after": 8})
		and footer._annotation == "回流 +5", "Panorama reacts to positive nextRebate progress change")
	_check(hub._react({"id": "viral_weekend", "group": "progress", "key": "nextRebate", "before": 8, "after": 5})
		and footer._annotation == "回流 -3", "Panorama reacts to negative nextRebate storm change")
	unload_current_scene()
	for _tick in 6:
		await physics_frame


func _run() -> void:
	_test_full_matrix()
	_test_act1_order_invariance()
	_test_canonical_routes_and_fixtures()
	_test_legacy_spring_nodes_stress()
	_test_warmth_minus_one_probe()
	_test_legacy_save_compatibility()
	await _test_map_rebate_linkage()
	if failures.is_empty():
		print("PASS: 2,304-route matrix (258/894/1152), parallel invariance, legacy stress, warmth==-1 probe, old saves and map rebate linkage")
	quit(0 if failures.is_empty() else 1)

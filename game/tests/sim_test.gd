extends SceneTree
## Unit tests for T02 (simulation core) and T03 (cards, endings, ledger, interlude).

const Config = preload("res://src/sim/config.gd")
const Rng = preload("res://src/sim/rng.gd")
const Sim = preload("res://src/sim/step.gd")
const Negotiate = preload("res://src/sim/negotiate.gd")
const Table = preload("res://src/sim/roundtable.gd")
const Progress = preload("res://src/sim/progress.gd")
const Selectors = preload("res://src/sim/selectors.gd")
const Endings = preload("res://src/sim/endings.gd")
const Market = preload("res://src/sim/market_day.gd")

var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_negotiate_three_outcomes()
	_test_no_sign_stays_class_iv()
	_test_all_sign_delay_then_drop()
	_test_arrears_reduces_horizon()
	_test_same_seed_determinism()
	_test_immutability()
	_test_all_card_options()
	_test_card_scheduling()
	_test_interlude_four_outcomes()
	_test_four_endings()
	_test_ledger_priority_and_fallback()
	_test_visitors_and_delayed_load()
	_test_market_day()
	_test_experience_and_grant()
	_test_chapter_votes()
	_test_campaign_outcomes()

	if failures.is_empty():
		print("PASS: Simulation, population, progression, chapter votes and hands-on markets")
		quit(0)
	else:
		for f in failures:
			push_error("FAIL: " + f)
		quit(1)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)


func _test_negotiate_three_outcomes() -> void:
	var s := Sim.initial_state(42)
	# h04 has horizon 3.0 -> floor m = 1.3 - 0.3 = 1.0
	var r_accept := Sim.step(s, {"type": "offer", "id": "h04", "tier": 1.0, "helpNeed": false, "guard": false})
	_check(r_accept["offer"]["kind"] == "accept", "h04 accepts 100% tier at horizon 3.0")
	_check(r_accept["state"]["households"]["h04"]["signed"] != null, "h04 marked signed on accept")

	var r_counter := Sim.step(s, {"type": "offer", "id": "h04", "tier": 0.8, "helpNeed": false, "guard": false})
	_check(r_counter["offer"]["kind"] == "counter", "h04 counters 80% tier")
	_check(is_equal_approx(float(r_counter["offer"]["tier"]), 1.0), "h04 counter tier is 100%")
	var r_acc_cnt := Sim.step(r_counter["state"], {"type": "acceptCounter", "id": "h04", "tier": 1.0})
	_check(r_acc_cnt["offer"]["kind"] == "accept" and r_acc_cnt["state"]["households"]["h04"]["signed"] != null, "acceptCounter signs household")

	# h02 has horizon 0.5 -> floor m = 1.25 > 1.2 -> refuses even 120%
	var r_refuse := Sim.step(s, {"type": "offer", "id": "h02", "tier": 1.2, "helpNeed": false, "guard": false})
	_check(r_refuse["offer"]["kind"] == "refuse", "h02 refuses 120% tier at horizon 0.5")
	_check(r_refuse["state"]["households"]["h02"]["signed"] == null, "h02 stays unsigned on refuse")

	# After visit(ask) -> knowledge 1, helpNeed raises h02 horizon to 1.5 -> floor m = 1.15 -> 120% accepted!
	var r_ask := Sim.step(s, {"type": "visit", "id": "h02", "option": "ask"})
	_check(int(r_ask["state"]["households"]["h02"]["knowledge"]) == 1, "visit ask raises knowledge to 1")
	var r_helped := Sim.step(r_ask["state"], {"type": "offer", "id": "h02", "tier": 1.2, "helpNeed": true, "guard": false})
	_check(r_helped["offer"]["kind"] == "accept", "h02 accepts 120% after helpNeed raises horizon to 1.5")
	_check(bool(r_helped["state"]["households"]["h02"]["needResolved"]), "helpNeed marks needResolved")
	_check(is_equal_approx(float(r_helped["state"]["fund"]), Config.FUND0 - 0.3), "helpNeed deducts 0.3 from fund")

	# h01 listen need resolved by family option without spending money
	var r_listen := Sim.step(s, {"type": "visit", "id": "h01", "option": "family"})
	_check(bool(r_listen["state"]["households"]["h01"]["needResolved"]), "h01 listen need resolved by family")
	_check(is_equal_approx(float(r_listen["state"]["households"]["h01"]["horizon"]), 3.0), "h01 listen need adds +1 horizon")
	_check(is_equal_approx(float(r_listen["state"]["fund"]), Config.FUND0), "listen need costs no fund")
	var later: Dictionary = r_accept["state"]
	later = Sim.step(later, {"type": "visit", "id": "h04", "option": "ask"})["state"]
	var helped_later := Sim.step(later, {"type": "offer", "id": "h04", "tier": 1.2, "helpNeed": true})
	_check(helped_later["offer"]["kind"] == "supported" and helped_later["state"]["households"]["h04"]["signed"]["tier"] == 1.0, "A follow-up helps a signed household without changing the original contract")


func _test_no_sign_stays_class_iv() -> void:
	var s := Sim.initial_state(100)
	var rng := Rng.new(100)
	for _r in 6:
		var res := Sim.step(s, {"type": "settle"}, rng)
		s = res["state"]
	_check(is_equal_approx(float(s["c"]), 60.0), "No signing keeps C at 60.0")
	_check(int(s["waterClass"]) == 4, "No signing stays at Water Class IV")


func _test_all_sign_delay_then_drop() -> void:
	var s := Sim.initial_state(7)
	# Set high horizon and sign all 8 so none defect
	for id: String in Config.HOUSEHOLD_IDS:
		s["households"][id]["horizon"] = 5.0
		s["households"][id]["signed"] = {"tier": 0.8, "mode": "trust", "round": 1}
	var rng := Rng.new(7)
	var r1 := Sim.step(s, {"type": "settle"}, rng)
	_check(is_equal_approx(float(r1["state"]["c"]), 60.0), "R1 after all sign: C stays 60 due to 2-round delay")
	var r2 := Sim.step(r1["state"], {"type": "settle"}, rng)
	_check(is_equal_approx(float(r2["state"]["c"]), 60.0), "R2 after all sign: C stays 60 due to 2-round delay")
	var r3 := Sim.step(r2["state"], {"type": "settle"}, rng)
	_check(float(r3["state"]["c"]) < 40.0, "R3 after all sign: C drops significantly (got %.2f)" % float(r3["state"]["c"]))
	var r4 := Sim.step(r3["state"], {"type": "settle"}, rng)
	var r5 := Sim.step(r4["state"], {"type": "settle"}, rng)
	_check(int(r5["state"]["waterClass"]) == 1, "R5 after all sign without defection reaches Class I")


func _test_arrears_reduces_horizon() -> void:
	var s := Sim.initial_state(9)
	s["fund"] = 0.5
	s["households"]["h01"]["horizon"] = 3.0
	s["households"]["h01"]["signed"] = {"tier": 1.0, "mode": "trust", "round": 1}
	# h01 area 2 -> comp = 1.0 > 0.5 fund -> arrears!
	var res := Sim.step(s, {"type": "settle"}, Rng.new(9))
	_check("h01" in res["report"]["arrears"], "Insufficient fund puts h01 into arrears")
	_check(float(res["state"]["fund"]) >= 0.0, "Fund never goes negative")
	_check(is_equal_approx(float(res["state"]["households"]["h01"]["horizon"]), 2.0), "Arrears reduces horizon by 1.0")


func _test_same_seed_determinism() -> void:
	var run := func(seed_val: int) -> Dictionary:
		var s := Sim.initial_state(seed_val)
		var rng := Rng.new(seed_val)
		s = Sim.step(s, {"type": "offer", "id": "h04", "tier": 1.0, "helpNeed": false, "guard": false}, rng)["state"]
		s = Sim.step(s, {"type": "offer", "id": "h01", "tier": 1.2, "helpNeed": false, "guard": false}, rng)["state"]
		s = Sim.step(s, {"type": "chooseCard", "cardId": "E01", "option": "c"}, rng)["state"]
		for _i in 3:
			s = Sim.step(s, {"type": "settle"}, rng)["state"]
		return s
	var a: Dictionary = run.call(123456)
	var b: Dictionary = run.call(123456)
	_check(JSON.stringify(a) == JSON.stringify(b), "Same seed and actions produce byte-identical GameState")


func _test_immutability() -> void:
	var s := Sim.initial_state(55)
	var before := JSON.stringify(s)
	var _res := Sim.step(s, {"type": "chooseCard", "cardId": "E01", "option": "b"})
	_check(JSON.stringify(s) == before, "step() does not mutate input state")


func _test_all_card_options() -> void:
	var base := Sim.initial_state(11)
	# E01 A, B, C
	var e1a: Dictionary = Sim.step(base, {"type": "chooseCard", "cardId": "E01", "option": "a"})["state"]
	_check(is_equal_approx(float(e1a["loadMultNext"]), 0.7) and is_equal_approx(float(e1a["households"]["h01"]["horizon"]), 1.5), "E01 A lowers loadMultNext & horizonAll")
	var e1b: Dictionary = Sim.step(base, {"type": "chooseCard", "cardId": "E01", "option": "b"})["state"]
	_check(is_equal_approx(float(e1b["fund"]), Config.FUND0 - 3.0) and is_equal_approx(float(e1b["priceMod"]), 0.95), "E01 B deducts fund and lowers priceMod")
	var e1c: Dictionary = Sim.step(base, {"type": "chooseCard", "cardId": "E01", "option": "c"})["state"]
	_check(is_equal_approx(float(e1c["fund"]), Config.FUND0 - 1.0) and bool(e1c["flags"]["monitoring"]), "E01 C enables monitoring")

	# E02 A, B, C
	var e2a: Dictionary = Sim.step(base, {"type": "chooseCard", "cardId": "E02", "option": "a"})["state"]
	_check(String(e2a["contractMode"]) == "buyout", "E02 A sets buyout mode")
	var e2b: Dictionary = Sim.step(base, {"type": "chooseCard", "cardId": "E02", "option": "b"})["state"]
	_check(String(e2b["contractMode"]) == "trust" and is_equal_approx(float(e2b["households"]["h01"]["horizon"]), 2.5), "E02 B keeps trust & +0.5 horizonAll")
	var e2c: Dictionary = Sim.step(base, {"type": "chooseCard", "cardId": "E02", "option": "c"})["state"]
	_check(String(e2c["contractMode"]) == "lease", "E02 C sets lease mode")

	# E04 A, B, C
	var e4a: Dictionary = Sim.step(base, {"type": "chooseCard", "cardId": "E04", "option": "a"})["state"]
	_check(int(e4a["guardSlots"]) == 2 and bool(e4a["flags"]["monitoring"]), "E04 A adds 2 guard slots & monitoring")
	var e4b: Dictionary = Sim.step(base, {"type": "chooseCard", "cardId": "E04", "option": "b"})["state"]
	_check(is_equal_approx(float(e4b["fixedPerRound"]), -1.5) and is_equal_approx(float(e4b["defectMult"]), 0.5) and bool(e4b["flags"]["monitoring"]), "E04 B adds fixed cost, lowers defectMult, monitoring")
	var e4c: Dictionary = Sim.step(base, {"type": "chooseCard", "cardId": "E04", "option": "c"})["state"]
	_check(is_equal_approx(float(e4c["fixedPerRound"]), -0.5) and is_equal_approx(float(e4c["defectMult"]), 0.8) and is_equal_approx(float(e4c["households"]["h01"]["horizon"]), 2.25), "E04 C adds small fixed cost, lowers defectMult, +0.25 horizonAll")

	# E05 A (with and without monitoring), B, C
	var e5a_no_mon: Dictionary = Sim.step(base, {"type": "chooseCard", "cardId": "E05", "option": "a"})["state"]
	_check(bool(e5a_no_mon["flags"]["dataPublic"]) and is_equal_approx(float(e5a_no_mon["households"]["h01"]["horizon"]), 2.5), "E05 A without monitoring gives +0.5 horizonAll")
	var e5a_mon: Dictionary = Sim.step(e1c, {"type": "chooseCard", "cardId": "E05", "option": "a"})["state"]
	_check(is_equal_approx(float(e5a_mon["households"]["h01"]["horizon"]), 3.0), "E05 A with monitoring gives +1.0 horizonAll")
	var e5b: Dictionary = Sim.step(base, {"type": "chooseCard", "cardId": "E05", "option": "b"})["state"]
	_check(is_equal_approx(float(e5b["households"]["h01"]["horizon"]), 1.75), "E05 B gives -0.25 horizonAll")
	var e5c: Dictionary = Sim.step(base, {"type": "chooseCard", "cardId": "E05", "option": "c"})["state"]
	_check(bool(e5c["flags"]["dataPublicDelayed"]) and not bool(e5c["flags"]["dataPublic"]), "E05 C sets dataPublicDelayed")

	# E06 A, B, C with target h02 (neighbors: h01, h03)
	var with_target: Dictionary = e4a.duplicate(true)
	with_target["lastDetected"] = "h02"
	with_target["households"]["h02"]["horizon"] = 2.5
	with_target["households"]["h02"]["signed"] = {"tier": 1.0, "mode": "trust", "round": 1}
	var e6a: Dictionary = Sim.step(with_target, {"type": "chooseCard", "cardId": "E06", "option": "a"})["state"]
	_check(is_equal_approx(float(e6a["households"]["h02"]["horizon"]), 1.5) and "h02" in e6a["skipPaymentIds"] and is_equal_approx(float(e6a["defectMult"]), 0.8), "E06 A docks target horizon, skips payment, lowers defectMult")
	var e6b: Dictionary = Sim.step(with_target, {"type": "chooseCard", "cardId": "E06", "option": "b"})["state"]
	_check(bool(e6b["households"]["h02"]["evicted"]) and e6b["households"]["h02"]["signed"] == null and is_equal_approx(float(e6b["households"]["h01"]["horizon"]), 1.5), "E06 B evicts target and lowers neighbors horizon")
	var e6c: Dictionary = Sim.step(with_target, {"type": "chooseCard", "cardId": "E06", "option": "c"})["state"]
	_check(is_equal_approx(float(e6c["fund"]), Config.FUND0 - 3.0) and bool(e6c["households"]["h02"]["guard"]) and is_equal_approx(float(e6c["households"]["h03"]["horizon"]), 0.5), "E06 C spends fund, raises target, hires guard, lowers h03")


func _test_card_scheduling() -> void:
	var s := Sim.initial_state(1)
	_check(Sim.card_for_round(s) == "E01", "R1 card is E01")
	s["round"] = 2
	_check(Sim.card_for_round(s) == "E02", "R2 card is E02")
	s["round"] = 3
	_check(Sim.card_for_round(s) == "E04", "R3 card is E04")
	s["round"] = 4
	_check(Sim.card_for_round(s) == "E05", "R4 card is E05 when no defection detected")
	s["lastDetected"] = "h02"
	_check(Sim.card_for_round(s) == "E06", "R4 card is E06 when defection detected")
	s["cardsDrawn"].append("E06")
	s["round"] = 5
	_check(Sim.card_for_round(s) == "E05", "R5 card is E05 after R4 drew E06")
	s["cardsDrawn"].append("E05")
	s["round"] = 6
	_check(Sim.card_for_round(s) == "", "R6 has no event card")


func _test_interlude_four_outcomes() -> void:
	# Signed version
	var s_signed := Sim.initial_state(21)
	s_signed["round"] = 4
	s_signed["flags"]["monitoring"] = true
	s_signed["households"]["h02"]["signed"] = {"tier": 1.2, "mode": "trust", "round": 2}
	s_signed["households"]["h02"]["horizon"] = 4.0
	var r_go := Sim.step(s_signed, {"type": "interlude", "choice": "go"})
	_check(String(r_go["state"]["households"]["h02"]["forcedNextRound"]) == "defect", "Signed interlude go forces defect")
	var r_go_settle := Sim.step(r_go["state"], {"type": "settle"}, Rng.new(21))
	_check("h02" in r_go_settle["report"]["defected"] and "h02" in r_go_settle["report"]["detected"], "Forced defect triggers and is detected")

	var s_signed_low := Sim.initial_state(21)
	s_signed_low["round"] = 4
	s_signed_low["households"]["h02"]["signed"] = {"tier": 1.2, "mode": "trust", "round": 2}
	s_signed_low["households"]["h02"]["horizon"] = 0.5
	var r_stay := Sim.step(s_signed_low, {"type": "interlude", "choice": "stay"})
	_check(is_equal_approx(float(r_stay["state"]["households"]["h02"]["horizon"]), 1.0), "Signed interlude stay gives +0.5 horizon")
	var r_stay_settle := Sim.step(r_stay["state"], {"type": "settle"}, Rng.new(21))
	_check(not ("h02" in r_stay_settle["report"]["defected"]), "Signed interlude stay guarantees compliance")

	# Unsigned version
	var s_uns := Sim.initial_state(22)
	s_uns["round"] = 4
	var r_uns_go := Sim.step(s_uns, {"type": "interlude", "choice": "go"})
	_check(r_uns_go["state"]["households"]["h02"]["signed"] == null, "Unsigned interlude go leaves h02 unsigned")
	var r_knock := Sim.step(s_uns, {"type": "interlude", "choice": "knock"})
	_check(r_knock["state"]["households"]["h02"]["signed"] != null and is_equal_approx(float(r_knock["state"]["households"]["h02"]["signed"]["tier"]), 1.0), "Unsigned interlude knock signs h02 at 100%")
	_check(is_equal_approx(float(r_knock["state"]["households"]["h02"]["horizon"]), 1.0), "Unsigned interlude knock adds +0.5 horizon")


func _test_four_endings() -> void:
	var s_crisis := Sim.initial_state(1)
	s_crisis["waterClass"] = 4
	_check(Sim.ending_of(s_crisis) == "crisis", "Class IV yields crisis ending")

	var s_green := Sim.initial_state(1)
	s_green["waterClass"] = 2
	for id: String in Config.HOUSEHOLD_IDS:
		s_green["households"][id]["horizon"] = 3.0
	_check(Sim.ending_of(s_green) == "green", "Class II + avgHorizon >= 2.5 yields green ending")

	var s_island := Sim.initial_state(1)
	s_island["waterClass"] = 1
	for id: String in Config.HOUSEHOLD_IDS:
		s_island["households"][id]["horizon"] = 1.5
	_check(Sim.ending_of(s_island) == "island", "Class I + avgHorizon < 2.5 yields island ending")

	var s_way := Sim.initial_state(1)
	s_way["waterClass"] = 3
	_check(Sim.ending_of(s_way) == "onTheWay", "Class III yields onTheWay ending")


func _test_ledger_priority_and_fallback() -> void:
	var s := Sim.initial_state(1)
	s["households"]["h02"]["signed"] = {"tier": 1.2, "mode": "trust", "round": 2}
	s["households"]["h02"]["defectCount"] = 0
	s["interludeChoice"] = "stay"
	var entries: Array = [
		{"id": "a", "who": "h02", "priority": 10, "when": {"signed": true, "interlude": "stay"}, "text": "stayed"},
		{"id": "b", "who": "h02", "priority": 0, "when": {}, "text": "fallback"},
	]
	var lines := Sim.ledger_lines(s, entries)
	_check(lines.size() == 11, "Ledger returns 11 entries")
	_check(lines[1]["text"] == "stayed", "Ledger selects highest priority matching entry")


func _test_visitors_and_delayed_load() -> void:
	var small := Sim.initial_state(77)
	small["waterClass"] = 1
	small["c"] = 12.0
	small["creekQueue"] = [12.0, 12.0]
	for h: Dictionary in small["households"].values():
		h["signed"] = {"tier": 1.0, "mode": "buyout", "round": 1}
	var full: Dictionary = Sim.step(small, {"type": "guestLimit", "limit": 24})["state"]
	var demand: Dictionary = Selectors.season_booking(full)
	_check(demand["guests"] == 24 and demand["overflow"] == 16, "Demand and village capacity constrain actual attendance")
	var forecast := Progress.water_forecast(full)
	for season in 3:
		var low := Sim.step(small, {"type": "settle"})
		var high := Sim.step(full, {"type": "settle"})
		small = low["state"]
		full = high["state"]
		if season < 2:
			_check(is_equal_approx(small["c"], full["c"]) and is_equal_approx(full["c"], forecast[season]), "New guest load waits two half-years")
		if season == 0:
			_check(high["report"]["localMoney"] > low["report"]["localMoney"] and full["fund"] > small["fund"], "Guests pay the fund on arrival")
			_check(high["report"]["load"] > low["report"]["load"] and full["newResidents"] == 0 and small["newResidents"] == 1, "Crowding changes runoff and willingness to move")
	_check(float(full["c"]) > float(small["c"]) + 10 and full["waterClass"] > small["waterClass"], "A year later the two admission choices produce different water classes")
	var insolvent := Sim.initial_state(7)
	insolvent["fund"] = 0.0
	insolvent["households"]["h01"]["signed"] = {"tier": 1.0, "mode": "trust", "round": 1}
	var unpaid := Sim.step(insolvent, {"type": "settle"})
	insolvent["waterClass"] = 2
	insolvent["c"] = 30
	insolvent["guestLimit"] = 12
	var paid := Sim.step(insolvent, {"type": "settle"})
	_check("h01" in unpaid["report"]["arrears"] and paid["report"]["arrears"].is_empty(), "Visitor returns pay the upstream contract in the same season")
	_check(paid["state"]["households"]["h01"]["horizon"] > unpaid["state"]["households"]["h01"]["horizon"], "Paying a contract feeds back into household horizon")


func _test_market_day() -> void:
	var state := Sim.initial_state(77)
	state["finished"] = true
	state["c"] = 12.0
	state["creekQueue"] = [12.0, 12.0]
	state["waterClass"] = 1
	state["fund"] = 60.0
	for h: Dictionary in state["households"].values():
		h["horizon"] = 5.0
		h["signed"] = {"tier": 1.0, "mode": "trust", "round": 1}
	state = Sim.step(state, {"type": "adoptMotion", "chapter": "water", "motion": "rota"})["state"]
	var opening := {"type": "openMarket", "chapter": "water", "season": 0}
	var close := {"type": "followUp", "chapter": "water", "season": 0}
	var started := Sim.step(state, opening)
	var fair: Dictionary = started["state"]
	_check(started["applied"] and state["marketDay"].is_empty(), "Market opening is immutable")
	_check(not Sim.step(fair, opening)["applied"] and not Sim.step(fair, close)["applied"], "A queue cannot be reset or settled while parties wait")
	_check(not Sim.step(fair, {"type":"followUp", "chapter":"water", "season":0, "closeGate":true})["applied"], "Early closure requires a funded pledge or full capacity")
	var street := Market.tally(fair, "street")
	var bamboo := Market.tally(fair, "bamboo")
	_check(street["guests"] == bamboo["guests"] and street["guestMoney"] > bamboo["guestMoney"] and street["load"] > bamboo["load"], "The same six people give two genuine price and runoff offers")
	var calm := fair
	var rush := fair
	for i in fair["marketDay"]["parties"].size():
		var party_size := int(fair["marketDay"]["parties"][i]["size"])
		var route := "bridge"
		var current := Market.tally(calm)
		if party_size + int(current["guests"]) <= int(current["capacity"]):
			route = "bamboo" if Market.can_route(calm["marketDay"], i, "bamboo") else "street"
		calm = Sim.step(calm, {"type": "routeParty", "party": i, "route": route})["state"]
		rush = Sim.step(rush, {"type": "routeParty", "party": i, "route": "street"})["state"]
		if i == 0:
			_check(not Market.can_route(calm["marketDay"], 1, "bamboo"), "Six occupied stools keep the next group out")
			_check(not Sim.step(calm, {"type":"routeParty", "party":0, "route":"street"})["applied"], "Stale drop cannot take money twice")
	_check(is_equal_approx(float(calm["fund"]), float(fair["fund"])) and calm["reports"].is_empty(), "Preview and routing do not post revenue before closing")
	var planned := Market.tally(calm)
	calm = Sim.step(calm, close)["state"]
	rush = Sim.step(rush, close)["state"]
	var receipt: Dictionary = calm["reports"].back()
	var busy: Dictionary = rush["reports"].back()
	_check(is_equal_approx(receipt["localMoney"], planned["localMoney"]) and is_equal_approx(receipt["visitorLoad"], planned["load"]), "Closing posts exactly the previewed take and runoff")
	_check(calm["marketDay"].is_empty() and not Sim.step(calm, close)["applied"], "A closed market cannot be charged again")
	_check(receipt["market"]["bridge"] + receipt["guests"] == 24 and receipt["guests"] == 8 and busy["guests"] == 24, "Every member of every party has exactly one destination")
	_check(Progress.record(calm)["counts"]["market"] == 1 and Progress.record(rush)["counts"]["market"] == 0, "Pledge rewards a funded, uncrowded market")
	_check(busy["fundAfter"] > receipt["fundAfter"] and receipt["residents"] > busy["residents"], "Trade and crowding affect the actual fund and homes")
	for season in [1, 2]:
		var action := {"type": "followUp", "chapter": "water", "season": season}
		calm = Sim.step(calm, action)["state"]
		rush = Sim.step(rush, action)["state"]
		if season == 1:
			_check(is_equal_approx(calm["c"], rush["c"]), "The market plume is still upstream six months later")
	_check(is_equal_approx(rush["reports"].back()["arrival"], busy["load"]) and rush["waterClass"] > calm["waterClass"], "Two following samples later, actual crowding changes reservoir class")
	var empty := state.duplicate(true)
	empty["waterClass"] = 4
	empty = Sim.step(empty, opening)["state"]
	var closed_empty := Sim.step(empty, close)
	_check(empty["marketDay"]["parties"].is_empty() and closed_empty["applied"] and Progress.record(closed_empty["state"])["counts"]["market"] == 0, "A dry market closes cleanly with no visitors or experience")
	var repeat := fair.duplicate(true)
	repeat["minutes"].back()["marketPledge"] = true
	for i in repeat["marketDay"]["parties"].size():
		var tally := Market.tally(repeat)
		var count := int(repeat["marketDay"]["parties"][i]["size"])
		var route := "street" if int(tally["guests"]) + count <= int(tally["capacity"]) else "bridge"
		repeat = Sim.step(repeat, {"type":"routeParty", "party":i, "route":route})["state"]
	repeat = Sim.step(repeat, close)["state"]
	_check(repeat["reports"].back()["market"]["keptWord"] and not repeat["reports"].back()["market"].has("earned"), "A second kept pledge in one chapter cannot reward XP again")


func _test_experience_and_grant() -> void:
	var state := Sim.initial_state(9)
	for i in 2:
		state = Sim.step(state, {"type": "visit", "option": "ask", "id": "h02"})["state"]
		state = Sim.step(state, {"type": "offer", "id": "h02", "tier": 1.2, "helpNeed": true})["state"]
	_check(Progress.record(state)["xp"] == 3 and state["walkLeft"] == 3, "Repeat questions and help do not farm experience or refill the current season")
	state = Sim.step(state, {"type": "settle"})["state"]
	_check(state["walkLeft"] == 4, "Three experience grants an extra visit next half-year")
	for id: String in ["h01", "h03", "h04", "h05"]:
		state["households"][id]["knowledge"] = 1
		state["households"][id]["needResolved"] = true
	state["finished"] = true
	state["fund"] = 1.0
	_check(Progress.record(state)["rank"] == 3, "Fourteen points unlock the matching grant")
	var vote := Table.ballot(state, "water", "ditch")
	_check(vote["cost"] == 1.0 and vote["grant"] == 1.0 and vote["passes"], "Grant can unlock an otherwise unaffordable motion")
	var adopted := Sim.step(state, {"type": "adoptMotion", "chapter": "water", "motion": "ditch"})
	_check(adopted["state"]["fund"] == 0.0 and state["fund"] == 1.0, "Charge is exact and input is immutable")
	var missed_maintenance := Sim.step(adopted["state"], {"type":"followUp", "chapter":"water", "season":0})
	_check(missed_maintenance["state"]["unfundedLoad"] > 0.0, "Missing maintenance reduces next season's water treatment")


func _test_chapter_votes() -> void:
	var state := Sim.initial_state(17)
	_check(Table.ballot(state, "water", "rota").is_empty(), "Cannot vote before Act One is settled")
	for i in Config.ROUNDS:
		state = Sim.step(state, {"type":"settle"})["state"]
	state["fund"] = 0.0
	_check(not Table.ballot(state, "water", "baskets")["passes"] and not Table.ballot(state, "water", "ditch")["affordable"], "Poor water and empty funds block different proposals")
	for chapter: String in Config.CHAPTERS:
		if chapter != "water":
			_check(Table.ballot(state, chapter, Config.MOTIONS[chapter].keys()[0]).is_empty(), "Field evidence precedes the chapter vote")
			var investigation := {"type":"investigate", "chapter":chapter, "note":Config.FIELD_NOTES[chapter][0]}
			state = Sim.step(state, investigation)["state"]
			_check(not Sim.step(state, investigation)["applied"], "Cannot collect the second field note")
			if chapter == "people":
				_check(Table.ballot(state, chapter, "wetland")["support"] >= 2 and Table.ballot(state, chapter, "market")["support"] == 1, "Field investigation changes which proposal has a majority")
		var action := {"type":"adoptMotion", "chapter":chapter, "motion":Config.MOTIONS[chapter].keys()[0]}
		var adopted := Sim.step(state, action)
		_check(adopted["applied"] and not Sim.step(adopted["state"], action)["applied"], "Free fallback passes once per chapter")
		state = adopted["state"]
		for season in Config.FOLLOWUP_SEASONS:
			var follow := {"type":"followUp", "chapter":chapter, "season":season}
			state = Sim.step(state, follow)["state"]
			_check(not Sim.step(state, follow)["applied"], "Repeated settlement cannot duplicate a half-year")
	_check(state["minutes"].size() == 4 and state["reports"].size() == 18 and Table.current_chapter(state) == "", "Broke village can finish all four chapters")


func _test_campaign_outcomes() -> void:
	var state := Sim.initial_state(5)
	_check(Endings.campaign_ending(state) == "crisis", "Poor water gives water shortage")
	state["reports"] = [{"overflow": 4}, {"overflow": 2}, {"overflow": 0}]
	_check(Endings.campaign_ending(state) == "crowded", "Repeated overflow and poor water give crowded ending")
	state["waterClass"] = 2
	_check(Endings.campaign_ending(state) == "quiet", "Clean water alone leaves the village quiet")
	state["newResidents"] = Config.SETTLED_NEWCOMERS
	state["policyUpkeep"] = 2.0
	_check(Endings.campaign_ending(state) == "working", "A funding shortfall leaves work to do")
	state["policyIncome"] = 2.0
	_check(Endings.campaign_ending(state) == "home", "People, clean water and recurring income sustain the village")
	state["policyIncome"] = 0.0
	state["reports"] = [{"overflow":0, "guests":12, "market":{"stallBonus":0.75}}]
	_check(Endings.campaign_ending(state) == "home", "Final outlook uses the last hands-on market when four standing tickets would fall short")

extends SceneTree
## T04 balance harness: runs 1000 games per strategy and writes tools/balance_report.md.

const Config = preload("res://src/sim/config.gd")
const Rng = preload("res://src/sim/rng.gd")
const Sim = preload("res://src/sim/step.gd")
const Negotiate = preload("res://src/sim/negotiate.gd")
const Market = preload("res://src/sim/market_scenario.gd")
const MarketDay = preload("res://src/sim/market_day.gd")

const TRIALS: int = 1000
const PAIRED_SEEDS := 100


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var slow := _run_strategy("slow_1", TRIALS)
	var money_only := _run_strategy("money_only_2_3", TRIALS)
	var help_first := _run_strategy("help_need_first", TRIALS)
	var random_s := _run_strategy("random", TRIALS)

	var pass_slow: bool = slow["classCounts"][3] >= int(TRIALS * 0.5) and float(slow["avgFund"]) > 1.0
	var pass_money: bool = float(money_only["avgBottomRound"]) >= 4.0 and float(money_only["avgBottomRound"]) <= 6.0 and money_only["bottomRate"] >= 0.5
	var pass_help: bool = help_first["classCounts"][1] > money_only["classCounts"][1]
	var pass_random: bool = (
		random_s["endingCounts"]["crisis"] > 0
		and random_s["endingCounts"]["green"] > 0
		and random_s["endingCounts"]["island"] > 0
		and random_s["endingCounts"]["onTheWay"] > 0
	)

	var md: Array[String] = [
		"# T04 模拟平衡报告（%d 局 / 策略）" % TRIALS,
		"",
		"由 `tools/balance_sim.gd` 在 `game/src/sim/config.gd` 当前配置下生成。",
		"",
		"## 策略汇总",
		"",
		"| 策略 | Ⅰ类 | Ⅱ类 | Ⅲ类 | Ⅳ类 | Ⅴ类 | 终局均 C | 终局均视野 | 终局均资金 | 资金见底率 | 见底均回合 |",
		"| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
		_row("慢签（每回合 1 户）", slow),
		_row("只给钱（每回合 2-3 户）", money_only),
		_row("优先帮急需 + 护水员", help_first),
		_row("完全随机（1000 局）", random_s),
		"",
		"## 随机策略结局分布（1000 局）",
		"",
		"- `crisis`（水源危机）：%d" % random_s["endingCounts"]["crisis"],
		"- `green`（见青山）：%d" % random_s["endingCounts"]["green"],
		"- `island`（生态孤岛）：%d" % random_s["endingCounts"]["island"],
		"- `onTheWay`（还在路上）：%d" % random_s["endingCounts"]["onTheWay"],
		"",
		"## 规格平衡标准校验",
		"",
		"- [%s] 每回合只签 1 户：R6 水质多数在Ⅲ类（%d/%d），善水池有余（均 %.2f 万）" % ["x" if pass_slow else " ", slow["classCounts"][3], TRIALS, float(slow["avgFund"])],
		"- [%s] 每回合签 2—3 户且只给钱：善水池在 R5 前后见底（见底率 %.1f%%，均第 %.2f 回合）" % ["x" if pass_money else " ", money_only["bottomRate"] * 100.0, float(money_only["avgBottomRound"])],
		"- [%s] 优先帮急需达到Ⅰ类的局数（%d）明显多于只给钱（%d）" % ["x" if pass_help else " ", help_first["classCounts"][1], money_only["classCounts"][1]],
		"- [%s] 1000 局随机策略里，四种结局全部出现" % ("x" if pass_random else " "),
		"",
	]

	var sizes := _compare_admissions()
	md.append_array([
		"## 从同一场旺季开局改变放号", "",
		"每个种子重放相同的六季走访和第一幕圆桌，再分三路，各用同样的调查和议案走完后三幕。每档 %d 局。反哺是九个回访季的游客和新住民入池合计。C 越小，水越清。" % PAIRED_SEEDS, "",
		"| 每季号牌上限 | 终局均 C | 终局均余额（万） | 终局均常住人数 | 九季反哺（万） | 超载季数 |",
		"| --- | ---: | ---: | ---: | ---: | ---: |",
	])
	for limit: int in Config.GUEST_LIMITS:
		var row: Dictionary = sizes[limit]
		md.append("| %d 人 | %.2f | %.2f | %.2f | %.2f | %.2f |" % [limit, row["c"], row["fund"], row["people"], row["returns"], row["crowded"]])
	var low: Dictionary = sizes[Config.GUEST_LIMITS.front()]
	var high: Dictionary = sizes[Config.GUEST_LIMITS.back()]
	var pass_tradeoff: bool = high["returns"] > low["returns"] and high["c"] > low["c"] and high["crowded"] > low["crowded"] and high["people"] < low["people"]
	md.append("\n- [%s] 与每季 4 个号相比，24 个号提高累计反哺，同时损失水质和常住人口。\n" % ("x" if pass_tradeoff else " "))
	var stall := _play_one_market(true)
	var rush := _play_one_market(false)
	md.append_array(["## 亲手赶同一场集", "",
		"标题试玩的固定开局。第一路照来意指路，护水钱够了就提前敲锣。第二路把所有人都送去面摊。随后两路都按四张号牌过两季，取到这次集市的水样。", "",
		"| 接法 | 来客 / 接待位 | 摊钱入池（万） | 收摊后常住人数 | 来客入溪负荷 | 一年后库水 C |",
		"| --- | ---: | ---: | ---: | ---: | ---: |"])
	for pair: Array in [["够钱收摊", stall], ["全部吃面", rush]]:
		var row: Dictionary = pair[1]
		md.append("| %s | %d / %d | %.2f | %d | %.1f | %.2f |" % [pair[0], row["guests"], row["capacity"], row["market"]["takings"], row["residents"], row["visitorLoad"], row["laterC"]])
	md.append("")
	var pass_market: bool = stall["market"]["keptWord"] and not rush["market"]["keptWord"] and rush["market"]["takings"] > stall["market"]["takings"] and rush["laterC"] > stall["laterC"] and stall["residents"] > rush["residents"]
	var report_path := ProjectSettings.globalize_path("res://../tools/balance_report.md")
	var file := FileAccess.open(report_path, FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(md))
		file.close()
	print("\n".join(md))
	if pass_slow and pass_money and pass_help and pass_random and pass_tradeoff and pass_market:
		print("PASS: All T04 balance criteria met")
		quit(0)
	else:
		print("WARN: Some T04 balance criteria missed; inspect report")
		quit(2)


func _play_one_market(stop_when_funded: bool) -> Dictionary:
	var state := Market.at_fork(77, root.get_node("GameStore").content.cards)
	var parties: Array = state["marketDay"]["parties"]
	for i in parties.size():
		var route: String = parties[i]["wish"] if stop_when_funded else "street"
		if not MarketDay.can_route(state["marketDay"], i, route):
			route = "bridge"
		state = Sim.step(state, {"type": "routeParty", "party": i, "route": route})["state"]
		if stop_when_funded and MarketDay.can_close_early(state["marketDay"], MarketDay.tally(state)):
			break
	state = Sim.step(state, {"type": "followUp", "chapter": "people", "season": 0, "closeGate": stop_when_funded})["state"]
	var receipt: Dictionary = state["reports"].back().duplicate(true)
	state = Sim.step(state, {"type": "guestLimit", "limit": 4})["state"]
	for season in [1, 2]:
		state = Sim.step(state, {"type": "followUp", "chapter": "people", "season": season})["state"]
	receipt["laterC"] = state["c"]
	return receipt


func _row(label: String, s: Dictionary) -> String:
	var cc: Dictionary = s["classCounts"]
	return "| %s | %d | %d | %d | %d | %d | %.2f | %.2f | %.2f | %.1f%% | %.2f |" % [
		label, cc[1], cc[2], cc[3], cc[4], cc[5],
		float(s["avgC"]), float(s["avgH"]), float(s["avgFund"]),
		float(s["bottomRate"]) * 100.0, float(s["avgBottomRound"]),
	]


func _run_strategy(name: String, count: int) -> Dictionary:
	var class_counts := {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
	var ending_counts := {"crisis": 0, "green": 0, "island": 0, "onTheWay": 0}
	var sum_c: float = 0.0
	var sum_h: float = 0.0
	var sum_fund: float = 0.0
	var bottom_count: int = 0
	var sum_bottom_round: float = 0.0

	for i in count:
		var seed_val: int = 1000 + i * 37
		var s := Sim.initial_state(seed_val)
		var rng := Rng.new(seed_val)
		var ai_rng := Rng.new(seed_val ^ 0x5A5A5A5A)
		var bottom_round: int = 0

		for r in range(1, Config.ROUNDS + 1):
			match name:
				"slow_1":
					s = _turn_slow(s, rng)
				"money_only_2_3":
					s = _turn_money_only(s, rng)
				"help_need_first":
					s = _turn_help_first(s, rng)
				"random":
					s = _turn_random(s, rng, ai_rng)

			var card := Sim.card_for_round(s)
			if not card.is_empty():
				var opt := _pick_card_option(name, card, ai_rng)
				s = Sim.step(s, {"type": "chooseCard", "cardId": card, "option": opt}, rng)["state"]

			var settled := Sim.step(s, {"type": "settle"}, rng)
			s = settled["state"]
			var rep: Dictionary = settled["report"]
			if bottom_round == 0 and (float(s["fund"]) <= 0.5 or not rep["arrears"].is_empty()):
				bottom_round = r

			if r == 3:
				var ichoice := _pick_interlude(name, s, ai_rng)
				s = Sim.step(s, {"type": "interlude", "choice": ichoice}, rng)["state"]

		class_counts[int(s["waterClass"])] += 1
		ending_counts[Sim.ending_of(s)] += 1
		sum_c += float(s["c"])
		sum_h += Sim.avg_horizon(s)
		sum_fund += float(s["fund"])
		if bottom_round > 0:
			bottom_count += 1
			sum_bottom_round += float(bottom_round)

	return {
		"classCounts": class_counts,
		"endingCounts": ending_counts,
		"avgC": sum_c / float(count),
		"avgH": sum_h / float(count),
		"avgFund": sum_fund / float(count),
		"bottomRate": float(bottom_count) / float(count),
		"avgBottomRound": (sum_bottom_round / float(bottom_count)) if bottom_count > 0 else 0.0,
	}


func _turn_slow(s: Dictionary, rng: Rng) -> Dictionary:
	# Sign at most 1 easy household per round at lowest acceptable tier
	for id: String in ["h04", "h01", "h07", "h06", "h05", "h08", "h03", "h02"]:
		var h: Dictionary = s["households"][id]
		if h["signed"] != null or bool(h["evicted"]):
			continue
		var m := Negotiate.floor_multiplier(s, h)
		for tier: float in Config.TIERS:
			if tier + Config.EPSILON >= m:
				s = Sim.step(s, {"type": "knock", "id": id}, rng)["state"]
				s = Sim.step(s, {"type": "offer", "id": id, "tier": tier, "helpNeed": false, "guard": false}, rng)["state"]
				return s
	return s


func _turn_money_only(s: Dictionary, rng: Rng) -> Dictionary:
	# Aggressively sign 2-3 households per round with 120% money, never helping needs
	var signed_this_round: int = 0
	for id: String in ["h03", "h01", "h07", "h06", "h04", "h05", "h08", "h02"]:
		if int(s["walkLeft"]) <= 0 or signed_this_round >= 3:
			break
		var h: Dictionary = s["households"][id]
		if h["signed"] != null or bool(h["evicted"]):
			continue
		var m := Negotiate.floor_multiplier(s, h)
		if 1.2 + Config.EPSILON >= m:
			s = Sim.step(s, {"type": "knock", "id": id}, rng)["state"]
			var res := Sim.step(s, {"type": "offer", "id": id, "tier": 1.2, "helpNeed": false, "guard": false}, rng)
			s = res["state"]
			if res["offer"]["kind"] == "accept":
				signed_this_round += 1
	return s


func _turn_help_first(s: Dictionary, rng: Rng) -> Dictionary:
	# Prioritize high-area & needy households, listen/helpNeed/guard first, sign cleanly at exact tier
	var order: Array[String] = ["h03", "h02", "h01", "h07", "h06", "h05", "h08", "h04"]
	for id: String in order:
		if int(s["walkLeft"]) <= 0:
			break
		var h: Dictionary = s["households"][id]
		if h["signed"] != null or bool(h["evicted"]):
			continue
		var cfg := Config.household_config(id)
		var need_kind: String = String(cfg["need"]["kind"])
		s = Sim.step(s, {"type": "knock", "id": id}, rng)["state"]
		if int(s["households"][id]["knowledge"]) == 0:
			s = Sim.step(s, {"type": "visit", "id": id, "option": "ask"}, rng)["state"]
		if need_kind == "listen" and not bool(s["households"][id]["needResolved"]):
			s = Sim.step(s, {"type": "visit", "id": id, "option": "family"}, rng)["state"]
		var want_help: bool = (need_kind == "money" and not bool(s["households"][id]["needResolved"]) and float(s["fund"]) >= float(cfg["need"]["cost"]))
		var want_guard: bool = (int(s["guardSlots"]) > 0 and not bool(s["households"][id]["guard"]) and (need_kind == "job" or id == "h02"))
		var projected_h: float = float(s["households"][id]["horizon"]) + (1.0 if want_help else 0.0) + (1.0 if (want_guard and need_kind == "job") else 0.0)
		var est_m := clampf(1.3 - 0.1 * projected_h, 0.8, 1.3) * float(s["priceMod"])
		var tier: float = 1.2
		for t: float in Config.TIERS:
			if t + Config.EPSILON >= est_m:
				tier = t
				break
		s = Sim.step(s, {"type": "offer", "id": id, "tier": tier, "helpNeed": want_help, "guard": want_guard}, rng)["state"]
	return s


func _turn_random(s: Dictionary, rng: Rng, ai_rng: Rng) -> Dictionary:
	var visits: int = ai_rng.next_int(Config.WALK_POINTS + 1)
	for _v in visits:
		if int(s["walkLeft"]) <= 0:
			break
		var id: String = Config.HOUSEHOLD_IDS[ai_rng.next_int(Config.HOUSEHOLD_IDS.size())]
		var h: Dictionary = s["households"][id]
		if bool(h["evicted"]):
			continue
		s = Sim.step(s, {"type": "knock", "id": id}, rng)["state"]
		if ai_rng.next_float() < 0.7:
			s = Sim.step(s, {"type": "visit", "id": id, "option": "ask"}, rng)["state"]
		if ai_rng.next_float() < 0.5:
			s = Sim.step(s, {"type": "visit", "id": id, "option": "family"}, rng)["state"]
		if s["households"][id]["signed"] == null and ai_rng.next_float() < 0.8:
			var tier: float = Config.TIERS[ai_rng.next_int(Config.TIERS.size())]
			var help: bool = ai_rng.next_float() < 0.45
			var guard: bool = ai_rng.next_float() < 0.45
			var res := Sim.step(s, {"type": "offer", "id": id, "tier": tier, "helpNeed": help, "guard": guard}, rng)
			s = res["state"]
			if res["offer"]["kind"] == "counter" and ai_rng.next_float() < 0.65:
				s = Sim.step(s, {"type": "acceptCounter", "id": id, "tier": float(res["offer"]["tier"])}, rng)["state"]
	return s


func _pick_card_option(strategy: String, card: String, ai_rng: Rng) -> String:
	var opts := ["a", "b", "c"]
	if strategy == "random":
		return opts[ai_rng.next_int(3)]
	match strategy:
		"slow_1":
			match card:
				"E01": return "c"
				"E02": return "b"
				"E04": return "c"
				"E05": return "b"
				"E06": return "a"
		"money_only_2_3":
			match card:
				"E01": return "b"
				"E02": return "b"
				"E04": return "b"
				"E05": return "b"
				"E06": return "a"
		"help_need_first":
			match card:
				"E01": return "c"
				"E02": return "b"
				"E04": return "a"
				"E05": return "a"
				"E06": return "c"
	return "b"


func _pick_interlude(strategy: String, s: Dictionary, ai_rng: Rng) -> String:
	var signed := s["households"]["h02"]["signed"] != null
	if strategy == "random":
		if signed:
			return "go" if ai_rng.next_float() < 0.5 else "stay"
		return "go" if ai_rng.next_float() < 0.5 else "knock"
	if strategy == "help_need_first":
		return "stay" if signed else "knock"
	return "go"


func _compare_admissions() -> Dictionary:
	var totals := {}
	for limit: int in Config.GUEST_LIMITS:
		totals[limit] = {"c": 0.0, "fund": 0.0, "people": 0.0, "returns": 0.0, "crowded": 0.0}
	for seed_index in PAIRED_SEEDS:
		var opening := Market.opening(77 + 37 * seed_index)
		for limit: int in Config.GUEST_LIMITS:
			var state: Dictionary = Sim.step(opening, {"type": "guestLimit", "limit": limit})["state"]
			for leg: Array in [["people", "beam", "market"], ["future", "route", "dark"], ["decade", "canal", "irrigate"]]:
				state = Sim.step(state, {"type": "investigate", "chapter": leg[0], "note": leg[1]})["state"]
				state = Sim.step(state, {"type": "adoptMotion", "chapter": leg[0], "motion": leg[2]})["state"]
				for i in Config.FOLLOWUP_SEASONS:
					state = Sim.step(state, {"type": "followUp", "chapter": leg[0], "season": i})["state"]
					var report: Dictionary = state["reports"].back()
					totals[limit]["returns"] += float(report["localMoney"])
					totals[limit]["crowded"] += int(report["overflow"] > 0)
			totals[limit]["c"] += float(state["c"])
			totals[limit]["fund"] += float(state["fund"])
			totals[limit]["people"] += Config.BASE_RESIDENTS + int(state["newResidents"])
	for limit: int in Config.GUEST_LIMITS:
		for metric: String in totals[limit]:
			totals[limit][metric] /= float(PAIRED_SEEDS)
	return totals

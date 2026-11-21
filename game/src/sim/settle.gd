class_name SimSettle
extends RefCounted
## Exact 7-step round settlement order per docs/spec.md.

const Config = preload("res://src/sim/config.gd")
const Selectors = preload("res://src/sim/selectors.gd")
const Rng = preload("res://src/sim/rng.gd")
const Progress = preload("res://src/sim/progress.gd")


static func settle_round(state: Dictionary, rng: Rng, market_booking: Dictionary = {}) -> Dictionary:
	var households: Dictionary = state["households"]
	var fertilized: Array[String] = []
	var defected: Array[String] = []
	var detected: Array[String] = []
	var has_monitor: bool = Selectors.has_monitoring(state)
	var booking := Selectors.season_booking(state) if market_booking.is_empty() else market_booking
	var residents_before := int(state["newResidents"])

	# Step 1: Compliance / Defection check
	for id: String in Config.HOUSEHOLD_IDS:
		var h: Dictionary = households[id]
		if bool(h["evicted"]):
			h["forcedNextRound"] = null
			continue
		if h["signed"] == null:
			fertilized.append(id)
			h["forcedNextRound"] = null
			continue
		var mode: String = String(h["signed"]["mode"])
		if mode == "buyout":
			h["forcedNextRound"] = null
			continue

		var did_defect: bool = false
		var forced: Variant = h.get("forcedNextRound")
		if forced != null and String(forced) == "defect":
			did_defect = true
		elif forced != null and String(forced) == "comply":
			did_defect = false
		else:
			var horizon: float = float(h["horizon"])
			var mode_mult: float = Config.LEASE_DEFECT_MULT if mode == "lease" else 1.0
			var prob: float = maxf(0.0, (Config.RECOVER_YEARS - horizon) / Config.RECOVER_YEARS) * Config.DEFECT_BASE * float(state["defectMult"]) * mode_mult
			if rng.next_float() < prob:
				did_defect = true
		h["forcedNextRound"] = null

		if did_defect:
			fertilized.append(id)
			defected.append(id)
			h["defectCount"] = int(h["defectCount"]) + 1
			if has_monitor:
				detected.append(id)
				h["detectedCount"] = int(h["detectedCount"]) + 1
				state["lastDetected"] = id

	# Step 2: Load calculation
	var fert_area: float = 0.0
	for id: String in fertilized:
		fert_area += float(Config.household_config(id)["area"])
	var policy_load := float(state["policyLoad"]) + float(state["unfundedLoad"])
	var load := clampf(Config.LOAD_PER_AREA * fert_area * float(state["loadMultNext"]) + policy_load + float(booking["load"]), 0.0, Config.MAX_LOAD)
	state["loadMultNext"] = 1.0

	# Step 3: Delay queue (length = DELAY_ROUNDS)
	var queue: Array = state["creekQueue"]
	var arrival: float = float(queue.pop_front()) if not queue.is_empty() else load
	queue.append(load)

	# Step 4: Reservoir update & water class
	var c_before: float = float(state["c"])
	var class_before: int = int(state["waterClass"])
	var c_after: float = Config.RESERVOIR_DECAY * c_before + (1.0 - Config.RESERVOIR_DECAY) * arrival
	var class_after: int = Selectors.water_class_of(c_after)
	state["c"] = c_after
	state["waterClass"] = class_after
	state["bestClass"] = mini(int(state["bestClass"]), class_after)

	# Step 5: Goodwill Water Fund (fixed -> guard wages -> compensation in household order)
	var fixed := float(state["fixedPerRound"])
	var inflow := maxf(0.0, fixed) + float(state["policyIncome"]) + float(booking["localMoney"])
	state["fund"] = float(state["fund"]) + inflow
	var outflow: float = 0.0
	var fixed_cost := maxf(0.0, -fixed)
	var fixed_paid := minf(float(state["fund"]), fixed_cost)
	state["fund"] = float(state["fund"]) - fixed_paid
	outflow += fixed_paid
	var upkeep := float(state["policyUpkeep"])
	var upkeep_paid := minf(float(state["fund"]), upkeep)
	state["fund"] -= upkeep_paid
	outflow += upkeep_paid
	state["unfundedLoad"] = float(state["maintainedLoadCut"]) * (1.0 - upkeep_paid / upkeep) if upkeep > 0.0 else 0.0

	var unpaid_wages: Array[String] = []
	for id: String in Config.HOUSEHOLD_IDS:
		var h: Dictionary = households[id]
		if bool(h["guard"]):
			var wage_paid: float = minf(float(state["fund"]), Config.GUARD_WAGE)
			state["fund"] = maxf(0.0, float(state["fund"]) - wage_paid)
			outflow += wage_paid
			if wage_paid + Config.EPSILON < Config.GUARD_WAGE:
				unpaid_wages.append(id)

	var skip_ids: Array = state.get("skipPaymentIds", [])
	var paid_on_time: Array[String] = []
	var arrears: Array[String] = []
	for id: String in Config.HOUSEHOLD_IDS:
		var h: Dictionary = households[id]
		if h["signed"] == null or bool(h["evicted"]):
			continue
		if String(h["signed"]["mode"]) == "buyout":
			continue
		if id in skip_ids:
			continue
		var comp: float = Selectors.household_compensation(h)
		if float(state["fund"]) + Config.EPSILON >= comp:
			state["fund"] = maxf(0.0, float(state["fund"]) - comp)
			outflow += comp
			paid_on_time.append(id)
		else:
			arrears.append(id)
			h["arrearsCount"] = int(h["arrearsCount"]) + 1
	state["skipPaymentIds"] = []

	# Step 6: Horizon updates (clamped 0.5..5.0)
	var horizon_delta: Dictionary = {}
	for id: String in Config.HOUSEHOLD_IDS:
		var h: Dictionary = households[id]
		var prev_h: float = float(h["horizon"])
		var delta: float = 0.0
		if bool(h["guard"]) and id not in unpaid_wages:
			delta += float(Config.HORIZON["guardPerRound"])
		if id in paid_on_time:
			delta += float(Config.HORIZON["paidPerRound"])
		var neighbors: Array = Config.NEIGHBORS[id]
		var signed_neighbors: int = 0
		for n_id: String in neighbors:
			if households[n_id]["signed"] != null:
				signed_neighbors += 1
		if signed_neighbors * 2 > neighbors.size():
			delta += float(Config.HORIZON["neighborsHalfSigned"])
		if id in arrears or id in unpaid_wages:
			delta += float(Config.HORIZON["arrears"])
		var next_h: float = Config.clamp_horizon(prev_h + delta)
		h["horizon"] = next_h
		horizon_delta[id] = next_h - prev_h

	# Step 7: Trigger checks (dataPublic class up & one-time donation)
	var flags: Dictionary = state["flags"]
	var was_public: bool = bool(flags.get("dataPublic", false))
	if was_public and class_after < class_before:
		var pub_bonus: float = float(Config.HORIZON["dataPublicClassUp"])
		for id: String in Config.HOUSEHOLD_IDS:
			var h: Dictionary = households[id]
			var prev_h: float = float(h["horizon"])
			var next_h: float = Config.clamp_horizon(prev_h + pub_bonus)
			h["horizon"] = next_h
			horizon_delta[id] = float(horizon_delta.get(id, 0.0)) + (next_h - prev_h)

	if bool(flags.get("dataPublicDelayed", false)) and not bool(flags.get("dataPublic", false)) and class_after <= 3:
		flags["dataPublic"] = true

	var donation: bool = false
	if bool(flags.get("dataPublic", false)) and not bool(flags.get("donationDone", false)) and class_after <= 3:
		flags["donationDone"] = true
		state["fund"] = float(state["fund"]) + Config.DONATION_ONCE
		inflow += Config.DONATION_ONCE
		donation = true

	# A clean, uncrowded season with paid contracts can turn a visit into a move.
	if class_after >= 4 or int(booking["overflow"]) > 0 or not arrears.is_empty() or not unpaid_wages.is_empty():
		state["newResidents"] = maxi(0, residents_before - 1)
	elif class_after <= 2 and int(booking["guests"]) > 0 and Selectors.signed_count(state) > defected.size():
		state["newResidents"] = mini(Config.MAX_NEW_RESIDENTS, residents_before + 1)

	var report: Dictionary = {
		"round": state["reports"].size() + 1,
		"fertilized": fertilized,
		"defected": defected,
		"detected": detected,
		"load": load,
		"arrival": arrival,
		"cBefore": c_before,
		"cAfter": c_after,
		"classBefore": class_before,
		"classAfter": class_after,
		"inflow": inflow,
		"outflow": outflow,
		"upkeepShortfall": upkeep - upkeep_paid,
		"guests": booking["guests"], "capacity": booking["capacity"], "overflow": booking["overflow"],
		"visitorLoad": booking["load"], "localMoney": booking["localMoney"], "fundAfter": state["fund"],
		"residents": Config.BASE_RESIDENTS + int(state["newResidents"]),
		"moved": int(state["newResidents"]) - residents_before,
		"arrears": arrears,
		"unpaidWages": unpaid_wages,
		"horizonDelta": horizon_delta,
		"donation": donation,
	}
	if booking.has("market"):
		report["market"] = booking["market"]
	state["reports"].append(report)

	# Advance round counter or mark Act 1 finished
	var current_round: int = int(state["round"])
	if current_round < Config.ROUNDS:
		state["round"] = current_round + 1
		state["walkLeft"] = Progress.walk_capacity(state)
		state["seasonWalkCapacity"] = state["walkLeft"]
	else:
		state["finished"] = true

	return report

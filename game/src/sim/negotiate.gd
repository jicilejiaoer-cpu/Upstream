class_name SimNegotiate
extends RefCounted
## Offer evaluation, counter-offers, and attachment handling per docs/spec.md.

const Config = preload("res://src/sim/config.gd")
const Selectors = preload("res://src/sim/selectors.gd")


static func floor_multiplier(state: Dictionary, h_state: Dictionary) -> float:
	var h: float = float(h_state["horizon"])
	var base_m: float = clampf(
		float(Config.FLOOR["base"]) - float(Config.FLOOR["slope"]) * h,
		float(Config.FLOOR["min"]),
		float(Config.FLOOR["max"])
	)
	var mode_mod: float = Config.LEASE_PRICE_MOD if String(state["contractMode"]) == "lease" else 1.0
	return base_m * float(state["priceMod"]) * mode_mod


static func can_help_need(state: Dictionary, id: String) -> Dictionary:
	var h: Dictionary = state["households"][id]
	var cfg: Dictionary = Config.household_config(id)
	var need: Dictionary = cfg["need"]
	if bool(h["needResolved"]):
		return {"ok": false, "reason": "已解决"}
	if int(h["knowledge"]) < 1:
		return {"ok": false, "reason": "尚未了解急需"}
	var kind: String = String(need["kind"])
	if kind == "listen":
		return {"ok": false, "reason": "需通过“聊聊家里”倾听解决"}
	if kind == "job":
		return {"ok": false, "reason": "需通过“护水员岗位”解决"}
	var cost: float = float(need.get("cost", 0.0))
	if float(state["fund"]) + Config.EPSILON < cost:
		return {"ok": false, "reason": "善水池余额不足"}
	return {"ok": true, "cost": cost, "reason": ""}


static func can_assign_guard(state: Dictionary, id: String) -> Dictionary:
	var h: Dictionary = state["households"][id]
	if bool(h["evicted"]):
		return {"ok": false, "reason": "地块已收回"}
	if bool(h["guard"]):
		return {"ok": false, "reason": "已是护水员"}
	if int(state["guardSlots"]) <= 0:
		return {"ok": false, "reason": "暂无护水员空位"}
	return {"ok": true, "reason": ""}


static func can_afford_tier(state: Dictionary, id: String, tier: float, extra_cost: float = 0.0) -> bool:
	if String(state["contractMode"]) != "buyout":
		return true
	var upfront: float = Selectors.offer_cost_preview(state, id, tier)
	return float(state["fund"]) - extra_cost + Config.EPSILON >= upfront


static func apply_offer(state: Dictionary, id: String, tier: float, help_need: bool, assign_guard: bool) -> Dictionary:
	var h: Dictionary = state["households"][id]
	var cfg: Dictionary = Config.household_config(id)
	var need: Dictionary = cfg["need"]

	# Attachments apply immediately regardless of signing outcome (spec: 不管签不签都算数).
	if bool(h["evicted"]):
		return {"kind": "refuse"}
	var previous_need: bool = h["needResolved"]
	var was_guard: bool = h["guard"]
	if help_need and not bool(h["needResolved"]) and int(h["knowledge"]) >= 1 and String(need["kind"]) == "money":
		var cost: float = float(need.get("cost", 0.0))
		if float(state["fund"]) + Config.EPSILON >= cost:
			state["fund"] = maxf(0.0, float(state["fund"]) - cost)
			h["needResolved"] = true
			h["horizon"] = Config.clamp_horizon(float(h["horizon"]) + float(Config.HORIZON["helpNeed"]))

	if assign_guard and not bool(h["guard"]) and not bool(h["evicted"]) and int(state["guardSlots"]) > 0:
		h["guard"] = true
		state["guardSlots"] = int(state["guardSlots"]) - 1
		if String(need["kind"]) == "job" and not bool(h["needResolved"]):
			h["needResolved"] = true
			h["horizon"] = Config.clamp_horizon(float(h["horizon"]) + float(Config.HORIZON["helpNeed"]))

	if h["signed"] != null:
		var changed: bool = previous_need != h["needResolved"] or was_guard != h["guard"]
		return {"kind": "supported" if changed else "refuse"}

	var m: float = floor_multiplier(state, h)
	if tier + Config.EPSILON >= m:
		if not can_afford_tier(state, id, tier):
			return {"kind": "refuse"}
		_sign_household(state, id, tier)
		return {"kind": "accept"}

	for candidate: float in Config.TIERS:
		if candidate > tier + Config.EPSILON and candidate + Config.EPSILON >= m:
			if can_afford_tier(state, id, candidate):
				return {"kind": "counter", "tier": candidate}
			return {"kind": "refuse"}

	return {"kind": "refuse"}


static func apply_accept_counter(state: Dictionary, id: String, tier: float) -> Dictionary:
	var h: Dictionary = state["households"][id]
	if bool(h["evicted"]) or h["signed"] != null:
		return {"kind": "refuse"}
	var m: float = floor_multiplier(state, h)
	if tier + Config.EPSILON < m or not can_afford_tier(state, id, tier):
		return {"kind": "refuse"}
	_sign_household(state, id, tier)
	return {"kind": "accept"}


static func sign_forced_knock(state: Dictionary, id: String) -> void:
	var h: Dictionary = state["households"][id]
	if bool(h["evicted"]) or h["signed"] != null:
		return
	var mode: String = String(state["contractMode"])
	var tier: float = 1.0
	h["signed"] = {
		"tier": tier,
		"mode": mode,
		"round": int(state["round"]),
	}
	if mode == "buyout":
		var upfront: float = Selectors.offer_cost_preview(state, id, tier)
		if float(state["fund"]) + Config.EPSILON >= upfront:
			state["fund"] = maxf(0.0, float(state["fund"]) - upfront)
		else:
			state["fund"] = 0.0
			h["arrearsCount"] = int(h["arrearsCount"]) + 1
			h["horizon"] = Config.clamp_horizon(float(h["horizon"]) + float(Config.HORIZON["arrears"]))
		h["horizon"] = Config.clamp_horizon(float(h["horizon"]) + float(Config.HORIZON["buyoutSign"]))


static func _sign_household(state: Dictionary, id: String, tier: float) -> void:
	var h: Dictionary = state["households"][id]
	var mode: String = String(state["contractMode"])
	h["signed"] = {
		"tier": tier,
		"mode": mode,
		"round": int(state["round"]),
	}
	if mode == "buyout":
		var upfront: float = Selectors.offer_cost_preview(state, id, tier)
		state["fund"] = maxf(0.0, float(state["fund"]) - upfront)
		h["horizon"] = Config.clamp_horizon(float(h["horizon"]) + float(Config.HORIZON["buyoutSign"]))

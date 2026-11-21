class_name SimEndings
extends RefCounted
## Ending resolution and 10-year ledger line selector per docs/spec.md.

const Config = preload("res://src/sim/config.gd")
const Selectors = preload("res://src/sim/selectors.gd")

const LEDGER_ORDER: Array[String] = [
	"h01", "h02", "h03", "h04", "h05", "h06", "h07", "h08",
	"reservoir", "fund", "you",
]

const VALID_WHEN_KEYS: Array[String] = [
	"signed", "tier", "mode", "helped", "guard", "evicted",
	"defectCountMin", "defectCountMax", "detected", "arrears",
	"horizonMin", "horizonMax", "interlude",
	"waterClassMax", "waterClassMin", "ending",
	"fundMin", "fundMax", "signedCountMin", "signedCountMax",
]


static func ending_of(state: Dictionary) -> String:
	var w_class: int = int(state["waterClass"])
	if w_class >= 4:
		return "crisis"
	if w_class <= 2:
		if Selectors.avg_horizon(state) >= float(Config.ENDINGS["goodHorizon"]):
			return "green"
		return "island"
	return "onTheWay"


static func campaign_ending(state: Dictionary) -> String:
	var water := int(state["waterClass"])
	var reports: Array = state["reports"]
	var crowded := 0
	for i in range(maxi(0, reports.size() - Config.FOLLOWUP_SEASONS), reports.size()):
		if int(reports[i].get("overflow", 0)) > 0:
			crowded += 1
	if water >= 3 and crowded >= 2:
		return "crowded"
	if water >= 4:
		return "crisis"
	if water <= 2 and int(state["newResidents"]) < Config.SETTLED_NEWCOMERS:
		return "quiet"
	var booking := Selectors.season_booking(state)
	if not reports.is_empty() and reports.back().has("market"):
		var last: Dictionary = reports.back()
		var guests := int(last["guests"])
		var fraction := float(mini(guests, int(booking["demand"]))) / maxi(1, guests)
		booking = Selectors.booking_for(state, guests, float(last["market"].get("stallBonus", 0)) * fraction)
	var recurring := float(state["policyIncome"]) + float(booking["localMoney"])
	if water <= 2 and recurring + Config.EPSILON >= Selectors.estimated_round_outflow(state):
		return "home"
	return "working"


static func ledger_lines(state: Dictionary, ledger_entries: Array) -> Array[Dictionary]:
	var ending: String = ending_of(state)
	var rows: Array[Dictionary] = []
	for who: String in LEDGER_ORDER:
		var candidates: Array[Dictionary] = []
		for entry: Dictionary in ledger_entries:
			if String(entry.get("who", "")) == who:
				candidates.append(entry)
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.get("priority", 0)) > int(b.get("priority", 0))
		)
		var picked_text: String = ""
		var picked_id: String = ""
		for entry: Dictionary in candidates:
			if _matches(entry.get("when", {}), who, state, ending):
				picked_text = String(entry["text"])
				picked_id = String(entry.get("id", ""))
				break
		rows.append({
			"who": who,
			"id": picked_id,
			"text": picked_text,
		})
	return rows


static func _matches(when: Dictionary, who: String, state: Dictionary, ending: String) -> bool:
	if when.is_empty():
		return true
	var households: Dictionary = state["households"]
	var h: Dictionary = households.get(who, {})
	var w_class: int = int(state["waterClass"])
	var s_count: int = Selectors.signed_count(state)
	for key: String in when:
		var expected: Variant = when[key]
		match key:
			"signed":
				var is_signed: bool = (not h.is_empty()) and h["signed"] != null
				if is_signed != bool(expected):
					return false
			"tier":
				if h.is_empty() or h["signed"] == null:
					return false
				if not is_equal_approx(float(h["signed"]["tier"]), float(expected)):
					return false
			"mode":
				if h.is_empty() or h["signed"] == null:
					return false
				if String(h["signed"]["mode"]) != String(expected):
					return false
			"helped":
				if h.is_empty() or bool(h["needResolved"]) != bool(expected):
					return false
			"guard":
				if h.is_empty() or bool(h["guard"]) != bool(expected):
					return false
			"evicted":
				if h.is_empty() or bool(h["evicted"]) != bool(expected):
					return false
			"defectCountMin":
				if h.is_empty() or int(h["defectCount"]) < int(expected):
					return false
			"defectCountMax":
				if h.is_empty() or int(h["defectCount"]) > int(expected):
					return false
			"detected":
				var was_detected: bool = (not h.is_empty()) and int(h["detectedCount"]) > 0
				if was_detected != bool(expected):
					return false
			"arrears":
				var had_arrears: bool = (not h.is_empty()) and int(h["arrearsCount"]) > 0
				if had_arrears != bool(expected):
					return false
			"horizonMin":
				var h_val: float = float(h["horizon"]) if not h.is_empty() else Selectors.avg_horizon(state)
				if h_val + Config.EPSILON < float(expected):
					return false
			"horizonMax":
				var h_val2: float = float(h["horizon"]) if not h.is_empty() else Selectors.avg_horizon(state)
				if h_val2 - Config.EPSILON > float(expected):
					return false
			"interlude":
				if String(state.get("interludeChoice", "none")) != String(expected):
					return false
			"waterClassMax":
				if w_class > int(expected):
					return false
			"waterClassMin":
				if w_class < int(expected):
					return false
			"ending":
				if ending != String(expected):
					return false
			"fundMin":
				if float(state["fund"]) + Config.EPSILON < float(expected):
					return false
			"fundMax":
				if float(state["fund"]) - Config.EPSILON > float(expected):
					return false
			"signedCountMin":
				if s_count < int(expected):
					return false
			"signedCountMax":
				if s_count > int(expected):
					return false
			_:
				return false
	return true

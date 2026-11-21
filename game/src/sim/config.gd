class_name SimConfig
extends RefCounted
## Single source of truth for all simulation numbers per docs/spec.md.

const ROUNDS: int = 6
const WALK_POINTS: int = 3
const EXPERIENCE := {"household": 1, "need": 2, "field": 1, "motion": 2, "market": 1}
const RANK_THRESHOLDS := [0, 3, 8, 14]
const EXTRA_WALK := 1
const MATCHING_GRANT := 1.0
const VOTES_NEEDED := 2
const FOLLOWUP_SEASONS := 3
const MAX_LOAD := 100.0
const BASE_RESIDENTS := 24
const MAX_NEW_RESIDENTS := 12
const GUEST_LIMITS := [4, 12, 24]
const DEMAND_BY_CLASS := [24, 16, 8, 0, 0]
const BASE_CAPACITY := 8
const GUARD_CAPACITY := 2
const WETLAND_CAPACITY := 4
const GUEST_RETURN := 0.12
const RESIDENT_RETURN := 0.15
const GUEST_LOAD := 0.25
const OVERFLOW_LOAD := 3.0
const FULL_HOUSE := 12.0
const MARKET_BENCHES := 6
const MARKET_STREET_RETURN := 0.06
const MARKET_STREET_LOAD := 0.65
const MARKET_BENCH_LOAD := -0.20
const MARKET_PREFERENCE_RETURN := 0.06
const MARKET_TARGET_SHARE := 0.85
const MARKET_PARTIES := [
	{"kind": "family", "size": 4, "wish": "street"},
	{"kind": "sketch", "size": 3, "wish": "bamboo"},
	{"kind": "hikers", "size": 5, "wish": "street"},
	{"kind": "weavers", "size": 2, "wish": "bamboo"},
	{"kind": "friends", "size": 4, "wish": "bamboo"},
	{"kind": "riders", "size": 6, "wish": "street"},
]
const SETTLED_NEWCOMERS := 3
const CHAPTERS := ["water", "people", "future", "decade"]

# Each motion adds a lasting change per sampled half-year. Load enters the creek queue.
# Support rules are in seat order, matching the three speakers in chapters.json.
const MOTIONS := {
	"water": {
		"rota": {"votes": ["yes", "no", "yes"], "load": -5.0, "horizon": {"h01": 0.5, "h03": -0.25}},
		"baskets": {"votes": ["no", "yes", "water"], "income": 2.5, "load": 4.0, "horizon": {"h03": 0.5}},
		"ditch": {"votes": ["yes", "reserve", "yes"], "cost": 2.0, "upkeep": 0.5, "load": -12.0, "horizon": {"h02": 0.5, "h07": 0.5}},
	},
	"people": {
		"bookings": {"votes": ["yes", "yes", "no"], "guestShare": 1.0, "guestLoad": -3.0, "horizon": {"h04": -0.25, "h06": 0.5}},
		"market": {"votes": ["no", "field:beam", "yes"], "guestShare": 3.0, "guestLoad": 6.0, "horizon": {"h05": 0.5, "h08": 0.5}},
		"wetland": {"votes": ["field:drain", "yes", "no"], "cost": 3.0, "guestShare": 2.0, "upkeep": 0.5, "load": -8.0, "capacity": WETLAND_CAPACITY, "horizon": {"h04": 0.5}},
	},
	"future": {
		"dark": {"votes": ["yes", "no", "yes"], "guestLoad": -3.0, "horizon": {"h08": -0.25, "h07": 0.5}},
		"shuttle": {"votes": ["no", "yes", "field:route"], "cost": 2.0, "upkeep": 0.5, "horizon": {"h02": 1.0, "h05": 1.0}},
		"nightwalk": {"votes": ["field:light", "yes", "horizon"], "guestShare": 2.5, "guestLoad": 4.0, "horizon": {"h08": 0.5, "h07": -0.25}},
	},
	"decade": {
		"intake": {"votes": ["yes", "no", "yes"], "load": -4.0, "horizon": {"h01": 0.5, "h03": -0.5}},
		"irrigate": {"votes": ["no", "yes", "field:canal"], "income": 2.0, "load": 6.0, "horizon": {"h03": 1.0, "h07": 0.5}},
		"pact": {"votes": ["field:gauge", "horizon", "yes"], "cost": 3.0, "income": 1.5, "upkeep": 1.0, "load": -10.0, "horizon": {"h02": 0.5, "h07": 0.5}},
	},
}
const FIELD_NOTES := {"water": [], "people": ["drain", "beam"], "future": ["light", "route"], "decade": ["gauge", "canal"]}
const WATER_VOTE_CLASS := 3
const YIELD_PER_AREA: float = 0.5
const TIERS: Array[float] = [0.8, 1.0, 1.2]

const FLOOR: Dictionary = {
	"base": 1.3,
	"slope": 0.1,
	"min": 0.8,
	"max": 1.3,
}

const RECOVER_YEARS: float = 3.0
const DEFECT_BASE: float = 0.5
const SHOCK_MULTIPLIER: float = 2.0
const LOAD_PER_AREA: float = 4.0
const DELAY_ROUNDS: int = 2
const RESERVOIR_DECAY: float = 0.6
const C0: float = 60.0
const CLASS_THRESHOLDS: Array[float] = [20.0, 35.0, 50.0, 70.0]
const FUND0: float = 33.0
const GUARD_WAGE: float = 0.5
const BUYOUT_ROUNDS: int = 4
const LEASE_PRICE_MOD: float = 0.8
const LEASE_DEFECT_MULT: float = 1.5
const DONATION_ONCE: float = 10.0

const HORIZON: Dictionary = {
	"min": 0.5,
	"max": 5.0,
	"helpNeed": 1.0,
	"guardPerRound": 0.5,
	"paidPerRound": 0.25,
	"neighborsHalfSigned": 0.5,
	"arrears": -1.0,
	"dataPublicClassUp": 0.5,
	"buyoutSign": -0.5,
	"interludeStay": 0.5,
	"interludeKnock": 0.5,
}

const ENDINGS: Dictionary = {
	"goodHorizon": 2.5,
}

const HOUSEHOLD_IDS: Array[String] = ["h01", "h02", "h03", "h04", "h05", "h06", "h07", "h08"]

const HOUSEHOLDS: Array[Dictionary] = [
	{"id": "h01", "name": "康伯", "area": 2.0, "horizon": 2.0, "need": {"kind": "listen"}},
	{"id": "h02", "name": "小林", "area": 2.0, "horizon": 0.5, "need": {"kind": "money", "cost": 0.3}},
	{"id": "h03", "name": "陈家", "area": 4.0, "horizon": 1.0, "need": {"kind": "money", "cost": 2.0}},
	{"id": "h04", "name": "阿芬", "area": 1.0, "horizon": 3.0, "need": {"kind": "money", "cost": 3.0}},
	{"id": "h05", "name": "丽萍", "area": 1.0, "horizon": 1.0, "need": {"kind": "job"}},
	{"id": "h06", "name": "老蒋", "area": 1.5, "horizon": 1.5, "need": {"kind": "listen"}},
	{"id": "h07", "name": "周嫂", "area": 2.0, "horizon": 2.0, "need": {"kind": "money", "cost": 1.0}},
	{"id": "h08", "name": "阿杰", "area": 1.5, "horizon": 1.0, "need": {"kind": "job"}},
]

const NEIGHBORS: Dictionary = {
	"h01": ["h02", "h07"],
	"h02": ["h01", "h03"],
	"h03": ["h02", "h04"],
	"h04": ["h03", "h05"],
	"h05": ["h04", "h06"],
	"h06": ["h05", "h08"],
	"h07": ["h01", "h08"],
	"h08": ["h06", "h07"],
}

const EPSILON: float = 0.00001


static func household_config(id: String) -> Dictionary:
	for entry: Dictionary in HOUSEHOLDS:
		if entry["id"] == id:
			return entry
	return {}


static func total_area() -> float:
	var sum: float = 0.0
	for entry: Dictionary in HOUSEHOLDS:
		sum += float(entry["area"])
	return sum


static func clamp_horizon(value: float) -> float:
	return clampf(value, float(HORIZON["min"]), float(HORIZON["max"]))

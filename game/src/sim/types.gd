class_name SimTypes
extends RefCounted
## Data contracts and state constructors matching docs/spec.md.

const Config = preload("res://src/sim/config.gd")

const VALID_EFFECT_OPS: Array[String] = [
	"fund",
	"fixedPerRound",
	"horizonAll",
	"horizonAllIfFlag",
	"horizonId",
	"horizonTarget",
	"horizonNeighborsOfTarget",
	"loadMultNext",
	"priceMod",
	"defectMult",
	"contractMode",
	"guardSlots",
	"flag",
	"skipTargetPayment",
	"evictTarget",
	"hireTargetIfSlot",
]

const VALID_FLAGS: Array[String] = [
	"monitoring",
	"dataPublic",
	"dataPublicDelayed",
	"donationDone",
]

const VALID_MODES: Array[String] = ["trust", "buyout", "lease"]


static func water_class_of(c: float) -> int:
	var thresholds: Array[float] = Config.CLASS_THRESHOLDS
	for i in thresholds.size():
		if c < thresholds[i]:
			return i + 1
	return 5


static func initial_state(seed_value: int) -> Dictionary:
	var households: Dictionary = {}
	for cfg: Dictionary in Config.HOUSEHOLDS:
		var id: String = cfg["id"]
		households[id] = {
			"id": id,
			"horizon": float(cfg["horizon"]),
			"knowledge": 0,
			"needResolved": false,
			"signed": null,
			"guard": false,
			"evicted": false,
			"defectCount": 0,
			"detectedCount": 0,
			"arrearsCount": 0,
			"forcedNextRound": null,
		}
	var queue: Array[float] = []
	var initial_load: float = Config.LOAD_PER_AREA * Config.total_area()
	for _i in Config.DELAY_ROUNDS:
		queue.append(initial_load)
	var start_class: int = water_class_of(Config.C0)
	return {
		"seed": seed_value & 0xFFFFFFFF,
		"rngState": seed_value & 0xFFFFFFFF,
		"round": 1,
		"walkLeft": Config.WALK_POINTS,
		"seasonWalkCapacity": Config.WALK_POINTS,
		"households": households,
		"creekQueue": queue,
		"c": Config.C0,
		"waterClass": start_class,
		"bestClass": start_class,
		"fund": Config.FUND0,
		"fixedPerRound": 0.0,
		"priceMod": 1.0,
		"defectMult": 1.0,
		"loadMultNext": 1.0,
		"contractMode": "trust",
		"guardSlots": 0,
		"flags": {
			"monitoring": false,
			"dataPublic": false,
			"dataPublicDelayed": false,
			"donationDone": false,
		},
		"lastDetected": null,
		"cardsDrawn": [],
		"reports": [],
		"fieldNotes": {},
		"minutes": [],
		"marketDay": {},
		"policyIncome": 0.0,
		"guestLimit": Config.GUEST_LIMITS[0],
		"newResidents": 0,
		"guestShare": 0.0,
		"guestLoad": 0.0,
		"extraCapacity": 0,
		"policyUpkeep": 0.0,
		"policyLoad": 0.0,
		"maintainedLoadCut": 0.0,
		"unfundedLoad": 0.0,
		"skipPaymentIds": [],
		"interludeChoice": "none",
		"interludeDone": false,
		"pendingKnock": false,
		"finished": false,
	}


static func clone_state(state: Dictionary) -> Dictionary:
	return state.duplicate(true)

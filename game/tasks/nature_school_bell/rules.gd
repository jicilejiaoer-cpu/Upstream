extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const COST := 4
const CELLS := ["gravel", "roots", "pond"]
const INITIAL_RECORD := {
	"hotel_reviewed": false,
	"school_planned": false,
	"sluice_open": false,
	"wetland_cells": 0,
	"wetland_built": false,
	"baseline_mounted": false,
	"today_mounted": false,
	"done": false,
}


static func available(state: Dictionary) -> Array:
	var record: Dictionary = state["tasks"]["nature_school_bell"]
	if record["done"]:
		return []
	if not record["school_planned"]:
		if record["hotel_reviewed"] and int(state["tokens"]) < COST:
			return []
		return ["plan_school"]
	if not record["wetland_built"]:
		return ["build_wetland"]
	if int(state["warmth"]) < 0:
		return []
	return ["ring_bell"]


static func apply(tx: Settlement, op: String) -> void:
	var record: Dictionary = tx.state["tasks"][tx.id]
	match op:
		"plan_school":
			match tx.args.get("choice"):
				"hotel_style":
					tx.mark("hotel_reviewed")
				"rammed_earth_campus":
					if int(tx.state["tokens"]) >= COST:
						tx.add_progress("tokens", -COST)
						tx.add_progress("nextRebate", 3)
						tx.mark("school_planned")
		"build_wetland":
			match tx.args.get("step"):
				"open_gate":
					tx.mark("sluice_open")
				"place":
					var cells: int = record["wetland_cells"]
					if record["sluice_open"] and cells >= 0 and cells < CELLS.size() and tx.args.get("unit") == CELLS[cells]:
						tx.note("wetland_cells", cells + 1)
				"flow":
					if record["sluice_open"] and record["wetland_cells"] == CELLS.size():
						tx.add_progress("clarity", 16)
						tx.mark("wetland_built")
		"ring_bell":
			match tx.args.get("step"):
				"mount":
					var sample: Variant = tx.args.get("sample")
					if sample in ["baseline", "today"]:
						tx.mark("%s_mounted" % sample)
				"ring":
					if record["baseline_mounted"] and record["today_mounted"]:
						tx.add_progress("warmth", 4)
						tx.mark("done")
						tx.cue("nature_school_opened")

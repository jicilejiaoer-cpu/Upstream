extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const VISTAS := ["vista_mist", "vista_creek", "vista_ridge", "vista_firefly"]
const INITIAL_RECORD := {
	"vista_mist": false, "vista_creek": false, "vista_ridge": false, "vista_firefly": false,
	"bio_mist": false, "bio_creek": false, "bio_ridge": false, "bio_firefly": false,
	"done": false,
}


static func available(state: Dictionary) -> Array:
	var record: Dictionary = state.tasks.spring_sanctuary
	var ops := []
	for vista: String in VISTAS:
		if not record[vista]:
			ops.append(vista)
		var study := vista.replace("vista_", "bio_")
		if not record[study]:
			ops.append(study)
	return ops


static func apply(tx: Settlement, op: String) -> void:
	tx.mark(op)
	if op in VISTAS:
		var record: Dictionary = tx.state.tasks[tx.id]
		if VISTAS.all(func(vista: String) -> bool: return bool(record[vista])):
			tx.mark("done")

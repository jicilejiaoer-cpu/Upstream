extends FieldRoamController
## The farmer, cup and monitoring sheet share one small pavilion.

const LABEL_LIFT := {"tea_farmer": 0.44, "tasting_cup": 0.26, "desk_reservoir": 0.21}


func update_world_pins() -> void:
	super.update_world_pins()
	if world_pins == null or not world_pins.visible or visit_hud == null:
		return
	var nearby := String(visit_hud.current.action_id) if visit_hud.current != null else ""
	for id: String in LABEL_LIFT:
		var pin := _pin_buttons.get(id) as Button
		if pin == null or not pin.visible:
			continue
		# Away from the objects, the journal's current destination guides the walk.
		# Once in reach, the same target receives the on-object label and E prompt.
		var selected := id == nearby if nearby in LABEL_LIFT else bool(_hotspots[id].primary)
		if not selected:
			pin.hide()
			continue
		# Lift only the caption. Tapping the cup or the farmer still uses the physical anchor.
		var anchor: Vector3 = _hotspots[id].anchor
		var above := camera.unproject_position(anchor + Vector3.UP * float(LABEL_LIFT[id]))
		var below_hud: float = %MeterStrip.get_global_rect().end.y + 8.0
		pin.position.y = minf(pin.position.y, maxf(below_hud, above.y - pin.size.y * 0.5))

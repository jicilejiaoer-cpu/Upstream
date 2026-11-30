extends Node3D

const OldSurface = preload("res://src/world/qingshan/old_walk_surface.gd")
const TASK := "old_walk"
const EARTH := preload("res://assets/textures/qingshan/footpath.webp")

@onready var rig = $CameraRig
@onready var visit: FieldInteractionHUD = %VisitHUD
@onready var dialogue: FieldDialogueOverlay = %DialogueOverlay
@onready var top_actions: FieldTopRightActions = %TopRightActions
var ui: Dictionary
var _yard_areas: Array[Dictionary]
var _arrived := false
var _walk_save_time := 0.0

func _ready() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(rig.sites_path))
	ui = catalog.ui
	_yard_areas = OldSurface.vegetation_clearings(rig.sites)
	_prepare_landscape()
	var yard_material := ShaderMaterial.new()
	yard_material.shader = preload("res://src/world/qingshan/old_yard.gdshader")
	yard_material.set_shader_parameter("soil", EARTH)
	yard_material.set_shader_parameter("verge", preload("res://assets/textures/qingshan/garden.webp"))
	for site: Dictionary in rig.sites:
		var model: Node3D = (load(site.model) as PackedScene).instantiate()
		model.name = site.id
		model.position = Vector3(site.origin[0], site.origin[1], site.origin[2])
		model.rotation.y = deg_to_rad(site.bearing)
		$Landmarks.add_child(model)
		if not site.yard.is_empty():
			_add_terrace(site, yard_material)
	var labels := {}
	for site: Dictionary in rig.sites:
		var stop: Array = site.walk
		var ground := Vector2(stop[0], stop[1])
		var landmark := Vector2(stop[2], stop[3])
		var approach := ground.lerp(landmark, 0.3)
		var target := FieldInteractionPoint.new()
		target.action_id = site.id
		target.position = Vector3(landmark.x, site.origin[1] + 2.6, landmark.y)
		var feet := Vector3(approach.x, rig.surface.floor_height(approach), approach.y)
		target.approach_offset = feet - target.position
		target.reach = maxf(4.0, ground.distance_to(approach) + 2.5)
		$Stops.add_child(target)
		labels[site.id] = ui.inspect % site.name
	visit.bind_scene(rig.fieldworker, $Stops, labels, ui.chapter, "")
	visit.interaction_requested.connect(_inspect_site)
	dialogue.choice_selected.connect(func(_id: String) -> void: _end_reading())
	dialogue.advance_requested.connect(_end_reading)
	var entry: Dictionary = TaskLink.entry(TASK)
	top_actions.set_map_back_text(ui.back if entry.back.is_empty() else entry.back)
	top_actions.escape_handler = _handle_escape
	# Keep the original scene's public %Back handle on the working HUD button.
	top_actions.map_button.unique_name_in_owner = false
	top_actions.map_button.owner = self
	top_actions.map_button.name = &"Back"
	top_actions.map_button.unique_name_in_owner = true
	top_actions.map_button.add_to_group("village_hub_return")
	top_actions.map_requested.connect(_return_to_hub)
	%Previous.text = ui.previous
	%Next.text = ui.next
	%Previous.pressed.connect(_change_site.bind(-1))
	%Next.pressed.connect(_change_site.bind(1))
	%Mode.pressed.connect(rig.toggle_walk)
	var arrival := 0
	for index in rig.sites.size():
		if rig.sites[index].id == entry.site:
			arrival = index
	rig.walking = not entry.resume.is_empty()
	rig.show_site(arrival)
	if rig.walking:
		rig.restore_walk_pose(entry.resume)
	_arrived = true
	rig.view_changed.connect(_show_notes)
	_show_notes(rig.site_index, rig.walking)


func _prepare_landscape() -> void:
	# The civic import batches by district and material. Keep the village lanes and
	# ponds, and replace the modern institutions at their original survey locations.
	for part: MeshInstance3D in $Civic.get_children():
		var label := String(part.name)
		part.visible = label.begins_with("Roads_") or label.begins_with("Pond_") or label.begins_with("Yard_") or label == "Reservoir_Longwu"
	$Landscape/Furnishings.hide()
	_clear_yard_vegetation()
	var soil := StandardMaterial3D.new()
	soil.albedo_texture = EARTH
	soil.albedo_color = Color("b8a692")
	soil.roughness = 1.0
	$Civic/Roads_asphalt.material_override = soil
	var reservoir: MeshInstance3D = $Civic/Reservoir_Longwu
	var water: ShaderMaterial = reservoir.mesh.surface_get_material(0).duplicate()
	water.set_shader_parameter("reflect_shore", false)
	water.set_shader_parameter("deep_color", Color("45554f"))
	water.set_shader_parameter("sky_color", Color("768783"))
	water.set_shader_parameter("grazing_reflection", 0.52)
	water.set_shader_parameter("pollution", 0.24)
	reservoir.material_override = water


func _clear_yard_vegetation() -> void:
	for layer in [$Landscape/Groves, $Landscape/Understory]:
		for batch: MultiMeshInstance3D in layer.get_children():
			var source := batch.multimesh
			var box := source.custom_aabb
			var projected := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
			var nearby := _yard_areas.filter(func(a: Dictionary) -> bool: return projected.intersects(a.bounds))
			if nearby.is_empty():
				continue
			var rows := source.buffer
			var stride := 12 + (4 if source.use_colors else 0) + (4 if source.use_custom_data else 0)
			var kept := PackedFloat32Array()
			for i in range(0, rows.size(), stride):
				var foot := Vector2(rows[i + 3], rows[i + 11])
				var cleared := false
				for a: Dictionary in nearby:
					if a.bounds.has_point(foot) and Geometry2D.is_point_in_polygon(foot, a.polygon):
						cleared = true
						break
				if not cleared:
					kept.append_array(rows.slice(i, i + stride))
			if kept.size() == rows.size():
				continue
			if kept.is_empty():
				batch.visible = false
				continue
			var trimmed := MultiMesh.new()
			trimmed.transform_format = source.transform_format
			trimmed.use_colors = source.use_colors
			trimmed.use_custom_data = source.use_custom_data
			trimmed.mesh = source.mesh
			trimmed.custom_aabb = box
			trimmed.instance_count = kept.size() / stride
			trimmed.buffer = kept
			batch.multimesh = trimmed


func _add_terrace(site: Dictionary, material: Material) -> void:
	# Give each level yard a sloped earthen edge down to the surveyed hillside.
	var yard: Array = site.yard
	var inner := OldSurface.footprint(site, [0, 0, yard[0], yard[1]])
	var outer := OldSurface.footprint(site, [0, 0, yard[0] + 5.0, yard[1] + 5.0])
	var top := PackedVector3Array()
	var toe := PackedVector3Array()
	for i in 4:
		top.append(Vector3(inner[i][0], site.origin[1], inner[i][1]))
		var p := Vector2(outer[i][0], outer[i][1])
		toe.append(Vector3(p.x, rig.surface.terrain_height(p) - 0.12, p.y))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(material)
	for pt in [top[0],top[1],top[2],top[0],top[2],top[3]]:
		_add_vertex(tool, pt, true)
	for i in 4:
		var j := (i + 1) % 4
		for pt in [top[i],toe[i],toe[j],top[i],toe[j],top[j]]:
			_add_vertex(tool, pt, pt == top[i] or pt == top[j])
	tool.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.name = site.id + "_yard"
	mesh.mesh = tool.commit()
	$Landmarks.add_child(mesh)


func _add_vertex(tool: SurfaceTool, point: Vector3, on_top: bool) -> void:
	tool.set_uv2(Vector2(1 if on_top else 0, 0))
	tool.set_uv(Vector2(point.x, point.z) / 3.4)
	tool.add_vertex(point)


func _show_notes(index: int, walking: bool) -> void:
	var site: Dictionary = rig.sites[index]
	visit.set_location(ui.chapter, site.name)
	visit.set_help(ui.walk_help)
	visit.set_active(walking)
	%Mode.text = ui.orbit if walking else ui.walk
	if walking:
		dialogue.hide_dialogue()
	else:
		dialogue.show_beat(site.name, site.description, [], {
			"hint": ui.orbit_help,
			"show_continue": false,
			"instant": true,
			"capture_confirm_keys": false,
		})
	_remember_visit()


func _inspect_site(id: StringName) -> void:
	for site: Dictionary in rig.sites:
		if StringName(site.id) == id:
			rig.modal_open = true
			visit.set_active(false)
			%Actions.hide()
			dialogue.show_beat(site.name, site.description, [{"id": "close", "label": ui.close_notes}], {
				"hint": ui.chapter,
			})
			return


func _end_reading() -> void:
	rig.modal_open = false
	%Actions.show()
	dialogue.hide_dialogue()
	visit.set_active(rig.walking)


func _remember_visit() -> void:
	if _arrived and is_instance_valid(rig):
		TaskLink.remember(rig.sites[rig.site_index].id, rig.walk_pose())


func _process(delta: float) -> void:
	if not _arrived or not rig.walking or rig.modal_open:
		return
	_walk_save_time += delta
	if _walk_save_time < 2.0:
		return
	_walk_save_time = 0.0
	# A walker can reach another courtyard without using the previous/next buttons.
	var feet := Vector2(rig.position.x, rig.position.z)
	for index in rig.sites.size():
		var stop: Array = rig.sites[index].walk
		if index == rig.site_index:
			continue
		var yard := _yard_areas[index]
		var in_yard: bool = yard.bounds.has_point(feet) and Geometry2D.is_point_in_polygon(feet, yard.polygon)
		if in_yard or feet.distance_squared_to(Vector2(stop[0], stop[1])) < 12.0 * 12.0:
			rig.site_index = index
			_show_notes(index, true)
			return
	_remember_visit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_remember_visit()


func _exit_tree() -> void:
	_remember_visit()


func _change_site(offset: int) -> void:
	rig.show_site(posmod(rig.site_index + offset, rig.sites.size()))


func _handle_escape() -> bool:
	if rig.modal_open:
		_end_reading()
		return true
	return false


func _unhandled_key_input(event: InputEvent) -> void:
	if rig.modal_open:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V:
		get_viewport().set_input_as_handled()
		rig.toggle_walk()


func _return_to_hub() -> void:
	TaskLink.leave()

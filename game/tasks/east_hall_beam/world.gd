extends Node3D

const OLD_HALL := preload("res://tasks/east_hall_beam/assets/old_hall.glb")
const LIBRARY := preload("res://tasks/east_hall_beam/assets/library.glb")
const JIANG := preload("res://tasks/east_hall_beam/assets/jiang.glb")
const JIANG_OPEN := preload("res://tasks/east_hall_beam/assets/jiang_open.glb")
const ZHANG := preload("res://tasks/east_hall_beam/assets/zhang.glb")
const KANGBO := preload("res://tasks/east_hall_beam/assets/kangbo.glb")
const SECTION := preload("res://tasks/east_hall_beam/assets/hall_section.webp")
const DAY := preload("res://components/field_env/env_daylight_spring.tscn")
const FONT := preload("res://assets/fonts/village_print.otf")
const STOPS := {"carpenter": Vector3(-1, 0, 9), "blueprint": Vector3(2.6, 0, 1.8),
	"workbench": Vector3(0, 0, -1.2), "shelf": Vector3(-2.55, 0, -1.8)}
const JOINT_X := [-0.60, 0.0, 0.60]
const CAMERA_COLLISION_LAYER := 128

var opened := false
var material_mask := 0
var _before := Node3D.new()
var _after := Node3D.new()
var _fixtures := Node3D.new()
var _rows: Array[Node3D] = []
var _samples: Array[Node3D] = []
var _inlays: Array[Node3D] = []
var _ruler := Node3D.new()
var _ruler_joint := -1
var _ruler_offset := 0
var _locked_count := 0
var _seated: Node3D
var _standing: Node3D
var _designer: Node3D
var _rigs: Array[FieldNpcRig] = []
var _mat := {}
var _entrance_fade_mats: Array[StandardMaterial3D] = []
var _entrance_alpha := 1.0
var _light_up: Tween
var _sky: Environment
var _shelf_fill: OmniLight3D


func approach(id: String) -> Vector3:
	var p: Vector3 = STOPS[id]
	p.y = ground_height(p.x, p.z)
	return p


func anchor(id: String) -> Vector3:
	return focus_look(id)


func focus_eye(id: String) -> Vector3:
	match id:
		"carpenter": return Vector3(-0.65, 1.35, 10.2)
		"blueprint": return Vector3(2.50, 2.51, 2.08)
		"beam": return Vector3(1.60, 2.10, 3.40)
		"workbench": return Vector3(-0.24, 1.72, -0.56)
		"shelf": return Vector3(-2.53, 1.48, -0.90)
	return comparison_eye()


func focus_look(id: String) -> Vector3:
	match id:
		"carpenter": return Vector3(-1.16, 0.59, 7.69)
		"blueprint": return Vector3(2.71, 0.83, 0.27)
		"beam": return Vector3(0.0, 6.15, -2.86)
		"workbench": return Vector3(0.10, 1.00, -2.94)
		"shelf": return Vector3(-2.55, 1.03, -3.33)
	return Vector3(0, 1.30, 0)


func comparison_eye() -> Vector3:
	return Vector3(0.30, 2.07, 3.26)


func comparison_look() -> Vector3:
	return Vector3(-0.34, 3.26, -10.3)


func ground_height(_x: float, z: float) -> float:
	return -0.28 * smoothstep(5.72, 7.55, z)


func walkable(x: float, z: float) -> bool:
	if absf(x) > 5.0 or z < -7.6 or z > 11.5:
		return false
	var wall_inner_z := 4.20 if opened else 4.95
	if z >= wall_inner_z and z <= 7.45 and absf(x) > 0.88:
		return false
	# Outdoor gate fixtures: Lao Jiang's bench, bamboo scaffold, and Kangbo.
	if not opened:
		if x >= -2.15 and x <= -0.15 and z >= 7.15 and z <= 8.10:
			return false
		if x >= -3.90 and x <= -1.90 and z >= 6.40 and z <= 7.65:
			return false
	if x >= 1.15 and x <= 1.95 and z >= 7.35 and z <= 8.15:
		return false
	# Indoor workshop furniture: blueprint table, joinery workbench, material shelf.
	if z < 3.2:
		if x >= 1.50 and x <= 4.08 and z >= -0.40 and z <= 1.00:
			return false
		if x >= -1.25 and x <= 1.25 and z >= -3.40 and z <= -2.43:
			return false
		if x >= -3.85 and x <= -1.49 and z >= -4.08 and z <= -2.69:
			return false
	return true


func _ready() -> void:
	_before.name = "StageBefore"
	_after.name = "StageAfter"
	_fixtures.name = "Workshop"
	add_child(_before)
	add_child(_after)
	_before.add_child(_fixtures)
	_make_materials()
	_hall(_before, OLD_HALL)
	_hall(_after, LIBRARY)
	var env := DAY.instantiate()
	add_child(env)
	var sky_node := env.get_node("WorldEnvironment") as WorldEnvironment
	_sky = sky_node.environment.duplicate() as Environment
	sky_node.environment = _sky
	_box(self, Vector3(0, -0.36, 8), Vector3(91, 0.16, 100), _mat.ground)
	_build_gate()
	_build_blueprint()
	_build_joinery()
	_build_shelf()
	_build_pendants()
	_build_people()
	_build_camera_colliders()
	_apply_stage(false)
	show_ruler(_ruler_joint, _ruler_offset, _locked_count)
	set_materials(material_mask)


func _make_materials() -> void:
	_mat = {
		"timber": FieldPropKit.qingshan_pbr("timber", Color("#b89370"), 0.9, Vector3.ONE * 1.1),
		"beam": FieldPropKit.qingshan_pbr("timber", Color("#897965"), 0.86, Vector3.ONE * 0.72),
		"pine": FieldPropKit.qingshan_pbr("timber", Color("#e4c596"), 0.88, Vector3.ONE * 1.3),
		"earth": FieldPropKit.qingshan_pbr("earth", Color("#be9255"), 0.96, Vector3.ONE * 1.7),
		"ground": FieldPropKit.qingshan_pbr("paving", Color("#aba89a"), 0.96, Vector3.ONE * 0.6),
		"plaster": FieldPropKit.qingshan_pbr("plaster", Color("#dbcaac"), 0.94, Vector3.ONE * 0.4),
		"brick": FieldPropKit.qingshan_pbr("brick", Color("#b39a80"), 0.95, Vector3.ONE * 0.5),
		"stone": FieldPropKit.qingshan_pbr("stone", Color("#b2a995"), 0.92, Vector3.ONE * 0.64),
		"roof": FieldPropKit.qingshan_pbr("roof", Color("#7c8180"), 0.90, Vector3.ONE * 1.9),
		"paper": _flat("#e6d3a3"), "ink": _flat("#453e35"), "oldtile": _flat("#555c5e"),
		"bamboo": _flat("#a99866"), "green": _flat("#7c865a"), "red": _flat("#aa513e"),
		"copper": _flat("#bc8058"), "brass": _flat("#b49b60"), "iron": _flat("#484c48"),
		"silk": _flat("#d9cbab"), "warm": _flat("#ffe8b4"), "blueprint": FieldPropKit.paper_mat(SECTION)
	}
	# The landmark shells author the tile and bamboo linings as double-sided sheets.
	_mat.roof.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.bamboo.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.warm.emission_enabled = true
	_mat.warm.emission = Color("#ffcf86")
	_mat.warm.emission_energy_multiplier = 1.25


func _hall(parent: Node3D, packed: PackedScene) -> void:
	var shell := packed.instantiate() as Node3D
	shell.position = Vector3(0, -0.40, -14)
	parent.add_child(shell)
	var replacements := {"stone":"stone", "darkwood":"beam", "old_timber":"beam", "wood":"timber",
		"lime":"plaster","brick":"brick","earth":"earth","soil":"earth","concrete":"plaster",
		"roof":"roof","pine":"pine","plaster":"plaster","roof_tiles":"roof","washed_stone":"stone",
		"terrazzo":"ground","roof_bamboo":"bamboo","oak_top":"pine","pave":"ground"}
	for raw in shell.find_children("*", "MeshInstance3D", true, false):
		var piece := raw as MeshInstance3D
		var is_old_entrance := piece.name == "SteppedEntranceAndBalcony"
		var is_lib_entrance := piece.name.begins_with("Rong_Envelope_Z0_") or piece.name.begins_with("门厅")
		for i in piece.mesh.get_surface_count():
			var finish := piece.mesh.surface_get_material(i)
			var mat: Material = finish
			if finish:
				var substitute: String = replacements.get(finish.resource_name.trim_prefix("Finish_"), "")
				if not substitute.is_empty():
					mat = _mat[substitute]
					piece.set_surface_override_material(i, mat)
			# Keep entrance steps (SteppedEntranceAndBalcony surf 9 / Finish_stone) solid;
			# give foreground facade walls, pillars, and overhead lintel dedicated alpha-fadeable materials (WebGL2-safe).
			var fadeable := (is_old_entrance and i != 9) or is_lib_entrance
			if fadeable and mat is StandardMaterial3D:
				var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				piece.set_surface_override_material(i, dup)
				_entrance_fade_mats.append(dup)


func _build_camera_colliders() -> void:
	var body := StaticBody3D.new()
	body.name = "CameraColliders"
	body.collision_layer = CAMERA_COLLISION_LAYER
	body.collision_mask = 0
	add_child(body)
	# Front entrance brick walls, pillars, and balcony lintel flanking and spanning the doorway.
	_add_cam_box(body, "FrontLeftWall", Vector3(-4.95, 4.10, 6.32), Vector3(7.90, 9.0, 1.92))
	_add_cam_box(body, "FrontRightWall", Vector3(4.95, 4.10, 6.32), Vector3(7.90, 9.0, 1.92))
	_add_cam_box(body, "FrontDoorLintel", Vector3(0.0, 5.45, 6.32), Vector3(2.20, 6.20, 1.92))
	# Interior side and rear walls so indoor camera orbiting stays cleanly inside the hall.
	_add_cam_box(body, "HallWestWall", Vector3(-6.20, 3.20, -2.50), Vector3(0.80, 7.20, 17.6))
	_add_cam_box(body, "HallEastWall", Vector3(6.20, 3.20, -2.50), Vector3(0.80, 7.20, 17.6))
	_add_cam_box(body, "HallNorthWall", Vector3(0.0, 3.20, -10.80), Vector3(13.20, 7.20, 0.80))


func _add_cam_box(body: StaticBody3D, box_name: String, center: Vector3, extents: Vector3) -> void:
	var shape_node := CollisionShape3D.new()
	shape_node.name = box_name
	var box := BoxShape3D.new()
	box.size = extents
	shape_node.shape = box
	shape_node.position = center
	body.add_child(shape_node)


func entrance_fade_alpha() -> float:
	return _entrance_alpha


func update_camera_occluders(cam_pos: Vector3, player_pos: Vector3, active_focus: String, target_pos: Vector3 = Vector3.INF) -> void:
	var occluding := false
	# Fade foreground entrance wall/lintel whenever the entrance plane sits between camera and player or active target.
	if active_focus.is_empty():
		var cam_near_or_outside := cam_pos.z > 5.05
		var player_in_or_crossing := player_pos.z < 6.75
		if cam_near_or_outside and player_in_or_crossing:
			occluding = true
		elif cam_pos.z > 5.35 and target_pos != Vector3.INF and target_pos.z < 4.5 and player_pos.z < 7.65:
			if _segment_hits_entrance_lintel(cam_pos, target_pos) or _segment_hits_entrance_lintel(cam_pos, player_pos + Vector3(0.0, 1.25, 0.0)):
				occluding = true
	else:
		if cam_pos.z > 5.20 and target_pos != Vector3.INF and target_pos.z < 5.0:
			occluding = true
	var desired_alpha := 0.14 if occluding else 1.0
	var instant := EntryPreferences.reduced_motion
	_entrance_alpha = desired_alpha if instant else move_toward(_entrance_alpha, desired_alpha, 0.16 if occluding else 0.08)
	var use_alpha := _entrance_alpha < 0.99
	for mat: StandardMaterial3D in _entrance_fade_mats:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if use_alpha else BaseMaterial3D.TRANSPARENCY_DISABLED
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED if use_alpha else BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
		var c := mat.albedo_color
		c.a = _entrance_alpha
		mat.albedo_color = c


func _segment_hits_entrance_lintel(a: Vector3, b: Vector3) -> bool:
	var dz := b.z - a.z
	if absf(dz) < 0.001:
		return false
	for z_plane: float in [5.55, 6.35, 7.15]:
		var t := (z_plane - a.z) / dz
		if t <= 0.02 or t >= 0.98:
			continue
		var hit := a.lerp(b, t)
		if absf(hit.x) <= 8.6 and ((absf(hit.x) > 0.90 and hit.y >= -0.2 and hit.y <= 8.6) or (hit.y >= 2.20 and hit.y <= 8.6)):
			return true
	return false


func _build_gate() -> void:
	var y := ground_height(-1, 7.8)
	_table(_fixtures, Vector3(-1.15, y, 7.65), Vector3(1.75, 0.45, 0.54))
	var stick := _beam_between(_fixtures, Vector3(-1.44, y, 8.04), Vector3(-1.51, 0.90, 7.86), 0.045, _mat.timber)
	for i in 11:
		_box(stick, Vector3(0, 0.08 + i * 0.037, 0.047), Vector3(0.074 if i % 2 == 0 else 0.042, 0.007, 0.005), _mat.brass)
	for x in [-3.6, -2.13]:
		for z in [6.7, 7.4]:
			_beam_between(_fixtures, Vector3(x,-0.22,z), Vector3(x,3.52,z), 0.051, _mat.bamboo)
	for y0 in [0.65, 1.72, 2.87]:
		_beam_between(_fixtures, Vector3(-3.6,y0,7.4), Vector3(-2.13,y0,7.4), 0.044, _mat.bamboo)
		_beam_between(_fixtures, Vector3(-3.6,y0,6.7), Vector3(-2.13,y0,6.7), 0.044, _mat.bamboo)
	_beam_between(_fixtures, Vector3(-3.6,0.4,7.42), Vector3(-2.13,2.87,7.42), 0.035, _mat.bamboo)
	_box(_fixtures, Vector3(-2.86,1.80,7.05), Vector3(1.72,0.078,0.85), _mat.beam)


func _build_blueprint() -> void:
	_table(_fixtures, Vector3(2.78,0,0.26), Vector3(2.28,0.89,1.17))
	var paper := PlaneMesh.new()
	paper.size = Vector2(1.43, 0.94)
	var sheet := MeshInstance3D.new()
	sheet.mesh = paper
	sheet.material_override = _mat.blueprint
	sheet.position = Vector3(2.51,0.901,0.28)
	_fixtures.add_child(sheet)
	for side in [-1.0,1.0]:
		_beam_between(_fixtures, Vector3(2.51+side*0.728,0.936,-0.21),Vector3(2.51+side*0.728,0.936,0.77),0.026,_mat.paper)
	for i in 5:
		var z := -0.20 + i * 0.23
		_box(_fixtures,Vector3(3.53,0.934,z),Vector3(0.46,0.057,0.205),_mat.pine)
		var finishes: Array = [_mat.green,_mat.silk,_mat.earth,_mat.copper,_mat.paper]
		_box(_fixtures,Vector3(3.53,0.973,z),Vector3(0.37,0.035,0.14),finishes[i])
	_fill(_fixtures,Vector3(2.5,2.6,1.7),Color("#fff0c6"),1.25,4.6)


func _build_joinery() -> void:
	for x in [-0.84,0.84]:
		for z in [-3.25,-2.73]:
			_beam_between(_fixtures, Vector3(x,0,z), Vector3(x,0.94,-2.99), 0.064, _mat.timber)
		_box(_fixtures,Vector3(x,0.77,-2.99),Vector3(0.14,0.11,0.81),_mat.pine)
	_box(_fixtures,Vector3(0,1.025,-2.99),Vector3(2.27,0.31,0.37),_mat.beam)
	for i in 3:
		var x: float = JOINT_X[i]
		_box(_fixtures,Vector3(x,1.053,-2.798),Vector3(0.19,0.207,0.011),_mat.ink)
		var fitting := _dovetail(Vector3(x,1.049,-2.784))
		_fixtures.add_child(fitting)
		_inlays.append(fitting)
		_label(_fixtures,["一","二","三"][i],Vector3(x,0.928,-2.781),0.00145,Color("#f4e6bd"))
	_ruler.name = "Ruler"
	_fixtures.add_child(_ruler)
	_box(_ruler,Vector3.ZERO,Vector3(0.86,0.093,0.034),_mat.pine)
	for i in 23:
		var major := i % 5 == 1
		_box(_ruler,Vector3(-0.408+i*0.037,0.028 if not major else 0.016,0.019),Vector3(0.006,0.03 if not major else 0.055,0.004),_mat.ink)
	_box(_ruler,Vector3(0,0.057,0.001),Vector3(0.015,0.054,0.039),_mat.red)
	_fill(_fixtures,Vector3(-1.3,2.5,-1.7),Color("#ffebbf"),1.0,4.2)


func _dovetail(pos: Vector3) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline := [Vector2(-0.066,-0.085),Vector2(0.066,-0.085),Vector2(0.042,0.0),
		Vector2(0.066,0.085),Vector2(-0.066,0.085),Vector2(-0.042,0.0)]
	for i in outline.size():
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i+1)%outline.size()]
		for v: Vector2 in [Vector2.ZERO,b,a]:
			st.set_normal(Vector3.BACK)
			st.add_vertex(Vector3(v.x,v.y,0))
	var patch := MeshInstance3D.new()
	patch.mesh = st.commit()
	patch.position = pos
	patch.material_override = _mat.brass
	return patch


func _build_shelf() -> void:
	for x in [-3.57,-2.87,-2.20,-1.53]:
		for z in [-3.83,-3.25]:
			_box(self,Vector3(x,0.80,z),Vector3(0.058,1.60,0.058),_mat.timber)
	for y in [0.28,0.78,1.54]:
		_box(self,Vector3(-2.55,y,-3.55),Vector3(2.12,0.065,0.73),_mat.pine)
	for i in 3:
		var x := -3.23 + i * 0.68
		var group := Node3D.new()
		group.name = ["BambooSample","EarthSample","TileSample"][i]
		group.position = Vector3(x,0.82,-3.52)
		add_child(group)
		_samples.append(group)
		_box(self,Vector3(x,0.732,-3.18),Vector3(0.46,0.14,0.017),_mat.paper)
		_label(self, ["毛竹青篾","龙坞黄泥","礼堂旧瓦"][i],Vector3(x,0.733,-3.168),.00175,Color("#433d31"))
		match i:
			0:
				for j in 9:
					var strip := _box(group,Vector3(0,0.045+(j%3)*0.018,(j/3)*0.052-0.06),Vector3(0.50,0.013,0.034),_mat.green)
					strip.rotation.y = (j%4-1.5)*0.075
			1:
				_box(group,Vector3(0,0.12,0),Vector3(0.37,0.24,0.24),_mat.earth)
			2:
				for j in 3:
					_roof_tile(group,Vector3(0,0.016+j*0.035,0))
	_shelf_fill = _fill(self,Vector3(-2.7,2.5,-2.5),Color("#ffefcf"),0.77,3.8)


func _roof_tile(parent: Node3D, pos: Vector3) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var a := -1.05 + i * 0.175
		var b := a + 0.175
		var v0 := Vector3(sin(a)*0.245, (1.0-cos(a))*0.245, -0.16)
		var v1 := Vector3(sin(b)*0.245, (1.0-cos(b))*0.245, -0.16)
		var dz := Vector3(0,0,0.32)
		for pt: Vector3 in [v0,v1,v0+dz,v1,v1+dz,v0+dz]:
			surface.add_vertex(pt)
	surface.generate_normals()
	var tile := MeshInstance3D.new()
	tile.mesh = surface.commit()
	tile.position = pos
	var material: StandardMaterial3D = _mat.oldtile
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	tile.material_override = material
	parent.add_child(tile)


func _build_pendants() -> void:
	for i in 11:
		var row := Node3D.new()
		row.name = "Bay%02d" % (i+1)
		row.position.z = 3.6 - i * 3.36
		_after.add_child(row)
		_rows.append(row)
		for x in [-3.5,3.5]:
			_beam_between(row,Vector3(x,3.9,0),Vector3(x,5.12,0),0.012,_mat.iron)
			var hood := CylinderMesh.new()
			hood.top_radius = 0.055
			hood.bottom_radius = 0.23
			hood.height = 0.13
			hood.radial_segments = 16
			var pendant := MeshInstance3D.new()
			pendant.mesh = hood
			pendant.material_override = _mat.iron
			pendant.position = Vector3(x,3.86,0)
			row.add_child(pendant)
			var lamp := CylinderMesh.new()
			lamp.top_radius = 0.204
			lamp.bottom_radius = 0.179
			lamp.height = 0.045
			lamp.radial_segments = 16
			var glow := MeshInstance3D.new()
			glow.mesh = lamp
			glow.material_override = _mat.warm
			glow.position = Vector3(x,3.774,0)
			row.add_child(glow)
		if i % 3 == 0:
			_fill(row,Vector3(0,3.8,0),Color("#ffd095"),1.72,8.5)


func _build_people() -> void:
	var carpenter := Node3D.new()
	carpenter.name = "Carpenter"
	add_child(carpenter)
	_seated = _person(carpenter, JIANG, "AtGate", Vector3(-1.12,ground_height(-1.12,7.68),7.66), 4, &"seated_idle")
	_standing = _person(carpenter, JIANG_OPEN, "UnderBeam", Vector3(-1.28,0,-2.62), 14, &"idle")
	_designer = _person(self, ZHANG, "Designer", Vector3(4.03,0,-0.40), -22, &"idle")
	_person(self, KANGBO, "Kangbo", Vector3(1.55,-0.27,7.75), -24, &"idle")


func set_seal_charge(progress: float) -> void:
	if _shelf_fill:
		_shelf_fill.light_energy = 0.77 + 0.95 * clampf(progress, 0.0, 1.0)


func set_actor_pose(speaker: String, pose: StringName) -> void:
	if _rigs.size() < 4:
		return
	var instant := EntryPreferences.reduced_motion
	var target_rig: FieldNpcRig = null
	match speaker:
		"carpenter":
			target_rig = _rigs[1] if opened else _rigs[0]
		"designer":
			target_rig = _rigs[2]
		"keeper":
			target_rig = _rigs[3]
	if target_rig == null:
		return
	var clip := pose
	if target_rig == _rigs[0] and pose == &"talk":
		clip = &"seated_talk"
	if target_rig.has_pose(clip):
		target_rig.set_pose(clip, instant)


func reset_actor_poses() -> void:
	if _rigs.size() < 4:
		return
	var instant := EntryPreferences.reduced_motion
	_rigs[0].set_pose(&"seated_idle", instant)
	_rigs[1].set_pose(&"idle", instant)
	_rigs[2].set_pose(&"idle", instant)
	_rigs[3].set_pose(&"idle", instant)


func _person(parent: Node3D, packed: PackedScene, id: String, pos: Vector3, yaw: float, clip: StringName) -> Node3D:
	var actor := packed.instantiate() as Node3D
	actor.name = id
	actor.position = pos
	actor.rotation_degrees.y = yaw
	parent.add_child(actor)
	_rigs.append(FieldNpcRig.new(actor, clip, _rigs.size() * 0.18))
	return actor


func set_opened(done: bool, animate := false) -> void:
	if opened == done:
		return
	opened = done
	if _standing:
		_apply_stage(animate and not EntryPreferences.reduced_motion)


func _apply_stage(animate: bool) -> void:
	if _light_up:
		_light_up.kill()
	_sky.ambient_light_color = Color("#f4d5af") if opened else Color("#d1d8da")
	_sky.ambient_light_energy = 0.65 if opened else 0.46
	_before.visible = not opened
	_after.visible = opened
	_seated.visible = not opened
	_standing.visible = opened
	_designer.position = Vector3(1.82,0,-3.45) if opened else Vector3(4.03,0,-0.40)
	_designer.rotation_degrees.y = -18 if opened else -22
	if opened and animate:
		_light_up = create_tween()
	for row in _rows:
		row.visible = opened and not animate
		if opened and animate:
			_light_up.tween_callback(row.show)
			_light_up.tween_interval(0.085)


func show_ruler(joint: int, offset: int, locked_count: int) -> void:
	_ruler_joint = joint
	_ruler_offset = offset
	_locked_count = clampi(locked_count, 0, 3)
	if _inlays.is_empty():
		return
	for i in 3:
		_inlays[i].visible = i < _locked_count
	_ruler.visible = joint >= 0 and joint < 3
	if _ruler.visible:
		_ruler.position = Vector3(JOINT_X[joint] + clampi(offset,-2,2)*0.15, 1.00, -2.725)


func set_materials(mask: int) -> void:
	material_mask = mask
	for i in _samples.size():
		_samples[i].visible = bool(material_mask & (1 << i))


func _table(parent: Node3D, floor_pos: Vector3, size: Vector3) -> void:
	_box(parent,floor_pos+Vector3.UP*(size.y-0.035), Vector3(size.x,0.07,size.z),_mat.timber)
	for ix in [-1,1]:
		for iz in [-1,1]:
			var offset := Vector3(ix*(size.x*0.5-0.10),size.y*0.5,iz*(size.z*0.5-0.08))
			_box(parent,floor_pos+offset,Vector3(0.08,size.y,0.08),_mat.timber)


func _box(parent: Node3D, pos: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = material
	item.position = pos
	parent.add_child(item)
	return item


func _beam_between(parent: Node3D, a: Vector3, b: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 10
	mesh.rings = 1
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = material
	item.position = (a+b)*0.5
	item.quaternion = Quaternion(Vector3.UP,(b-a).normalized())
	parent.add_child(item)
	return item


func _fill(parent: Node3D, pos: Vector3, tint: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.35
	parent.add_child(light)
	return light


func _flat(hex: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = 0.87
	return m


func _label(parent: Node3D, words: String, pos: Vector3, size: float, ink: Color) -> void:
	var label := Label3D.new()
	label.text = words
	label.font = FONT
	label.font_size = 45
	label.pixel_size = size
	label.outline_size = 0
	label.modulate = ink
	label.position = pos
	parent.add_child(label)


func ruler_center() -> Vector3:
	return _ruler.global_position


func slot_center(index: int) -> Vector3:
	return _samples[index].global_position + Vector3.UP * 0.15
